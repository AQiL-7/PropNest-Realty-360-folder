/**
 * @description Applies configurable GST surcharge when the Project status matches Condition_Values__c (e.g., Under Construction).
 */
public with sharing class GstRule extends PercentagePriceRule {
    protected override Decimal getAppliedPercentage(PricingContext ctx) {
        Project__c proj = ctx.getProject();
        Price_Rule__mdt cfg = ctx.getRuleConfig();
        if (proj == null || cfg == null) {
            return 0;
        }
        if (matchesCsvValue(proj.Status__c, cfg.Condition_Values__c)) {
            return cfg.Percentage__c != null ? cfg.Percentage__c : 0;
        }
        return 0;
    }
}
