/**
 * @description Tests for LeadScoringBatch and LeadScoringScheduler inside Test.startTest/stopTest.
 */
@isTest
private class LeadScoringBatchTest {
    @isTest
    static void testLeadScoringBatchAndScheduler() {
        Project__c proj = TestDataFactory.createProject('Launched', 10000, 0, true);
        // Available Unit List Price = 1000 * 10000 = 10,000,000
        TestDataFactory.createUnit(proj.Id, 'T1', 2, 1000, 'Road', true);

        // Hot Lead: 50 (budget >= 10M) + 5 (proj) + 5 (config) + 30 (2 completed tasks) = 90
        Lead hotLead = TestDataFactory.createLead(proj.Id, 12000000, '3BHK', false);
        // Warm Lead: 30 (budget 8.5M >= 80% of 10M) + 5 (proj) + 5 (config) + 15 (1 task) = 55
        Lead warmLead = TestDataFactory.createLead(proj.Id, 8500000, '2BHK', false);
        // Cold Lead: 10 (budget 3M < 80%) + 5 (proj) + 5 (config) + 0 tasks = 20
        Lead coldLead = TestDataFactory.createLead(proj.Id, 3000000, '1BHK', false);
        insert new List<Lead>{ hotLead, warmLead, coldLead };

        insert new List<Task>{
            new Task(WhoId = hotLead.Id, Subject = 'Call 1', Status = 'Completed'),
            new Task(WhoId = hotLead.Id, Subject = 'Site Visit Call', Status = 'Completed'),
            new Task(WhoId = warmLead.Id, Subject = 'Intro Call', Status = 'Completed')
        };

        Test.startTest();
        Database.executeBatch(new LeadScoringBatch(), 200);
        String jobId = LeadScoringScheduler.scheduleNightly();
        Test.stopTest();

        Map<Id, Lead> scoredLeads = new Map<Id, Lead>([
            SELECT Id, Lead_Score__c, Rating
            FROM Lead
            WHERE Id IN :new List<Id>{ hotLead.Id, warmLead.Id, coldLead.Id }
        ]);

        Assert.areEqual(90, scoredLeads.get(hotLead.Id).Lead_Score__c, 'Hot lead should score 90 points.');
        Assert.areEqual('Hot', scoredLeads.get(hotLead.Id).Rating, 'Score >= 70 must set Rating to Hot.');
        Assert.areEqual(55, scoredLeads.get(warmLead.Id).Lead_Score__c, 'Warm lead should score 55 points.');
        Assert.areEqual('Warm', scoredLeads.get(warmLead.Id).Rating, 'Score 40-69 must set Rating to Warm.');
        Assert.areEqual(20, scoredLeads.get(coldLead.Id).Lead_Score__c, 'Cold lead should score 20 points.');
        Assert.areEqual('Cold', scoredLeads.get(coldLead.Id).Rating, 'Score < 40 must set Rating to Cold.');
        Assert.isTrue(String.isNotBlank(jobId), 'LeadScoringScheduler should return a valid CronTrigger Id.');
    }
}
