/**
 * @description Apex controller for unitAvailabilityGrid LWC providing tower/floor unit matrices and opportunity hold actions.
 */
public with sharing class UnitGridController {
    /**
     * @description Wrapper representing one floor row inside a tower.
     */
    public class FloorGroup {
        @AuraEnabled public Integer floorNumber;
        @AuraEnabled public List<Unit__c> units;

        /**
         * @description Initializes a floor group for the given floor number.
         */
        public FloorGroup(Integer floorNumber) {
            this.floorNumber = floorNumber;
            this.units = new List<Unit__c>();
        }
    }

    /**
     * @description Wrapper representing one tower section with floors sorted highest-first.
     */
    public class TowerGroup {
        @AuraEnabled public String towerName;
        @AuraEnabled public List<FloorGroup> floors;

        /**
         * @description Initializes a tower group for the given tower name.
         */
        public TowerGroup(String towerName) {
            this.towerName = towerName;
            this.floors = new List<FloorGroup>();
        }
    }

    /**
     * @description Returns units grouped by Tower and Floor (descending) for the given Project using WITH USER_MODE.
     */
    @AuraEnabled(cacheable=true)
    public static List<TowerGroup> getUnits(Id projectId) {
        if (projectId == null) {
            return new List<TowerGroup>();
        }
        String selectFields = 'Id, Name, Unit_Code__c, Tower__c, Floor__c, Configuration__c, '
            + 'Carpet_Area_in_sq_ft__c, Facing__c, Status__c, Blocked_Until__c';
        if (Schema.sObjectType.Unit__c.fields.List_Price__c.isAccessible()) {
            selectFields += ', List_Price__c';
        }
        String soql = 'SELECT ' + selectFields
            + ' FROM Unit__c WHERE Project__c = :projectId ORDER BY Tower__c ASC, Floor__c DESC, Unit_Code__c ASC';
        List<Unit__c> unitRows = Database.query(soql, AccessLevel.USER_MODE);

        Map<String, TowerGroup> towerMap = new Map<String, TowerGroup>();
        Map<String, Map<Integer, FloorGroup>> floorMapByTower = new Map<String, Map<Integer, FloorGroup>>();

        for (Unit__c u : unitRows) {
            String towerKey = String.isNotBlank(u.Tower__c) ? u.Tower__c : 'Unassigned';
            Integer floorKey = (u.Floor__c != null) ? Integer.valueOf(u.Floor__c) : 0;

            if (!towerMap.containsKey(towerKey)) {
                towerMap.put(towerKey, new TowerGroup(towerKey));
                floorMapByTower.put(towerKey, new Map<Integer, FloorGroup>());
            }
            Map<Integer, FloorGroup> towerFloors = floorMapByTower.get(towerKey);
            if (!towerFloors.containsKey(floorKey)) {
                FloorGroup fg = new FloorGroup(floorKey);
                towerFloors.put(floorKey, fg);
                towerMap.get(towerKey).floors.add(fg);
            }
            towerFloors.get(floorKey).units.add(u);
        }

        return towerMap.values();
    }

    /**
     * @description Returns the caller's open Opportunities on the given Project for the Hold Unit modal.
     */
    @AuraEnabled(cacheable=true)
    public static List<Opportunity> getOpenOpportunities(Id projectId) {
        if (projectId == null || !Schema.sObjectType.Opportunity.isAccessible()) {
            return new List<Opportunity>();
        }
        return [
            SELECT Id, Name, StageName, Unit__c
            FROM Opportunity
            WHERE Project__c = :projectId
            AND IsClosed = false
            AND OwnerId = :UserInfo.getUserId()
            WITH USER_MODE
            ORDER BY LastModifiedDate DESC
            LIMIT 50
        ];
    }

    /**
     * @description Assigns the selected Available Unit to an open Opportunity and moves it to Negotiation so Flow blocks the unit.
     */
    @AuraEnabled
    public static void holdUnitForOpportunity(Id opportunityId, Id unitId) {
        if (opportunityId == null || unitId == null) {
            throw buildFriendlyException('Both Opportunity and Unit are required to place a hold.');
        }
        try {
            List<Unit__c> targetUnits = [
                SELECT Id, Unit_Code__c, Status__c
                FROM Unit__c
                WHERE Id = :unitId
                WITH USER_MODE
                LIMIT 1
            ];
            if (targetUnits.isEmpty()) {
                throw buildFriendlyException('Selected Unit could not be found.');
            }
            if (targetUnits[0].Status__c != 'Available') {
                throw buildFriendlyException(
                    'Unit ' + targetUnits[0].Unit_Code__c + ' is ' + targetUnits[0].Status__c + ' and cannot be held.'
                );
            }
            Opportunity opp = new Opportunity(
                Id = opportunityId,
                Unit__c = unitId,
                StageName = 'Negotiation'
            );
            Database.update(opp, AccessLevel.USER_MODE);
        } catch (AuraHandledException ex) {
            throw ex;
        } catch (DmlException ex) {
            throw buildFriendlyException(ex.getDmlMessage(0));
        } catch (Exception ex) {
            throw buildFriendlyException(ex.getMessage());
        }
    }

    private static AuraHandledException buildFriendlyException(String message) {
        AuraHandledException ex = new AuraHandledException(message);
        ex.setMessage(message);
        return ex;
    }
}
