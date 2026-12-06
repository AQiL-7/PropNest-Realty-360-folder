// Idempotent seed script matching data/leads.csv (100 leads) so Batch Apex & Reports have clean baseline data
Map<String, Id> projectByRera = new Map<String, Id>();
for (Project__c p : [SELECT Id, RERA_Registration_Number__c FROM Project__c WHERE RERA_Registration_Number__c != null]) {
    projectByRera.put(p.RERA_Registration_Number__c, p.Id);
}

Set<String> existingEmails = new Set<String>();
for (Lead l : [SELECT Email FROM Lead WHERE Email LIKE 'propnest.lead%@example.com']) {
    existingEmails.add(l.Email.toLowerCase());
}

List<String> firstNames = new List<String>{'Aarav','Vivaan','Aditya','Vihaan','Arjun','Sai','Reyansh','Ayaan','Krishna','Ishaan','Ananya','Diya','Saanvi','Aadhya','Kavya','Meera','Riya','Neha','Priya','Rohan'};
List<String> lastNames = new List<String>{'Sharma','Patel','Reddy','Kulkarni','Nair','Iyer','Deshmukh','Rao','Verma','Gupta'};
List<String> countries = new List<String>{'India','India','India','India','India','India','India','United States','United Arab Emirates','India'};
List<String> sources = new List<String>{'Web','Phone Inquiry','Walk-in','Channel Partner'};
List<String> buyerTypes = new List<String>{'End User','Investor'};
List<String> configs = new List<String>{'1BHK','2BHK','3BHK','4BHK'};
List<String> reraList = new List<String>{'P51900012345','PRM-KA-RERA-202501','P02400009876'};
List<Decimal> budgets = new List<Decimal>{8500000, 12500000, 17500000, 26000000};

List<Lead> toInsert = new List<Lead>();
for (Integer i = 1; i <= 100; i++) {
    String email = 'propnest.lead' + i + '@example.com';
    if (existingEmails.contains(email)) {
        continue;
    }
    String fn = firstNames[Math.mod(i - 1, firstNames.size())];
    String ln = lastNames[Math.mod((i - 1) / 10, lastNames.size())];
    String country = countries[Math.mod(i - 1, countries.size())];
    String src = sources[Math.mod(i - 1, sources.size())];
    String bt = buyerTypes[Math.mod(i, 2)];
    String cfg = configs[Math.mod(i - 1, configs.size())];
    Decimal bdg = budgets[Math.mod(i - 1, budgets.size())];
    String rera = reraList[Math.mod(i - 1, reraList.size())];

    String mob;
    if (country == 'India') {
        mob = '98765' + String.valueOf(10000 + i);
    } else if (country == 'United States') {
        mob = '41555' + String.valueOf(20000 + i);
    } else {
        mob = '5055' + String.valueOf(30000 + i);
    }

    toInsert.add(new Lead(
        FirstName = fn,
        LastName = ln,
        Company = fn + ' ' + ln + ' Household',
        Email = email,
        MobilePhone = mob,
        LeadSource = src,
        Status = 'Open - Not Contacted',
        Country_of_Residence__c = country,
        Buyer_Type__c = bt,
        Preferred_Configuration__c = cfg,
        Budget__c = bdg,
        Preferred_Project__c = projectByRera.get(rera)
    ));
}

if (!toInsert.isEmpty()) {
    insert toInsert;
}
System.debug('Inserted new leads: ' + toInsert.size());
