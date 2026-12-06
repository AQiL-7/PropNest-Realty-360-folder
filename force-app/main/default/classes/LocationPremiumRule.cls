/**
 * @description Applies configurable location facing premiums (e.g., Lake/Pool primary %, Garden secondary %).
 */
public with sharing class LocationPremiumRule extends PercentagePriceRule {
    protected override Decimal getAppliedPercentage(PricingContext ctx) {
        Unit__c unitRec = ctx.getUnit();
        Price_Rule__mdt cfg = ctx.getRuleConfig();
        if (unitRec == null || cfg == null || String.isBlank(unitRec.Facing__c) || String.isBlank(cfg.Condition_Values__c)) {
            return 0;
        }
        // Condition_Values__c stores "<primaryFacingCsv>|<secondaryFacingCsv>" (e.g., "Lake,Pool|Garden")
        List<String> groups = cfg.Condition_Values__c.split('\\|');
        if (groups.size() > 0 && matchesCsvValue(unitRec.Facing__c, groups[0])) {
            return cfg.Percentage__c != null ? cfg.Percentage__c : 0;
        }
        if (groups.size() > 1 && matchesCsvValue(unitRec.Facing__c, groups[1])) {
            return cfg.Secondary_Percentage__c != null ? cfg.Secondary_Percentage__c : 0;
        }
        return 0;
    }
}
