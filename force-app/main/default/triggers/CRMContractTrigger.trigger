trigger CRMContractTrigger on Contract (after update) {
    CRMContractOverlap.afterContractUpdate(Trigger.new, Trigger.oldMap);
}
