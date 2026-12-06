/**
 * @description Tests for UnitGridController including Platform-licensed user access verification via System.runAs.
 */
@isTest
private class UnitGridControllerTest {
    @isTest
    static void testGetUnitsHoldAndPlatformUserRunAs() {
        Project__c proj = TestDataFactory.createProject('Launched', 10000, 200, true);
        Unit__c floor1Unit = TestDataFactory.createUnit(proj.Id, 'T1', 1, 1000, 'Garden', true);
        Unit__c floor5Unit = TestDataFactory.createUnit(proj.Id, 'T1', 5, 1200, 'Lake', true);
        Account acc = TestDataFactory.createBuyerAccount(true);
        Opportunity opp = TestDataFactory.createOpportunity(acc.Id, proj.Id, null, 'Site Visit Done', true);

        Test.startTest();
        List<UnitGridController.TowerGroup> towers = UnitGridController.getUnits(proj.Id);
        Assert.areEqual(1, towers.size(), 'Should return 1 tower group for T1.');
        Assert.areEqual(2, towers[0].floors.size(), 'Should return 2 distinct floor rows.');
        Assert.areEqual(5, towers[0].floors[0].floorNumber, 'Highest floor should appear first.');

        List<Opportunity> openOpps = UnitGridController.getOpenOpportunities(proj.Id);
        Assert.areEqual(1, openOpps.size(), 'Owner should see 1 open Opportunity on the Project.');

        UnitGridController.holdUnitForOpportunity(opp.Id, floor5Unit.Id);
        Opportunity updatedOpp = [SELECT Unit__c, StageName FROM Opportunity WHERE Id = :opp.Id];
        Assert.areEqual(floor5Unit.Id, updatedOpp.Unit__c, 'holdUnitForOpportunity should link selected Unit.');
        Assert.areEqual('Negotiation', updatedOpp.StageName, 'holdUnitForOpportunity should move Stage to Negotiation.');

        Boolean nullErrorThrown = false;
        try {
            UnitGridController.holdUnitForOpportunity(null, floor1Unit.Id);
        } catch (AuraHandledException ex) {
            nullErrorThrown = true;
        }
        Assert.isTrue(nullErrorThrown, 'Null parameters must throw AuraHandledException.');

        Boolean blockedUnitErrorThrown = false;
        update new Unit__c(Id = floor1Unit.Id, Status__c = 'Blocked');
        try {
            UnitGridController.holdUnitForOpportunity(opp.Id, floor1Unit.Id);
        } catch (AuraHandledException ex) {
            blockedUnitErrorThrown = ex.getMessage().contains('cannot be held');
        }
        Assert.isTrue(blockedUnitErrorThrown, 'Holding a non-Available unit must throw a friendly AuraHandledException.');
        Assert.areEqual(0, UnitGridController.getUnits(null).size(), 'Null projectId should return empty list.');
        Assert.areEqual(0, UnitGridController.getOpenOpportunities(null).size(), 'Null projectId should return empty opps.');
        Test.stopTest();

        // System.runAs with a Salesforce Platform-licensed user (created inside test)
        User platformCoord;
        System.runAs(new User(Id = UserInfo.getUserId())) {
            platformCoord = TestDataFactory.createTestUser('PropNest Platform Base', 'Site_Visit_Coordination');
        }

        System.runAs(platformCoord) {
            List<UnitGridController.TowerGroup> coordTowers = UnitGridController.getUnits(proj.Id);
            Assert.areEqual(1, coordTowers.size(), 'Platform-licensed coordinator should read Units via WITH USER_MODE.');
            List<Opportunity> coordOpps = UnitGridController.getOpenOpportunities(proj.Id);
            Assert.areEqual(0, coordOpps.size(), 'Platform-licensed coordinator must not access Opportunities.');
        }
    }
}
