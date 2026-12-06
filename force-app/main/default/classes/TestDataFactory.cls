/**
 * @description Shared test data factory creating Projects, Units, Accounts, Opportunities, Leads, Tasks, and test Users.
 */
@isTest
public class TestDataFactory {
    private static Integer counter = 0;

    private static String nextToken() {
        counter++;
        return String.valueOf(counter) + String.valueOf(Crypto.getRandomInteger()).replace('-', '').left(4);
    }

    /**
     * @description Creates a Project__c record with default INR rates.
     */
    public static Project__c createProject(String statusVal, Decimal baseRate, Decimal floorRise, Boolean doInsert) {
        String tok = nextToken();
        Project__c proj = new Project__c(
            Name = 'Test Project ' + tok,
            RERA_Registration_Number__c = 'RERA-' + tok,
            Country__c = 'India',
            State__c = 'Karnataka',
            Base_Rate_per_Sq_Ft__c = baseRate,
            Floor_Rise_per_Sq_Ft__c = floorRise,
            Status__c = statusVal,
            Launch_Date__c = Date.today().addDays(-30),
            Possession_Date__c = Date.today().addDays(365)
        );
        if (doInsert) {
            insert proj;
        }
        return proj;
    }

    /**
     * @description Creates a Unit__c record under the given Project__c.
     */
    public static Unit__c createUnit(Id projectId, String tower, Integer floorNum, Decimal areaSqFt, String facing, Boolean doInsert) {
        String tok = nextToken();
        Unit__c u = new Unit__c(
            Name = 'Unit ' + tok,
            Unit_Code__c = 'PN-' + tok,
            Project__c = projectId,
            Tower__c = tower,
            Floor__c = floorNum,
            Configuration__c = '3BHK',
            Carpet_Area_in_sq_ft__c = areaSqFt,
            Facing__c = facing,
            Status__c = 'Available'
        );
        if (doInsert) {
            insert u;
        }
        return u;
    }

    /**
     * @description Creates an Account with the Buyer record type.
     */
    public static Account createBuyerAccount(Boolean doInsert) {
        Id buyerRtId = Schema.SObjectType.Account.getRecordTypeInfosByDeveloperName().get('Buyer').getRecordTypeId();
        Account acc = new Account(
            Name = 'Test Buyer ' + nextToken(),
            AccountNumber = '12345678',
            RecordTypeId = buyerRtId
        );
        if (doInsert) {
            insert acc;
        }
        return acc;
    }

    /**
     * @description Creates a Direct Sale Opportunity linked to an Account, Project, and Unit.
     */
    public static Opportunity createOpportunity(Id accountId, Id projectId, Id unitId, String stageName, Boolean doInsert) {
        Id directRtId = Schema.SObjectType.Opportunity.getRecordTypeInfosByDeveloperName().get('Direct_Sale').getRecordTypeId();
        Opportunity opp = new Opportunity(
            Name = 'Test Opp ' + nextToken(),
            AccountId = accountId,
            Project__c = projectId,
            Unit__c = unitId,
            StageName = stageName,
            CloseDate = Date.today().addDays(30),
            RecordTypeId = directRtId,
            Booking_Date__c = (stageName == 'Booking' || stageName == 'Agreement Signed' || stageName == 'Closed Won')
                ? Date.today()
                : null
        );
        if (doInsert) {
            insert opp;
        }
        return opp;
    }

    /**
     * @description Creates an open Lead with valid Indian mobile number matching VR-04.
     */
    public static Lead createLead(Id projectId, Decimal budget, String config, Boolean doInsert) {
        String tok = nextToken();
        String suffix = String.valueOf(100000000 + Math.mod(counter, 899999999)).left(9);
        Lead l = new Lead(
            FirstName = 'Buyer',
            LastName = 'Test' + tok,
            Company = 'Test Household ' + tok,
            Email = 'buyer.' + tok + '@example.com',
            MobilePhone = '9' + suffix,
            Country_of_Residence__c = 'India',
            Preferred_Project__c = projectId,
            Preferred_Configuration__c = config,
            Budget__c = budget,
            Status = 'Open - Not Contacted'
        );
        if (doInsert) {
            insert l;
        }
        return l;
    }

    /**
     * @description Creates an in-test User with the requested Profile name (consumes zero real org licences).
     */
    public static User createTestUser(String profileName, String permSetApiName) {
        Profile p = [SELECT Id FROM Profile WHERE Name = :profileName LIMIT 1];
        String tok = nextToken();
        User u = new User(
            FirstName = 'Test',
            LastName = 'User' + tok,
            Alias = ('tu' + tok).left(8),
            Email = 'testuser.' + tok + '@propnest.test',
            Username = 'testuser.' + tok + '@propnest.test.' + UserInfo.getOrganizationId(),
            ProfileId = p.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_IN',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;

        if (String.isNotBlank(permSetApiName)) {
            PermissionSet ps = [SELECT Id FROM PermissionSet WHERE Name = :permSetApiName LIMIT 1];
            insert new PermissionSetAssignment(AssigneeId = u.Id, PermissionSetId = ps.Id);
        }
        return u;
    }
}
