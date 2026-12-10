trigger CRMContractVehicleTrigger on Contract_Vehicle__c (before insert, after insert, before delete, after undelete) {
    if (Trigger.isBefore && Trigger.isInsert) {
        CRMFleetAssignments.prepareVehicles(Trigger.new);
    } else if (Trigger.isInsert) {
        CRMContractOverlap.afterAssignmentInsert(Trigger.new);
    } else {
        List<Contract_Vehicle__c> assignments = Trigger.isDelete ? Trigger.old : Trigger.new;
        for (Contract_Vehicle__c assignment : assignments) {
            assignment.addError(CRMFleetAssignments.KEEP_HISTORY);
        }
    }
}
