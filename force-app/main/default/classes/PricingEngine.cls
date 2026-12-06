/**
 * @description Orchestrates ordered Price_Rule__mdt pricing rules and returns a structured breakdown wrapper.
 */
public with sharing class PricingEngine {
    @TestVisible
    private static List<Price_Rule__mdt> cachedRules;

    /**
     * @description Line-level pricing breakdown entry returned by PricingEngine.
     */
    public class PricingLine {
        @AuraEnabled public String ruleLabel;
        @AuraEnabled public String ruleClass;
        @AuraEnabled public Decimal appliedPercentage;
        @AuraEnabled public Decimal adjustmentAmount;
        @AuraEnabled public Decimal priceAfterRule;
    }

    /**
     * @description Full pricing summary including base list price, rule lines, and final INR price.
     */
    public class PricingBreakdown {
        @AuraEnabled public Decimal baseListPrice;
        @AuraEnabled public Decimal finalPrice;
        @AuraEnabled public List<PricingLine> lines;

        /**
         * @description Initializes an empty breakdown wrapper.
         */
        public PricingBreakdown() {
            this.baseListPrice = 0;
            this.finalPrice = 0;
            this.lines = new List<PricingLine>();
        }
    }

    /**
     * @description Executes all active Price_Rule__mdt rules in Sort_Order__c sequence and returns a breakdown.
     */
    public PricingBreakdown calculate(PricingContext ctx) {
        PricingBreakdown breakdown = new PricingBreakdown();
        if (ctx == null || ctx.getUnit() == null) {
            return breakdown;
        }

        Decimal basePrice = resolveBaseListPrice(ctx.getUnit(), ctx.getProject());
        breakdown.baseListPrice = basePrice;
        Decimal runningPrice = basePrice;

        for (Price_Rule__mdt ruleMdt : getActiveRules()) {
            IPriceRule rule = instantiateRule(ruleMdt.Rule_Class__c);
            if (rule == null) {
                continue;
            }
            PricingContext ruleCtx = ctx.withRuleConfig(ruleMdt);
            Decimal nextPrice = rule.apply(runningPrice, ruleCtx);

            PricingLine line = new PricingLine();
            line.ruleLabel = ruleMdt.MasterLabel;
            line.ruleClass = ruleMdt.Rule_Class__c;
            line.appliedPercentage = (rule instanceof PercentagePriceRule)
                ? ((PercentagePriceRule) rule).resolvePercentage(ruleCtx)
                : 0;
            line.adjustmentAmount = (nextPrice - runningPrice).setScale(2, RoundingMode.HALF_UP);
            line.priceAfterRule = nextPrice;
            breakdown.lines.add(line);

            runningPrice = nextPrice;
        }

        breakdown.finalPrice = runningPrice.setScale(2, RoundingMode.HALF_UP);
        return breakdown;
    }

    private Decimal resolveBaseListPrice(Unit__c unitRec, Project__c proj) {
        if (unitRec.List_Price__c != null) {
            return unitRec.List_Price__c.setScale(2, RoundingMode.HALF_UP);
        }
        if (proj == null || unitRec.Carpet_Area_in_sq_ft__c == null || proj.Base_Rate_per_Sq_Ft__c == null) {
            return 0;
        }
        Decimal floorNum = unitRec.Floor__c != null ? unitRec.Floor__c : 0;
        Decimal floorRise = proj.Floor_Rise_per_Sq_Ft__c != null ? proj.Floor_Rise_per_Sq_Ft__c : 0;
        Decimal extraFloors = Math.max(floorNum - 4, 0);
        return (unitRec.Carpet_Area_in_sq_ft__c * (proj.Base_Rate_per_Sq_Ft__c + (floorRise * extraFloors)))
            .setScale(2, RoundingMode.HALF_UP);
    }

    private List<Price_Rule__mdt> getActiveRules() {
        if (cachedRules != null) {
            return cachedRules;
        }
        cachedRules = [
            SELECT MasterLabel, Rule_Class__c, Sort_Order__c, Percentage__c,
                   Secondary_Percentage__c, Condition_Values__c, Is_Active__c
            FROM Price_Rule__mdt
            WHERE Is_Active__c = true
            WITH USER_MODE
            ORDER BY Sort_Order__c ASC
        ];
        return cachedRules;
    }

    private IPriceRule instantiateRule(String className) {
        if (String.isBlank(className)) {
            return null;
        }
        Type ruleType = Type.forName(className);
        if (ruleType == null) {
            return null;
        }
        Object instance = ruleType.newInstance();
        return (instance instanceof IPriceRule) ? (IPriceRule) instance : null;
    }
}
