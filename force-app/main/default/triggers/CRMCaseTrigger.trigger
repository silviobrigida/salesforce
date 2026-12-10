trigger CRMCaseTrigger on Case (before insert, before update, before delete) {
    if (Trigger.isDelete) {
        for (Case request : Trigger.old) {
            if (request.External_Request_Key__c != null) {
                request.addError('Third-party requests must be retained for retry identification.');
            }
        }
    } else {
        CRMCaseIntake.prepare(Trigger.new, Trigger.oldMap);
    }
}
