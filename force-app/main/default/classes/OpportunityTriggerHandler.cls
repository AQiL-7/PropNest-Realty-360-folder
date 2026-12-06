/**
 * @description Bulkified handler for OpportunityTrigger: prevents double-booking and calculates Final_Price__c via PricingEngine.
 */
public with sharing class OpportunityTriggerHandler {
    @TestVisible
    private static Boolean isExecuting = false;

    private static final Set<String> BOOKED_OR_LATER_STAGES = new Set<String>{
        'Booking',
        'Agreement Signed',
        'Closed Won'
    };

    /**
     * @description Entry point invoked by OpportunityTrigger in before insert / before update contexts.
     */
    public static void handle(List<Opportunity> newList, Map<Id, Opportunity> oldMap, Boolean isInsert) {
        if (newList == null || newList.isEmpty() || isExecuting || !isTriggerEnabled()) {
            return;
        }

        isExecuting = true;
        try {
            processBeforeSave(newList, oldMap, isInsert);
        } finally {
            isExecuting = false;
        }
    }

    private static Boolean isTriggerEnabled() {
        Trigger_Settings__c userOrProfile = Trigger_Settings__c.getInstance();
        if (userOrProfile != null && userOrProfile.Id != null) {
            return userOrProfile.Opportunity_Trigger_Enabled__c == true;
        }
        Trigger_Settings__c orgDefault = Trigger_Settings__c.getOrgDefaults();
        if (orgDefault != null && orgDefault.Id != null) {
            return orgDefault.Opportunity_Trigger_Enabled__c == true;
        }
        return true;
    }

    private static void processBeforeSave(List<Opportunity> newList, Map<Id, Opportunity> oldMap, Boolean isInsert) {
        Set<Id> allNeededUnitIds = new Set<Id>();
        Set<Id> bookedUnitIds = new Set<Id>();
        Set<Id> updatingOppIds = new Set<Id>();
        List<Opportunity> oppsToPrice = new List<Opportunity>();
        List<Opportunity> oppsAtBookingOrLater = new List<Opportunity>();

        for (Opportunity opp : newList) {
            if (opp.Id != null) {
                updatingOppIds.add(opp.Id);
            }
            if (opp.Unit__c == null) {
                continue;
            }
            Opportunity oldOpp = (!isInsert && oldMap != null) ? oldMap.get(opp.Id) : null;

            if (BOOKED_OR_LATER_STAGES.contains(opp.StageName)) {
                bookedUnitIds.add(opp.Unit__c);
                allNeededUnitIds.add(opp.Unit__c);
                oppsAtBookingOrLater.add(opp);
            }

            Boolean pricingInputsChanged = isInsert
                || oldOpp == null
                || opp.Unit__c != oldOpp.Unit__c
                || opp.Discount_Percent__c != oldOpp.Discount_Percent__c
                || opp.Discount_Approved__c != oldOpp.Discount_Approved__c;

            if (pricingInputsChanged) {
                allNeededUnitIds.add(opp.Unit__c);
                oppsToPrice.add(opp);
            }
        }

        if (allNeededUnitIds.isEmpty()) {
            return;
        }

        // Single SOQL query into a Map for Units and parent Projects
        Map<Id, Unit__c> unitsById = new Map<Id, Unit__c>([
            SELECT Id, Name, Unit_Code__c, Facing__c, Floor__c, Carpet_Area_in_sq_ft__c,
                   List_Price__c, Project__c,
                   Project__r.Id, Project__r.Status__c,
                   Project__r.Base_Rate_per_Sq_Ft__c, Project__r.Floor_Rise_per_Sq_Ft__c
            FROM Unit__c
            WHERE Id IN :allNeededUnitIds
            WITH USER_MODE
        ]);

        if (!oppsAtBookingOrLater.isEmpty()) {
            enforceDoubleBookingGuard(oppsAtBookingOrLater, bookedUnitIds, updatingOppIds, unitsById);
        }

        if (!oppsToPrice.isEmpty()) {
            applyPricingEngine(oppsToPrice, unitsById);
        }
    }

    private static void enforceDoubleBookingGuard(
        List<Opportunity> oppsAtBookingOrLater,
        Set<Id> bookedUnitIds,
        Set<Id> updatingOppIds,
        Map<Id, Unit__c> unitsById
    ) {
        Map<Id, Opportunity> existingBookedByUnit = new Map<Id, Opportunity>();
        for (Opportunity existingOpp : [
            SELECT Id, Name, Unit__c
            FROM Opportunity
            WHERE Unit__c IN :bookedUnitIds
            AND StageName IN :BOOKED_OR_LATER_STAGES
            AND Id NOT IN :updatingOppIds
            WITH USER_MODE
        ]) {
            if (!existingBookedByUnit.containsKey(existingOpp.Unit__c)) {
                existingBookedByUnit.put(existingOpp.Unit__c, existingOpp);
            }
        }

        Map<Id, String> batchBookedUnitToOppName = new Map<Id, String>();
        for (Opportunity opp : oppsAtBookingOrLater) {
            Unit__c unitRec = unitsById.get(opp.Unit__c);
            String unitCode = (unitRec != null && String.isNotBlank(unitRec.Unit_Code__c))
                ? unitRec.Unit_Code__c
                : (unitRec != null ? unitRec.Name : String.valueOf(opp.Unit__c));

            if (existingBookedByUnit.containsKey(opp.Unit__c)) {
                Opportunity conflict = existingBookedByUnit.get(opp.Unit__c);
                opp.Unit__c.addError('Unit ' + unitCode + ' is already booked on ' + conflict.Name);
                continue;
            }
            if (batchBookedUnitToOppName.containsKey(opp.Unit__c)) {
                opp.Unit__c.addError('Unit ' + unitCode + ' is already booked on ' + batchBookedUnitToOppName.get(opp.Unit__c));
                continue;
            }
            batchBookedUnitToOppName.put(opp.Unit__c, opp.Name);
        }
    }

    private static void applyPricingEngine(List<Opportunity> oppsToPrice, Map<Id, Unit__c> unitsById) {
        PricingEngine engine = new PricingEngine();
        for (Opportunity opp : oppsToPrice) {
            Unit__c unitRec = unitsById.get(opp.Unit__c);
            if (unitRec == null) {
                continue;
            }
            PricingContext ctx = new PricingContext(unitRec, unitRec.Project__r, opp);
            PricingEngine.PricingBreakdown breakdown = engine.calculate(ctx);
            opp.Final_Price__c = breakdown.finalPrice;
            if (opp.Amount == null) {
                opp.Amount = breakdown.finalPrice;
                opp.Deal_Amount_Numeric__c = breakdown.finalPrice;
            }
        }
    }
}
