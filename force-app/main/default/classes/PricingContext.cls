/**
 * @description Encapsulates Unit, Project, Opportunity, and active Price_Rule__mdt configuration behind private fields and getters.
 */
public with sharing class PricingContext {
    private Unit__c unitRecord;
    private Project__c projectRecord;
    private Opportunity opportunityRecord;
    private Price_Rule__mdt ruleConfig;

    /**
     * @description Constructs a pricing context for a Unit, its parent Project, and the Opportunity.
     */
    public PricingContext(Unit__c unitRecord, Project__c projectRecord, Opportunity opportunityRecord) {
        this.unitRecord = unitRecord;
        this.projectRecord = projectRecord;
        this.opportunityRecord = opportunityRecord;
    }

    /**
     * @description Returns the Unit record in context.
     */
    public Unit__c getUnit() {
        return this.unitRecord;
    }

    /**
     * @description Returns the parent Project record in context.
     */
    public Project__c getProject() {
        return this.projectRecord;
    }

    /**
     * @description Returns the Opportunity record in context.
     */
    public Opportunity getOpportunity() {
        return this.opportunityRecord;
    }

    /**
     * @description Returns the active Price_Rule__mdt configuration record for the rule being evaluated.
     */
    public Price_Rule__mdt getRuleConfig() {
        return this.ruleConfig;
    }

    /**
     * @description Returns a context copy bound to the supplied Price_Rule__mdt record without mutating the original.
     */
    public PricingContext withRuleConfig(Price_Rule__mdt config) {
        PricingContext copy = new PricingContext(this.unitRecord, this.projectRecord, this.opportunityRecord);
        copy.ruleConfig = config;
        return copy;
    }
}
