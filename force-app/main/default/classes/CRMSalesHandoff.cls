// Entry point for the Case after-save Flow. Sharing applies to customer matching.
// The Flow authorizes the operation through Case record access and acceptance-field FLS.
public with sharing class CRMSalesHandoff {
    public class Input {
        @InvocableVariable(required=true)
        public Id caseId;
    }

    public class HandoffException extends Exception {}

    @InvocableMethod(label='Create or associate quote' description='Processes accepted quote Cases in one transaction.')
    public static void createQuotes(List<Input> inputs) {
        Set<Id> caseIds = new Set<Id>();
        for (Input input : inputs) {
            caseIds.add(input.caseId);
        }
        List<Case> accepted = [
            SELECT Id, CaseNumber, AccountId, ContactId, Contact.AccountId, Contact.Email,
                   Prospect_Company__c, Prospect_Last_Name__c, Prospect_Email__c
            FROM Case
            WHERE Id IN :caseIds AND Sales_Accepted__c = true AND Request_Type__c = :CRMCaseIntake.QUOTE
            FOR UPDATE
        ];
        Set<Id> completed = CRMQuoteIdentity.completedCases(caseIds);
        List<Case> pending = new List<Case>();
        Set<Id> accountIds = new Set<Id>();
        Set<String> emails = new Set<String>();
        for (Case request : accepted) {
            if (completed.contains(request.Id)) {
                continue;
            }
            pending.add(request);
            if (request.AccountId == null && request.ContactId != null) {
                request.AccountId = request.Contact.AccountId;
            }
            if (request.AccountId != null) {
                accountIds.add(request.AccountId);
            }
            if (request.Prospect_Email__c != null) {
                emails.add(request.Prospect_Email__c);
            }
        }
        if (pending.isEmpty()) {
            return;
        }

        Map<String, Contact> contacts = new Map<String, Contact>();
        Set<String> ambiguous = new Set<String>();
        List<Contact> found = [
            SELECT Id, AccountId, Email FROM Contact WHERE AccountId IN :accountIds AND Email IN :emails
        ];
        for (Contact person : found) {
            String key = contactKey(person.AccountId, person.Email);
            if (contacts.containsKey(key)) {
                ambiguous.add(key);
            }
            contacts.put(key, person);
        }

        Map<Id, Account> newAccounts = new Map<Id, Account>();
        for (Case request : pending) {
            if (request.AccountId == null) {
                if (String.isBlank(request.Prospect_Company__c)) {
                    throw new HandoffException('Select an Account or enter the prospect company before acceptance.');
                }
                newAccounts.put(request.Id, new Account(Name = request.Prospect_Company__c.trim()));
            }
        }
        if (!newAccounts.isEmpty()) {
            insert as user newAccounts.values();
        }

        Map<Id, Contact> caseContacts = new Map<Id, Contact>();
        List<Contact> newContacts = new List<Contact>();
        for (Case request : pending) {
            if (newAccounts.containsKey(request.Id)) {
                request.AccountId = newAccounts.get(request.Id).Id;
            }
            if (request.ContactId != null) {
                if (request.Contact.AccountId != request.AccountId) {
                    throw new HandoffException('Select a Contact belonging to the quote Account before acceptance.');
                }
                contacts.put(contactKey(request.AccountId, request.Contact.Email), new Contact(Id = request.ContactId));
                continue;
            }
            if (String.isBlank(request.Prospect_Email__c)) {
                throw new HandoffException('Select a Contact or enter an email before acceptance.');
            }
            String key = contactKey(request.AccountId, request.Prospect_Email__c);
            if (ambiguous.contains(key)) {
                throw new HandoffException('Multiple Contacts match this email. Select the Contact before acceptance.');
            }
            Contact person = contacts.get(key);
            if (person == null) {
                if (String.isBlank(request.Prospect_Last_Name__c)) {
                    throw new HandoffException('Enter the new Contact last name before acceptance.');
                }
                person = new Contact(AccountId = request.AccountId, LastName = request.Prospect_Last_Name__c.trim(),
                                     Email = request.Prospect_Email__c.trim());
                contacts.put(key, person);
                newContacts.add(person);
            }
            caseContacts.put(request.Id, person);
        }
        if (!newContacts.isEmpty()) {
            insert as user newContacts;
        }

        List<OpportunityStage> stages = [
            SELECT ApiName FROM OpportunityStage WHERE IsActive = true AND IsClosed = false ORDER BY SortOrder LIMIT 1
        ];
        if (stages.isEmpty()) {
            throw new HandoffException('Configure an active open Opportunity stage before accepting quotes.');
        }
        List<Opportunity> quotes = new List<Opportunity>();
        List<Case> customers = new List<Case>();
        for (Case request : pending) {
            Id contactId = request.ContactId == null ? caseContacts.get(request.Id).Id : request.ContactId;
            quotes.add(new Opportunity(Name = 'Quote - ' + request.CaseNumber, AccountId = request.AccountId,
                                       StageName = stages[0].ApiName, CloseDate = Date.today().addDays(30),
                                       Source_Case__c = request.Id, Quote_Contact__c = contactId));
            customers.add(new Case(Id = request.Id, AccountId = request.AccountId, ContactId = contactId));
        }
        update as user customers;
        CRMQuoteIdentity.insertQuotes(quotes);
    }

    private static String contactKey(Id accountId, String email) {
        return String.valueOf(accountId) + ':' + (email == null ? '' : email.trim().toLowerCase());
    }
}
