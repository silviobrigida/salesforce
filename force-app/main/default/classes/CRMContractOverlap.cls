// Global invariant. Visibility of the initiating user cannot hide conflicting assignments.
public without sharing class CRMContractOverlap {
    public static final String CONFLICT = 'The vehicle already belongs to a contract on one or more of these dates.';

    public static void afterAssignmentInsert(List<Contract_Vehicle__c> inserted) {
        Set<Id> vehicles = new Set<Id>();
        Map<Id, SObject> affected = new Map<Id, SObject>();
        for (Contract_Vehicle__c assignment : inserted) {
            vehicles.add(assignment.Vehicle__c);
            affected.put(assignment.Id, assignment);
        }
        validate(vehicles, affected, new Map<Id, SObject>());
    }

    public static void afterContractUpdate(List<Contract> updated, Map<Id, Contract> previous) {
        Map<Id, SObject> affected = new Map<Id, SObject>();
        for (Contract contract : updated) {
            Contract prior = previous.get(contract.Id);
            if (prior.StartDate != contract.StartDate || prior.EndDate != contract.EndDate
                || prior.ContractTerm != contract.ContractTerm || prior.CRM_End_Date__c != contract.CRM_End_Date__c) {
                affected.put(contract.Id, contract);
            }
        }
        if (affected.isEmpty()) {
            return;
        }

        Set<Id> vehicles = new Set<Id>();
        List<Contract_Vehicle__c> assignments = [
            SELECT Vehicle__c FROM Contract_Vehicle__c WHERE Contract__c IN :affected.keySet()
        ];
        for (Contract_Vehicle__c assignment : assignments) {
            vehicles.add(assignment.Vehicle__c);
        }
        validate(vehicles, new Map<Id, SObject>(), affected);
    }

    private static void validate(Set<Id> vehicles, Map<Id, SObject> inserted, Map<Id, SObject> changed) {
        if (vehicles.isEmpty()) {
            return;
        }
        // Lock rows that exist even for vehicles with no committed associations yet.
        // Re-read relationships after acquiring the locks to see the winning transaction's writes.
        List<Vehicle__c> locked = [SELECT Id FROM Vehicle__c WHERE Id IN :vehicles FOR UPDATE];
        List<Contract_Vehicle__c> assignments = [
            SELECT Id, Vehicle__c, Contract__c, Contract__r.StartDate, Contract__r.EndDate, Contract__r.CRM_End_Date__c
            FROM Contract_Vehicle__c WHERE Vehicle__c IN :vehicles
        ];

        Map<Id, List<Period>> schedules = new Map<Id, List<Period>>();
        for (Contract_Vehicle__c assignment : assignments) {
            if (!schedules.containsKey(assignment.Vehicle__c)) {
                schedules.put(assignment.Vehicle__c, new List<Period>());
            }
            schedules.get(assignment.Vehicle__c).add(new Period(assignment));
        }

        Set<Id> flagged = new Set<Id>();
        for (List<Period> periods : schedules.values()) {
            periods.sort();
            Date latestPriorEnd;
            for (Integer index = 0; index < periods.size(); index++) {
                Period period = periods[index];
                Boolean overlapsPrior = latestPriorEnd != null && latestPriorEnd >= period.firstDay;
                Boolean overlapsNext = index + 1 < periods.size() && periods[index + 1].firstDay <= period.lastDay;
                if (overlapsPrior || overlapsNext) {
                    SObject affected = inserted.get(period.assignmentId);
                    if (affected == null) {
                        affected = changed.get(period.contractId);
                    }
                    if (affected != null && flagged.add((Id) affected.get('Id'))) {
                        affected.addError(CONFLICT);
                    }
                }
                if (latestPriorEnd == null || latestPriorEnd < period.lastDay) {
                    latestPriorEnd = period.lastDay;
                }
            }
        }
    }

    private class Period implements Comparable {
        private Id assignmentId;
        private Id contractId;
        private Date firstDay;
        private Date lastDay;

        private Period(Contract_Vehicle__c assignment) {
            assignmentId = assignment.Id;
            contractId = assignment.Contract__c;
            Contract contract = assignment.Contract__r;
            // Legacy rows with unknown boundaries reserve the full unknown part of the range.
            firstDay = contract.StartDate == null ? Date.newInstance(1, 1, 1) : contract.StartDate;
            lastDay = contract.CRM_End_Date__c == null ? contract.EndDate : contract.CRM_End_Date__c;
            if (lastDay == null) {
                lastDay = Date.newInstance(9999, 12, 31);
            }
        }

        public Integer compareTo(Object other) {
            Date otherStart = ((Period) other).firstDay;
            if (firstDay == otherStart) {
                return 0;
            }
            return firstDay < otherStart ? -1 : 1;
        }
    }
}
