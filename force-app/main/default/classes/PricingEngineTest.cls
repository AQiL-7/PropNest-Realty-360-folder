/**
 * @description Unit tests for PricingEngine, PricingContext, PercentagePriceRule, and all IPriceRule implementations.
 */
@isTest
private class PricingEngineTest {
    @isTest
    static void testPreLaunchLakeFacingUnapprovedDiscount() {
        // Base List Price = 1000 * (10000 + 200 * (6 - 4)) = 10,400,000
        Project__c proj = TestDataFactory.createProject('Pre-launch', 10000, 200, true);
        Unit__c unitRec = TestDataFactory.createUnit(proj.Id, 'T1', 6, 1000, 'Lake', true);
        unitRec = [
            SELECT Id, Facing__c, Floor__c, Carpet_Area_in_sq_ft__c, List_Price__c, Project__c
            FROM Unit__c
            WHERE Id = :unitRec.Id
        ];
        Account acc = TestDataFactory.createBuyerAccount(true);
        Opportunity opp = TestDataFactory.createOpportunity(acc.Id, proj.Id, unitRec.Id, 'Enquiry', false);
        opp.Discount_Percent__c = 5;
        opp.Discount_Approved__c = false;

        PricingEngine engine = new PricingEngine();
        PricingEngine.PricingBreakdown result = engine.calculate(new PricingContext(unitRec, proj, opp));

        // 10,400,000 * 1.03 (Lake +3%) = 10,712,000 * 0.96 (Early Bird -4%) = 10,283,520 (Negotiated skipped; GST 0 in Pre-launch)
        Assert.areEqual(10400000.00, result.baseListPrice, 'Base list price should match formula calculation.');
        Assert.areEqual(10283520.00, result.finalPrice, 'Final price should apply Lake +3% and Pre-launch -4% only.');
        Assert.areEqual(4, result.lines.size(), 'Breakdown should contain one line per active Price_Rule__mdt.');
    }

    @isTest
    static void testUnderConstructionGardenApprovedDiscount() {
        // Base List Price = 1000 * (10000 + 0) = 10,000,000
        Project__c proj = TestDataFactory.createProject('Under Construction', 10000, 200, true);
        Unit__c unitRec = TestDataFactory.createUnit(proj.Id, 'T1', 2, 1000, 'Garden', true);
        unitRec = [
            SELECT Id, Facing__c, Floor__c, Carpet_Area_in_sq_ft__c, List_Price__c, Project__c
            FROM Unit__c
            WHERE Id = :unitRec.Id
        ];
        Account acc = TestDataFactory.createBuyerAccount(true);
        Opportunity opp = TestDataFactory.createOpportunity(acc.Id, proj.Id, unitRec.Id, 'Negotiation', false);
        opp.Discount_Percent__c = 10;
        opp.Discount_Approved__c = true;

        PricingEngine engine = new PricingEngine();
        PricingEngine.PricingBreakdown result = engine.calculate(new PricingContext(unitRec, proj, opp));

        // 10,000,000 * 1.015 (Garden +1.5%) = 10,150,000 * 0.90 (Approved -10%) = 9,135,000 * 1.05 (GST +5%) = 9,591,750
        Assert.areEqual(9591750.00, result.finalPrice, 'Final price should include Garden +1.5%, Approved -10%, and GST +5%.');
    }

    @isTest
    static void testReadyToMoveRoadFallbackFormulaAndNullSafety() {
        Project__c proj = TestDataFactory.createProject('Ready to Move', 8000, 100, false);
        Unit__c uninsertedUnit = new Unit__c(
            Floor__c = 6,
            Carpet_Area_in_sq_ft__c = 1000,
            Facing__c = 'Road'
        );
        PricingEngine engine = new PricingEngine();
        PricingEngine.PricingBreakdown fallbackResult = engine.calculate(
            new PricingContext(uninsertedUnit, proj, new Opportunity())
        );

        // Fallback List Price = 1000 * (8000 + 100 * 2) = 8,200,000; Road = 0%, Ready to Move = 0% GST
        Assert.areEqual(8200000.00, fallbackResult.baseListPrice, 'Fallback formula should compute list price when formula field is null.');
        Assert.areEqual(8200000.00, fallbackResult.finalPrice, 'Ready to Move Road unit should have zero adjustments.');

        PricingEngine.PricingBreakdown emptyResult = engine.calculate(null);
        Assert.areEqual(0, emptyResult.finalPrice, 'Null context should safely return 0.');
    }
}
