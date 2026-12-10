@IsTest
private class CRMCaseManagementTest {
    private static final String ACCOUNT_NAME = 'CRM test customer';
    private static final String DOCUMENT_TYPE = 'Documentation Copy';
    private static final String QUOTE_TYPE = 'New Contract Quote';

    @TestSetup
    static void records() {
        Set<String> names = new Set<String>{'CRM_Contract_Division', 'CRM_Document_Division', 'CRM_Sales_Team'};
        for (Group existing : [SELECT DeveloperName FROM Group WHERE Type = 'Queue' AND DeveloperName IN :names]) {
            names.remove(existing.DeveloperName);
        }
        List<Group> queues = new List<Group>();
        for (String name : names) {
            queues.add(new Group(Name = name, DeveloperName = name, Type = 'Queue'));
        }
        if (!queues.isEmpty()) {
            insert queues;
            List<QueueSobject> mappings = new List<QueueSobject>();
            for (Group queue : queues) {
                mappings.add(new QueueSobject(QueueId = queue.Id, SobjectType = 'Case'));
            }
            insert mappings;
        }
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Account customer = new Account(Name = ACCOUNT_NAME);
            insert customer;
            insert new Contact(AccountId = customer.Id, LastName = 'Request Driver', Email = 'crm-driver@example.test');
        }
    }

    @IsTest
    static void contractChangeRequiresContract() {
        Case request = requestOf('Contract Change');
        Database.SaveResult result = Database.insert(request, false);
        assertError(result, StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION, 'related Contract');
    }

    @IsTest
    static void documentsRouteToDocumentDivisionAndRerouteOnTypeChange() {
        Case request = requestOf(DOCUMENT_TYPE);
        insert request;
        System.assertEquals('CRM_Document_Division', owningQueue(request.Id));
        request.Request_Type__c = QUOTE_TYPE;
        update request;
        System.assertEquals('CRM_Sales_Team', owningQueue(request.Id));
        request.OwnerId = UserInfo.getUserId();
        update request;
        System.assertEquals(UserInfo.getUserId(), [SELECT OwnerId FROM Case WHERE Id = :request.Id].OwnerId);
    }

    @IsTest
    static void acceptingProspectCreatesCustomerAndOneOpportunityOnRetry() {
        Case request = requestOf(QUOTE_TYPE);
        request.AccountId = null;
        request.Prospect_Company__c = 'Fictitious Prospect';
        request.Prospect_Last_Name__c = 'Fictitious Driver';
        request.Prospect_Email__c = 'prospect@example.test';
        insert request;

        Test.startTest();
        request.Sales_Accepted__c = true;
        update request;
        request.Description = 'Technical note after handoff';
        update request;
        CRMSalesHandoff.Input retry = new CRMSalesHandoff.Input();
        retry.caseId = request.Id;
        CRMSalesHandoff.createQuotes(new List<CRMSalesHandoff.Input>{retry, retry});
        Test.stopTest();

        Case accepted = [SELECT AccountId, ContactId FROM Case WHERE Id = :request.Id];
        List<Opportunity> quotes = [
            SELECT AccountId, Quote_Contact__c, Source_Case_Key__c FROM Opportunity WHERE Source_Case__c = :request.Id
        ];
        System.assertNotEquals(null, accepted.AccountId);
        System.assertNotEquals(null, accepted.ContactId);
        System.assertEquals(1, quotes.size());
        System.assertEquals(accepted.AccountId, quotes[0].AccountId);
        System.assertEquals(accepted.ContactId, quotes[0].Quote_Contact__c);
        System.assertEquals(String.valueOf(request.Id), quotes[0].Source_Case_Key__c);
    }

    @IsTest
    static void thirdPartyRetryIsRejectedByUniqueKeyAndRetainsIdentity() {
        Case original = requestOf(DOCUMENT_TYPE);
        original.Source_System__c = 'Third Party';
        original.External_Request_Id__c = 'REQ-001';
        insert original;
        Case retry = requestOf(DOCUMENT_TYPE);
        retry.Source_System__c = 'Third Party';
        retry.External_Request_Id__c = '  REQ-001  ';
        assertError(Database.insert(retry, false), StatusCode.DUPLICATE_VALUE, null);
        System.assertEquals(1, [SELECT count() FROM Case WHERE External_Request_Key__c = 'third-party:REQ-001']);

        Case otherChannel = requestOf(DOCUMENT_TYPE);
        otherChannel.Source_System__c = 'Web';
        otherChannel.External_Request_Id__c = 'REQ-001';
        insert otherChannel;
        original.External_Request_Id__c = 'REQ-002';
        assertError(Database.update(original, false), StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION, 'immutable');
        Database.DeleteResult deletion = Database.delete(original, false);
        System.assert(!deletion.isSuccess(), 'Deleting the retry key would reopen the same request.');
    }

    @IsTest
    static void onlyBusinessProgressChangesStamp() {
        Case request = requestOf(DOCUMENT_TYPE);
        insert request;
        System.assertNotEquals(null, progress(request.Id), 'The intake itself counts as progress.');

        Datetime baseline = Datetime.newInstanceGmt(2024, 1, 1, 0, 0, 0);
        update new Case(Id = request.Id, Last_Business_Progress_Date__c = baseline, Description = 'Corrected typo');
        System.assertEquals(baseline, progress(request.Id), 'A technical edit must not stamp progress.');

        update new Case(Id = request.Id, Customer_Action_Required__c = true);
        System.assert(progress(request.Id) > baseline, 'A change in required customer action must stamp progress.');
    }

    @IsTest
    static void bulkAcceptsTwoHundredAndMatchesExistingContact() {
        Contact person = [SELECT Id, AccountId, Email FROM Contact WHERE Email = 'crm-driver@example.test'];
        List<Case> requests = new List<Case>();
        for (Integer index = 0; index < 200; index++) {
            requests.add(new Case(AccountId = person.AccountId, Origin = 'Phone', Subject = 'Bulk quote ' + index,
                                  Prospect_Email__c = person.Email, Request_Type__c = QUOTE_TYPE));
        }

        Test.startTest();
        insert requests;
        List<Case> accepted = new List<Case>();
        for (Case request : requests) {
            accepted.add(new Case(Id = request.Id, Sales_Accepted__c = true));
        }
        update accepted;
        Test.stopTest();

        Set<Id> requestIds = new Map<Id, Case>(requests).keySet();
        System.assertEquals(200, [SELECT count() FROM Opportunity WHERE Source_Case__c IN :requestIds
                                 AND AccountId = :person.AccountId AND Quote_Contact__c = :person.Id]);
        System.assertEquals(200, [SELECT count() FROM Case WHERE Id IN :requestIds
                                 AND ContactId = :person.Id AND Last_Business_Progress_Date__c != null]);
    }

    @IsTest
    static void verifiesRemainingIntakeRules() {
        Case documents = requestOf(DOCUMENT_TYPE);
        documents.AccountId = null;
        assertError(Database.insert(documents, false), StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION, 'Account or a Contract');
        Case quote = requestOf(QUOTE_TYPE);
        quote.AccountId = null;
        assertError(Database.insert(quote, false), StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION, 'prospect company');
        Case external = requestOf(DOCUMENT_TYPE);
        external.Source_System__c = 'Third Party';
        assertError(Database.insert(external, false), StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION, 'External Request ID');
        Case closing = requestOf(DOCUMENT_TYPE);
        closing.Status = [SELECT ApiName FROM CaseStatus WHERE IsClosed = true ORDER BY SortOrder LIMIT 1].ApiName;
        assertError(Database.insert(closing, false), StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION, 'Resolution');
        closing.Resolution__c = 'Documents supplied';
        insert closing;
    }

    @IsTest
    static void handoffCreatesOneSharedContactForTwoAcceptedCasesAndProtectsQuote() {
        Case first = requestOf(QUOTE_TYPE);
        Case second = requestOf(QUOTE_TYPE);
        for (Case request : new List<Case>{first, second}) {
            request.Prospect_Email__c = 'new-driver@example.test';
            request.Prospect_Last_Name__c = 'New driver';
            request.Sales_Accepted__c = true;
        }
        insert new List<Case>{first, second};

        Set<Id> ids = new Set<Id>{first.Id, second.Id};
        List<Opportunity> quotes = [SELECT Id, Quote_Contact__c FROM Opportunity WHERE Source_Case__c IN :ids];
        System.assertEquals(2, quotes.size());
        System.assertNotEquals(null, quotes[0].Quote_Contact__c);
        System.assertEquals(quotes[0].Quote_Contact__c, quotes[1].Quote_Contact__c);
        assertError(Database.update(new Opportunity(Id = quotes[0].Id, Source_Case__c = null), false),
                    StatusCode.FIELD_CUSTOM_VALIDATION_EXCEPTION, 'source Case');
        System.assert(!Database.delete(quotes[0], false).isSuccess());
    }

    @IsTest
    static void acceptsExistingContactWithoutExplicitCaseAccount() {
        Contact contact = [SELECT Id, AccountId FROM Contact WHERE Email = 'crm-driver@example.test'];
        Case request = new Case(ContactId = contact.Id, Origin = 'Phone', Subject = 'Quote from existing contact',
                                Request_Type__c = QUOTE_TYPE, Sales_Accepted__c = true);
        insert request;
        Opportunity quote = [SELECT AccountId, Quote_Contact__c FROM Opportunity WHERE Source_Case__c = :request.Id];
        System.assertEquals(contact.AccountId, quote.AccountId);
        System.assertEquals(contact.Id, quote.Quote_Contact__c);
    }

    @IsTest
    static void rollsBackAcceptanceWhenContactDetailsAreMissing() {
        Case request = requestOf(QUOTE_TYPE);
        insert request;
        request.Sales_Accepted__c = true;
        Database.SaveResult failure = Database.update(request, false);
        System.assert(!failure.isSuccess());
        System.assertEquals(false, [SELECT Sales_Accepted__c FROM Case WHERE Id = :request.Id].Sales_Accepted__c);
        System.assertEquals(0, [SELECT count() FROM Opportunity WHERE Source_Case__c = :request.Id]);
    }

    private static Case requestOf(String kind) {
        Id accountId = [SELECT Id FROM Account WHERE Name = :ACCOUNT_NAME].Id;
        return new Case(Subject = kind, Origin = 'Phone', AccountId = accountId, Request_Type__c = kind);
    }

    private static Datetime progress(Id requestId) {
        return [SELECT Last_Business_Progress_Date__c FROM Case WHERE Id = :requestId].Last_Business_Progress_Date__c;
    }

    private static String owningQueue(Id requestId) {
        Id owner = [SELECT OwnerId FROM Case WHERE Id = :requestId].OwnerId;
        return [SELECT DeveloperName FROM Group WHERE Id = :owner].DeveloperName;
    }

    private static void assertError(Database.SaveResult result, StatusCode code, String message) {
        System.assert(!result.isSuccess(), 'Expected a rejected record.');
        System.assertEquals(code, result.getErrors()[0].getStatusCode(), result.getErrors()[0].getMessage());
        if (message != null) {
            System.assert(result.getErrors()[0].getMessage().contains(message), result.getErrors()[0].getMessage());
        }
    }
}
