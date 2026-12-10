// Repository for the protected origin fields and a sharing-independent idempotency check.
public without sharing class CRMQuoteIdentity {
    public static Set<Id> completedCases(Set<Id> caseIds) {
        Set<Id> completed = new Set<Id>();
        List<Opportunity> quotes = [SELECT Source_Case__c FROM Opportunity WHERE Source_Case__c IN :caseIds];
        for (Opportunity quote : quotes) {
            completed.add(quote.Source_Case__c);
        }
        return completed;
    }

    public static void insertQuotes(List<Opportunity> quotes) {
        if (!Opportunity.SObjectType.getDescribe().isCreateable()
            || !Opportunity.AccountId.getDescribe().isCreateable()
            || !Opportunity.Name.getDescribe().isCreateable()
            || !Opportunity.StageName.getDescribe().isCreateable()
            || !Opportunity.CloseDate.getDescribe().isCreateable()) {
            throw new CRMSalesHandoff.HandoffException('The accepting user needs permission to create an Opportunity.');
        }
        insert quotes;
    }

    public static void protect(List<Opportunity> quotes, Map<Id, Opportunity> previous) {
        for (Opportunity quote : quotes) {
            Opportunity prior = previous == null ? null : previous.get(quote.Id);
            if (prior != null && prior.Source_Case__c != quote.Source_Case__c) {
                quote.addError('An Opportunity cannot be moved to or from a source Case.');
            }
            quote.Source_Case_Key__c = quote.Source_Case__c == null ? null : String.valueOf(quote.Source_Case__c);
        }
    }
}
