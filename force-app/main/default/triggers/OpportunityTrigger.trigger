/**
 * @description Logic-less trigger on Opportunity delegating all execution to OpportunityTriggerHandler.
 */
trigger OpportunityTrigger on Opportunity (before insert, before update) {
    OpportunityTriggerHandler.handle(Trigger.new, Trigger.oldMap, Trigger.isInsert);
}
