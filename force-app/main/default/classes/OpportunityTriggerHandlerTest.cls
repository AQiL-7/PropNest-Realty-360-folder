/**
 * @description Tests for OpportunityTrigger and OpportunityTriggerHandler: pricing, double-booking guard, bulk, and switch.
 */
@isTest
private class OpportunityTriggerHandlerTest {
    @testSetup
    static void setupData() {
        Project__c proj = TestDataFactory.createProject('Under Construction', 10000, 200, true);
        TestDataFactory.createUnit(proj.Id, 'T1', 5, 1000, 'Pool', true);
        TestDataFactory.createUnit(proj.Id, 'T1', 3, 1000, 'Road', true);
        TestDataFactory.createBuyerAccount(true);
    }

    @isTest
    static void testPricingCalculationAndRecalculationOnDiscountApproval() {
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
        Unit__c poolUnit = [SELECT Id FROM Unit__c WHERE Facing__c = 'Pool' LIMIT 1];
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        Opportunity opp = TestDataFactory.createOpportunity(acc.Id, proj.Id, poolUnit.Id, 'Negotiation', true);
        Opportunity insertedOpp = [SELECT Final_Price__c FROM Opportunity WHERE Id = :opp.Id];

        // Floor 5: List = 10,200,000 * 1.03 (Pool) * 1.05 (GST) = 11,031,300
        Assert.areEqual(11031300.00, insertedOpp.Final_Price__c, 'Insert should calculate Final_Price__c via PricingEngine.');

        opp.Discount_Percent__c = 8;
        opp.Discount_Approved__c = true;
        update opp;
        Test.stopTest();

        Opportunity updatedOpp = [SELECT Final_Price__c FROM Opportunity WHERE Id = :opp.Id];
        // 10,200,000 * 1.03 = 10,506,000 * 0.92 = 9,665,520 * 1.05 = 10,148,796
        Assert.areEqual(10148796.00, updatedOpp.Final_Price__c, 'Approving Discount % should recalculate Final_Price__c.');
    }

    @isTest
    static void testDoubleBookingBlockedAcrossDatabaseAndSameBatch() {
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
        List<Unit__c> units = [SELECT Id, Unit_Code__c FROM Unit__c ORDER BY Floor__c DESC];
        Unit__c unitA = units[0];
        Unit__c unitB = units[1];
        Account acc = [SELECT Id FROM Account LIMIT 1];

        Opportunity existingBooking = TestDataFactory.createOpportunity(acc.Id, proj.Id, unitA.Id, 'Booking', true);
        existingBooking = [SELECT Id, Name FROM Opportunity WHERE Id = :existingBooking.Id];

        Opportunity duplicateAgainstDb = TestDataFactory.createOpportunity(acc.Id, proj.Id, unitA.Id, 'Booking', false);
        Boolean dbBlocked = false;
        try {
            insert duplicateAgainstDb;
        } catch (DmlException ex) {
            dbBlocked = ex.getMessage().contains('Unit ' + unitA.Unit_Code__c + ' is already booked on ' + existingBooking.Name);
        }
        Assert.isTrue(dbBlocked, 'Second Opportunity booking an already-booked Unit must fail with expected error.');

        // Intra-batch duplicate booking test on unitB
        Opportunity batchOpp1 = TestDataFactory.createOpportunity(acc.Id, proj.Id, unitB.Id, 'Booking', false);
        Opportunity batchOpp2 = TestDataFactory.createOpportunity(acc.Id, proj.Id, unitB.Id, 'Agreement Signed', false);
        Test.startTest();
        Database.SaveResult[] results = Database.insert(new List<Opportunity>{ batchOpp1, batchOpp2 }, false);
        Test.stopTest();

        Assert.isTrue(results[0].isSuccess(), 'First Opportunity in batch for Unit B should succeed.');
        Assert.isFalse(results[1].isSuccess(), 'Second Opportunity in same batch for Unit B must be blocked.');
        Assert.isTrue(
            results[1].getErrors()[0].getMessage().contains('is already booked on'),
            'Intra-batch error message should identify double booking.'
        );
    }

    @isTest
    static void testBulk200OpportunitiesAndTriggerSwitch() {
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
        Account acc = [SELECT Id FROM Account LIMIT 1];

        List<Unit__c> bulkUnits = new List<Unit__c>();
        for (Integer i = 0; i < 200; i++) {
            bulkUnits.add(TestDataFactory.createUnit(proj.Id, 'T2', 2, 1000, 'Road', false));
        }
        insert bulkUnits;

        List<Opportunity> bulkOpps = new List<Opportunity>();
        for (Integer i = 0; i < 200; i++) {
            bulkOpps.add(TestDataFactory.createOpportunity(acc.Id, proj.Id, bulkUnits[i].Id, 'Enquiry', false));
        }

        Test.startTest();
        insert bulkOpps;
        Test.stopTest();

        List<Opportunity> inserted = [
            SELECT Final_Price__c
            FROM Opportunity
            WHERE Id IN :bulkOpps AND Final_Price__c != null
        ];
        Assert.areEqual(200, inserted.size(), 'All 200 Opportunities should be priced cleanly in a single bulk transaction.');
    }

    @isTest
    static void testTriggerSettingsOffSwitch() {
        Project__c proj = [SELECT Id FROM Project__c LIMIT 1];
        Unit__c unitRec = [SELECT Id FROM Unit__c LIMIT 1];
        Account acc = [SELECT Id FROM Account LIMIT 1];

        insert new Trigger_Settings__c(
            SetupOwnerId = UserInfo.getUserId(),
            Opportunity_Trigger_Enabled__c = false
        );

        Test.startTest();
        Opportunity bypassedOpp = TestDataFactory.createOpportunity(acc.Id, proj.Id, unitRec.Id, 'Enquiry', true);
        Test.stopTest();

        Opportunity checkBypassed = [SELECT Final_Price__c FROM Opportunity WHERE Id = :bypassedOpp.Id];
        Assert.areEqual(null, checkBypassed.Final_Price__c, 'Disabling Trigger_Settings__c should bypass OpportunityTriggerHandler.');
    }
}
