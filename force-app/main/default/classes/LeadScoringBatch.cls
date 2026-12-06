/**
 * @description Nightly Batch Apex scoring open Leads using budget-to-project price fit and completed Task engagement.
 */
public with sharing class LeadScoringBatch implements Database.Batchable<SObject>, Database.Stateful {
    private Integer totalScored = 0;
    private Integer hotLeadCount = 0;

    /**
     * @description Queries all open (non-converted, non-closed) Leads for nightly re-scoring.
     */
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, Budget__c, Preferred_Project__c, Preferred_Configuration__c, Lead_Score__c, Rating
            FROM Lead
            WHERE IsConverted = false
            AND Status NOT IN ('Closed - Converted', 'Closed - Not Converted')
            WITH USER_MODE
        ]);
    }

    /**
     * @description Computes profile and engagement scores for each batch scope and updates Leads in USER_MODE.
     */
    public void execute(Database.BatchableContext bc, List<Lead> scope) {
        if (scope == null || scope.isEmpty()) {
            return;
        }

        Set<Id> leadIds = new Set<Id>();
        Set<Id> projectIds = new Set<Id>();
        for (Lead l : scope) {
            leadIds.add(l.Id);
            if (l.Preferred_Project__c != null) {
                projectIds.add(l.Preferred_Project__c);
            }
        }

        Map<Id, Decimal> minUnitPriceByProject = new Map<Id, Decimal>();
        if (!projectIds.isEmpty()) {
            for (AggregateResult ar : [
                SELECT Project__c projId, MIN(List_Price__c) minPrice
                FROM Unit__c
                WHERE Status__c = 'Available'
                AND Project__c IN :projectIds
                WITH USER_MODE
                GROUP BY Project__c
            ]) {
                Id projId = (Id) ar.get('projId');
                Decimal minPrice = (Decimal) ar.get('minPrice');
                if (projId != null && minPrice != null) {
                    minUnitPriceByProject.put(projId, minPrice);
                }
            }
        }

        Map<Id, Integer> completedTasksByLead = new Map<Id, Integer>();
        for (AggregateResult ar : [
            SELECT WhoId leadId, COUNT(Id) taskCount
            FROM Task
            WHERE IsClosed = true
            AND WhoId IN :leadIds
            WITH USER_MODE
            GROUP BY WhoId
        ]) {
            Id leadId = (Id) ar.get('leadId');
            Integer cnt = Integer.valueOf(ar.get('taskCount'));
            if (leadId != null) {
                completedTasksByLead.put(leadId, cnt);
            }
        }

        for (Lead l : scope) {
            Integer score = calculateScore(
                l,
                minUnitPriceByProject.get(l.Preferred_Project__c),
                completedTasksByLead.containsKey(l.Id) ? completedTasksByLead.get(l.Id) : 0
            );
            l.Lead_Score__c = score;
            if (score >= 70) {
                l.Rating = 'Hot';
                this.hotLeadCount++;
            } else if (score >= 40) {
                l.Rating = 'Warm';
            } else {
                l.Rating = 'Cold';
            }
            this.totalScored++;
        }

        Database.update(scope, AccessLevel.USER_MODE);
        System.debug(
            'LeadScoringBatch execute | SOQL Queries: ' + Limits.getQueries()
            + ' | CPU Time (ms): ' + Limits.getCpuTime()
        );
    }

    /**
     * @description Sends an execution summary email to the running administrator after all batches finish.
     */
    public void finish(Database.BatchableContext bc) {
        User currentAdmin = [
            SELECT Email
            FROM User
            WHERE Id = :UserInfo.getUserId()
            WITH USER_MODE
            LIMIT 1
        ];
        if (currentAdmin == null || String.isBlank(currentAdmin.Email)) {
            return;
        }
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new List<String>{ currentAdmin.Email });
        mail.setSubject('PropNest Nightly Lead Scoring Summary');
        mail.setPlainTextBody(
            'LeadScoringBatch completed.\n'
            + 'Total open leads scored: ' + this.totalScored + '\n'
            + 'Hot leads (Score >= 70): ' + this.hotLeadCount
        );
        try {
            Messaging.sendEmail(new List<Messaging.SingleEmailMessage>{ mail });
        } catch (Exception ex) {
            System.debug('LeadScoringBatch finish email skipped: ' + ex.getMessage());
        }
    }

    private Integer calculateScore(Lead l, Decimal minProjectPrice, Integer completedTasks) {
        Integer profilePts = 0;
        if (l.Budget__c != null && minProjectPrice != null && minProjectPrice > 0) {
            if (l.Budget__c >= minProjectPrice) {
                profilePts += 50;
            } else if (l.Budget__c >= (minProjectPrice * 0.8)) {
                profilePts += 30;
            } else {
                profilePts += 10;
            }
        } else if (l.Budget__c != null && l.Budget__c > 0) {
            profilePts += 20;
        }
        if (l.Preferred_Project__c != null) {
            profilePts += 5;
        }
        if (String.isNotBlank(l.Preferred_Configuration__c)) {
            profilePts += 5;
        }

        Integer engagementPts = Math.min(completedTasks * 15, 40);
        return Math.min(profilePts + engagementPts, 100);
    }
}
