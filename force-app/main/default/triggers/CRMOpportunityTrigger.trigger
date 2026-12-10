trigger CRMOpportunityTrigger on Opportunity (before insert, before update, before delete) {
    if (Trigger.isDelete) {
        for (Opportunity quote : Trigger.old) {
            if (quote.Source_Case__c != null) {
                quote.addError('Quote Opportunities are retained for handoff history.');
            }
        }
    } else {
        CRMQuoteIdentity.protect(Trigger.new, Trigger.oldMap);
    }
}
