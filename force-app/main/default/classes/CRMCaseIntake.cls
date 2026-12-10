// Trigger-owned routing and identity. Queue lookup uses metadata developer names.
public without sharing class CRMCaseIntake {
    public static final String QUOTE = 'New Contract Quote';
    private static final String THIRD_PARTY = 'Third Party';
    private static final Map<String, String> DESTINATIONS = new Map<String, String>{
        'Contract Change' => 'CRM_Contract_Division',
        'Documentation Copy' => 'CRM_Document_Division',
        QUOTE => 'CRM_Sales_Team'
    };

    public static void prepare(List<Case> requests, Map<Id, Case> previous) {
        Map<String, List<Case>> toRoute = new Map<String, List<Case>>();
        List<Case> withoutResolution = new List<Case>();
        for (Case request : requests) {
            if (request.Request_Type__c != null && request.Source_System__c == null) {
                request.Source_System__c = 'Manual';
            }
            request.External_Request_Key__c = null;
            if (request.Source_System__c == THIRD_PARTY && !String.isBlank(request.External_Request_Id__c)) {
                request.External_Request_Id__c = request.External_Request_Id__c.trim();
                request.External_Request_Key__c = 'third-party:' + request.External_Request_Id__c;
            }
            if (request.Request_Type__c != null && String.isBlank(request.Resolution__c)) {
                withoutResolution.add(request);
            }

            Case prior = previous == null ? null : previous.get(request.Id);
            String destination = DESTINATIONS.get(request.Request_Type__c);
            if (destination != null && (prior == null || prior.Request_Type__c != request.Request_Type__c)) {
                if (!toRoute.containsKey(destination)) {
                    toRoute.put(destination, new List<Case>());
                }
                toRoute.get(destination).add(request);
            }
        }
        requireResolutionOnClosure(withoutResolution);
        if (toRoute.isEmpty()) {
            return;
        }

        Map<String, Id> destinations = new Map<String, Id>();
        List<Group> queues = [
            SELECT Id, DeveloperName FROM Group WHERE Type = 'Queue' AND DeveloperName IN :toRoute.keySet()
        ];
        for (Group queue : queues) {
            destinations.put(queue.DeveloperName, queue.Id);
        }
        for (String destination : toRoute.keySet()) {
            for (Case request : toRoute.get(destination)) {
                if (destinations.containsKey(destination)) {
                    request.OwnerId = destinations.get(destination);
                } else {
                    request.addError('The destination queue is unavailable. Contact your Salesforce administrator.');
                }
            }
        }
    }

    private static void requireResolutionOnClosure(List<Case> withoutResolution) {
        if (withoutResolution.isEmpty()) {
            return;
        }
        Set<String> closedStatuses = new Set<String>();
        List<CaseStatus> statuses = [SELECT ApiName FROM CaseStatus WHERE IsClosed = true];
        for (CaseStatus status : statuses) {
            closedStatuses.add(status.ApiName);
        }
        for (Case request : withoutResolution) {
            // Case.IsClosed is derived and can still describe the previously saved state here.
            if (closedStatuses.contains(request.Status)) {
                request.Resolution__c.addError('Enter a Resolution before closing this request.');
            }
        }
    }
}
