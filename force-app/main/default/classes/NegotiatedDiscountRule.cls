/**
 * @description Applies the Opportunity's negotiated Discount_Percent__c only when Discount_Approved__c is true.
 */
public with sharing class NegotiatedDiscountRule extends PercentagePriceRule {
    protected override Decimal getAppliedPercentage(PricingContext ctx) {
        Opportunity opp = ctx.getOpportunity();
        if (opp == null || opp.Discount_Approved__c != true || opp.Discount_Percent__c == null) {
            return 0;
        }
        return -Math.abs(opp.Discount_Percent__c);
    }
}
