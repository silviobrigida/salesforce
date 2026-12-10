// Referential integrity across all records, including rows hidden by sharing.
public without sharing class CRMFleetAssignments {
    public static final String CANCELLED = 'A cancelled contract cannot receive new assignments.';
    public static final String VEHICLE_REQUIRED = 'This vehicle must belong to the selected contract.';
    public static final String KEEP_HISTORY = 'Contractual assignments are retained for history.';

    public static void prepareVehicles(List<Contract_Vehicle__c> assignments) {
        Set<Id> contractIds = new Set<Id>();
        for (Contract_Vehicle__c assignment : assignments) {
            contractIds.add(assignment.Contract__c);
        }
        Map<Id, Contract> contracts = lockContracts(contractIds);
        for (Contract_Vehicle__c assignment : assignments) {
            Contract contract = contracts.get(assignment.Contract__c);
            if (contract != null && contract.CRM_Cancelled__c) {
                assignment.addError(CANCELLED);
            }
            assignment.Assignment_Key__c = pair(assignment.Contract__c, assignment.Vehicle__c);
        }
    }

    public static void prepareDrivers(List<Driver_Assignment__c> assignments) {
        Set<Id> contractIds = new Set<Id>();
        Set<String> pairs = new Set<String>();
        for (Driver_Assignment__c assignment : assignments) {
            contractIds.add(assignment.Contract__c);
            pairs.add(pair(assignment.Contract__c, assignment.Vehicle__c));
        }
        Map<Id, Contract> contracts = lockContracts(contractIds);
        Set<String> allowedPairs = new Set<String>();
        List<Contract_Vehicle__c> vehicles = [
            SELECT Assignment_Key__c FROM Contract_Vehicle__c WHERE Assignment_Key__c IN :pairs
        ];
        for (Contract_Vehicle__c vehicle : vehicles) {
            allowedPairs.add(vehicle.Assignment_Key__c);
        }
        for (Driver_Assignment__c assignment : assignments) {
            Contract contract = contracts.get(assignment.Contract__c);
            String contractVehicle = pair(assignment.Contract__c, assignment.Vehicle__c);
            if (contract != null && contract.CRM_Cancelled__c) {
                assignment.addError(CANCELLED);
            } else if (!allowedPairs.contains(contractVehicle)) {
                assignment.addError(VEHICLE_REQUIRED);
            }
            assignment.Assignment_Key__c = contractVehicle + ':' + assignment.Driver__c;
        }
    }

    private static Map<Id, Contract> lockContracts(Set<Id> contractIds) {
        contractIds.remove(null);
        return new Map<Id, Contract>([
            SELECT Id, CRM_Cancelled__c FROM Contract WHERE Id IN :contractIds FOR UPDATE
        ]);
    }

    private static String pair(Id contractId, Id vehicleId) {
        return String.valueOf(contractId) + ':' + String.valueOf(vehicleId);
    }
}
