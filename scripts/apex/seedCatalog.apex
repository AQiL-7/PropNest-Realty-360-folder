// Idempotent seed script for US-07: Products and Price Books (INR)
Pricebook2 stdPb = [SELECT Id, IsActive FROM Pricebook2 WHERE IsStandard = true LIMIT 1];
if (!stdPb.IsActive) {
    stdPb.IsActive = true;
    update stdPb;
}

List<Pricebook2> cpPbList = [SELECT Id, IsActive FROM Pricebook2 WHERE Name = 'Channel Partner Price Book' LIMIT 1];
Pricebook2 cpPb;
if (cpPbList.isEmpty()) {
    cpPb = new Pricebook2(
        Name = 'Channel Partner Price Book',
        Description = 'Discounted add-on pricing for PropNest Channel Partner deals.',
        IsActive = true
    );
    insert cpPb;
} else {
    cpPb = cpPbList[0];
    if (!cpPb.IsActive) {
        cpPb.IsActive = true;
        update cpPb;
    }
}

Map<String, Product2> desiredProducts = new Map<String, Product2>{
    'PN-APT' => new Product2(Name = 'Apartment Unit', ProductCode = 'PN-APT', Family = 'Property', IsActive = true, Description = 'Core residential apartment unit (sales price set from Opportunity Final Price).'),
    'PN-PARK' => new Product2(Name = 'Covered Car Parking', ProductCode = 'PN-PARK', Family = 'Add-On', IsActive = true, Description = 'Dedicated basement or podium covered parking slot.'),
    'PN-CLUB' => new Product2(Name = 'Club Membership', ProductCode = 'PN-CLUB', Family = 'Add-On', IsActive = true, Description = 'Lifetime PropNest Clubhouse and amenities membership.'),
    'PN-KITCH' => new Product2(Name = 'Modular Kitchen Upgrade', ProductCode = 'PN-KITCH', Family = 'Add-On', IsActive = true, Description = 'Premium factory-fitted modular kitchen package.')
};

Map<String, Product2> existingByCode = new Map<String, Product2>();
for (Product2 p : [SELECT Id, Name, ProductCode, IsActive FROM Product2 WHERE ProductCode IN :desiredProducts.keySet()]) {
    existingByCode.put(p.ProductCode, p);
}

List<Product2> toInsertProducts = new List<Product2>();
for (String code : desiredProducts.keySet()) {
    if (!existingByCode.containsKey(code)) {
        toInsertProducts.add(desiredProducts.get(code));
    }
}
if (!toInsertProducts.isEmpty()) {
    insert toInsertProducts;
    for (Product2 p : toInsertProducts) {
        existingByCode.put(p.ProductCode, p);
    }
}

Map<String, Decimal> stdPrices = new Map<String, Decimal>{
    'PN-APT' => 10000000,
    'PN-PARK' => 500000,
    'PN-CLUB' => 250000,
    'PN-KITCH' => 350000
};

Map<String, Decimal> cpPrices = new Map<String, Decimal>{
    'PN-APT' => 10000000,
    'PN-PARK' => 400000,
    'PN-CLUB' => 200000,
    'PN-KITCH' => 275000
};

Set<String> existingPbeKeys = new Set<String>();
for (PricebookEntry pbe : [
    SELECT Id, Pricebook2Id, Product2Id
    FROM PricebookEntry
    WHERE Pricebook2Id IN :new Set<Id>{ stdPb.Id, cpPb.Id }
]) {
    existingPbeKeys.add(pbe.Pricebook2Id + ':' + pbe.Product2Id);
}

List<PricebookEntry> toInsertPbes = new List<PricebookEntry>();
for (String code : desiredProducts.keySet()) {
    Id prodId = existingByCode.get(code).Id;
    if (!existingPbeKeys.contains(stdPb.Id + ':' + prodId)) {
        toInsertPbes.add(new PricebookEntry(
            Pricebook2Id = stdPb.Id,
            Product2Id = prodId,
            UnitPrice = stdPrices.get(code),
            IsActive = true
        ));
    }
}
for (String code : desiredProducts.keySet()) {
    Id prodId = existingByCode.get(code).Id;
    if (!existingPbeKeys.contains(cpPb.Id + ':' + prodId)) {
        toInsertPbes.add(new PricebookEntry(
            Pricebook2Id = cpPb.Id,
            Product2Id = prodId,
            UnitPrice = cpPrices.get(code),
            IsActive = true
        ));
    }
}
if (!toInsertPbes.isEmpty()) {
    insert toInsertPbes;
}
System.debug('Catalog seeded successfully. Products: ' + existingByCode.size() + ', New PBEs: ' + toInsertPbes.size());
