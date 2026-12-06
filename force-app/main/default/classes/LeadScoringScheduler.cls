/**
 * @description Schedulable wrapper executing LeadScoringBatch nightly at 01:00 IST (cron: 0 0 1 * * ?).
 */
public with sharing class LeadScoringScheduler implements Schedulable {
    public static final String JOB_NAME = 'PropNest Nightly Lead Scoring';
    public static final String NIGHTLY_CRON = '0 0 1 * * ?';

    /**
     * @description Executes LeadScoringBatch with a scope size of 200.
     */
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new LeadScoringBatch(), 200);
    }

    /**
     * @description Convenience method to schedule the nightly lead scoring job at 01:00 IST.
     */
    public static String scheduleNightly() {
        return System.schedule(JOB_NAME, NIGHTLY_CRON, new LeadScoringScheduler());
    }
}
