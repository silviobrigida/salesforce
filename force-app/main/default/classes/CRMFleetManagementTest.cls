@IsTest
private class CRMFleetManagementTest {
    private static final Date JAN = Date.newInstance(2027, 1, 1);
    private static final Date JAN_END = Date.newInstance(2027, 1, 31);
    private static final Date FEB = Date.newInstance(2027, 2, 1);
    private static final Date FEB_END = Date.newInstance(2027, 2, 28);
    private static final String CUSTOMER = 'CRM fleet test account';

    @TestSetup
    static void records() {
        Account customer = new Account(Name = CUSTOMER);
        insert customer;
        insert new List<Contact>{
            new Contact(AccountId = customer.Id, LastName = 'Driver A'),
            new Contact(AccountId = customer.Id, LastName = 'Driver B')
        };
        insert new List<Vehicle__c>{vehicle(1), vehicle(2)};
    }

    @IsTest
    static void allowsAdjacentContractsAndPreservesHistoricalAssignments() {
        List<Contract> periods = consecutiveContracts();
        Id vehicleId = vehicleId(1);
        List<Contract_Vehicle__c> links = new List<Contract_Vehicle__c>{
            link(periods[0].Id, vehicleId), link(periods[1].Id, vehicleId)
        };
        insert links;
        System.assertEquals(2, [SELECT count() FROM Contract_Vehicle__c WHERE Vehicle__c = :vehicleId]);
        System.assert(!Database.delete(links[0], false).isSuccess(), 'The older link stays in history.');
    }

    @IsTest
    static void rejectsPersistedConflictIncludingSameCalendarDay() {
        List<Contract> periods = consecutiveContracts();
        Id vehicleId = vehicleId(1);
        insert link(periods[0].Id, vehicleId);
        periods[1].StartDate = JAN_END;
        update periods[1];
        assertFailure(Database.insert(link(periods[1].Id, vehicleId), false), CRMContractOverlap.CONFLICT);
        System.assertEquals(1, [SELECT count() FROM Contract_Vehicle__c WHERE Vehicle__c = :vehicleId]);
    }

    @IsTest
    static void rejectsOverlappingLinksInSamePartialTransaction() {
        List<Contract> periods = consecutiveContracts();
        periods[1].StartDate = JAN_END;
        update periods[1];
        Id firstVehicle = vehicleId(1);
        Id otherVehicle = vehicleId(2);
        List<Database.SaveResult> results = Database.insert(new List<Contract_Vehicle__c>{
            link(periods[0].Id, firstVehicle), link(periods[1].Id, firstVehicle), link(periods[1].Id, otherVehicle)
        }, false);
        assertFailure(results[0], CRMContractOverlap.CONFLICT);
        assertFailure(results[1], CRMContractOverlap.CONFLICT);
        System.assert(results[2].isSuccess());
    }

    @IsTest
    static void rejectsConflictingDateEditAndAllowsCoordinatedChange() {
        List<Contract> periods = consecutiveContracts();
        Id vehicleId = vehicleId(1);
        insert new List<Contract_Vehicle__c>{link(periods[0].Id, vehicleId), link(periods[1].Id, vehicleId)};

        periods[0].CRM_End_Date__c = FEB;
        assertFailure(Database.update(periods[0], false), CRMContractOverlap.CONFLICT);
        periods[1].StartDate = FEB.addDays(1);
        update periods;
        System.assertEquals(2, [SELECT count() FROM Contract_Vehicle__c WHERE Vehicle__c = :vehicleId]);
        Id firstContractId = periods[0].Id;
        System.assertEquals(FEB, [SELECT CRM_End_Date__c FROM Contract WHERE Id = :firstContractId].CRM_End_Date__c);
    }

    @IsTest
    static void cancelledContractRetainsDatesAndRejectsNewAssignments() {
        List<Contract> periods = consecutiveContracts();
        Id vehicleId = vehicleId(1);
        insert link(periods[0].Id, vehicleId);
        Id firstContractId = periods[0].Id;
        Id driverId = [SELECT Id FROM Contact WHERE LastName = 'Driver A'].Id;
        Driver_Assignment__c first = driver(firstContractId, vehicleId, driverId);
        insert first;
        update new Contract(Id = firstContractId, CRM_Cancelled__c = true);
        assertFailure(Database.insert(link(firstContractId, vehicleId(2)), false), CRMFleetAssignments.CANCELLED);
        Id differentDriver = [SELECT Id FROM Contact WHERE LastName = 'Driver B'].Id;
        assertFailure(Database.insert(driver(firstContractId, vehicleId, differentDriver), false),
                      CRMFleetAssignments.CANCELLED);
        periods[1].StartDate = JAN_END;
        update periods[1];
        assertFailure(Database.insert(link(periods[1].Id, vehicleId), false), CRMContractOverlap.CONFLICT);
        System.assertEquals(1, [SELECT count() FROM Driver_Assignment__c WHERE Contract__c = :firstContractId]);
    }

    @IsTest
    static void requiresMatchingContractVehicleForDriver() {
        List<Contract> periods = consecutiveContracts();
        Id vehicleId = vehicleId(1);
        insert link(periods[0].Id, vehicleId);
        Id driverId = [SELECT Id FROM Contact WHERE LastName = 'Driver A'].Id;
        assertFailure(Database.insert(driver(periods[1].Id, vehicleId, driverId), false),
                      CRMFleetAssignments.VEHICLE_REQUIRED);
    }

    @IsTest
    static void driversAreManyToManyButCombinationIsUnique() {
        Id contractId = consecutiveContracts()[0].Id;
        Id firstVehicle = vehicleId(1);
        Id secondVehicle = vehicleId(2);
        insert new List<Contract_Vehicle__c>{link(contractId, firstVehicle), link(contractId, secondVehicle)};
        List<Contact> drivers = [SELECT Id FROM Contact WHERE LastName IN ('Driver A', 'Driver B') ORDER BY LastName];
        List<Driver_Assignment__c> assignments = new List<Driver_Assignment__c>{
            driver(contractId, firstVehicle, drivers[0].Id), driver(contractId, firstVehicle, drivers[1].Id),
            driver(contractId, secondVehicle, drivers[0].Id)
        };
        insert assignments;
        System.assertEquals(3, [SELECT count() FROM Driver_Assignment__c WHERE Contract__c = :contractId]);
        Database.SaveResult duplicate = Database.insert(driver(contractId, firstVehicle, drivers[0].Id), false);
        System.assert(!duplicate.isSuccess());
        System.assertEquals(StatusCode.DUPLICATE_VALUE, duplicate.getErrors()[0].getStatusCode());
        System.assert(!Database.delete(assignments[0], false).isSuccess());
    }

    @IsTest
    static void bulkProcessesTwoHundredLinksDriversAndContractDateChanges() {
        Id customer = [SELECT Id FROM Account WHERE Name = :CUSTOMER].Id;
        Id person = [SELECT Id FROM Contact WHERE LastName = 'Driver A'].Id;
        List<Vehicle__c> vehicles = new List<Vehicle__c>();
        List<Contract> periods = new List<Contract>();
        for (Integer index = 0; index < 200; index++) {
            vehicles.add(vehicle(index + 100));
            periods.add(contract(customer, JAN, JAN_END));
        }
        insert vehicles;
        insert periods;
        List<Contract_Vehicle__c> links = new List<Contract_Vehicle__c>();
        List<Driver_Assignment__c> assignments = new List<Driver_Assignment__c>();
        for (Integer index = 0; index < 200; index++) {
            links.add(link(periods[index].Id, vehicles[index].Id));
            assignments.add(driver(periods[index].Id, vehicles[index].Id, person));
            periods[index].CRM_End_Date__c = FEB;
        }

        Test.startTest();
        insert links;
        insert assignments;
        update periods;
        Test.stopTest();

        System.assertEquals(200, [SELECT count() FROM Contract_Vehicle__c]);
        System.assertEquals(200, [SELECT count() FROM Driver_Assignment__c]);
        System.assertEquals(200, [SELECT count() FROM Contract WHERE CRM_End_Date__c = :FEB]);
    }

    @IsTest
    static void rejectsEndBeforeStart() {
        Id customer = [SELECT Id FROM Account WHERE Name = :CUSTOMER].Id;
        assertFailure(Database.insert(contract(customer, FEB, JAN_END), false), 'on or after');
    }

    private static List<Contract> consecutiveContracts() {
        Id customer = [SELECT Id FROM Account WHERE Name = :CUSTOMER].Id;
        List<Contract> periods = new List<Contract>{contract(customer, JAN, JAN_END), contract(customer, FEB, FEB_END)};
        insert periods;
        return periods;
    }

    private static Contract contract(Id accountId, Date startDay, Date endDay) {
        return new Contract(AccountId = accountId, StartDate = startDay, ContractTerm = 1, CRM_End_Date__c = endDay);
    }

    private static Vehicle__c vehicle(Integer index) {
        return new Vehicle__c(VIN__c = 'CRMFLEETDEMA' + String.valueOf(index).leftPad(5, '0'));
    }

    private static Id vehicleId(Integer index) {
        String vin = vehicle(index).VIN__c;
        return [SELECT Id FROM Vehicle__c WHERE VIN__c = :vin].Id;
    }

    private static Contract_Vehicle__c link(Id contractId, Id vehicleId) {
        return new Contract_Vehicle__c(Contract__c = contractId, Vehicle__c = vehicleId);
    }

    private static Driver_Assignment__c driver(Id contractId, Id vehicleId, Id contactId) {
        return new Driver_Assignment__c(Contract__c = contractId, Vehicle__c = vehicleId, Driver__c = contactId);
    }

    private static void assertFailure(Database.SaveResult result, String message) {
        System.assert(!result.isSuccess(), 'Expected a rejected record.');
        System.assert(result.getErrors()[0].getMessage().contains(message), result.getErrors()[0].getMessage());
    }
}
