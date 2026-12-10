trigger CRMDriverAssignmentTrigger on Driver_Assignment__c (before insert, before delete, after undelete) {
    if (Trigger.isInsert) {
        CRMFleetAssignments.prepareDrivers(Trigger.new);
    } else {
        List<Driver_Assignment__c> assignments = Trigger.isDelete ? Trigger.old : Trigger.new;
        for (Driver_Assignment__c assignment : assignments) {
            assignment.addError(CRMFleetAssignments.KEEP_HISTORY);
        }
    }
}
