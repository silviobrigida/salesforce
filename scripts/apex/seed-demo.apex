String marker = 'CRM DEMO - Tejo Mobilidade';
if ([SELECT count() FROM Account WHERE Name = :marker] > 0) {
    System.debug(LoggingLevel.ERROR, 'CRM_DEMO_ALREADY_PRESENT');
} else {
    Account customer = new Account(Name = marker);
    insert customer;
    List<Contact> drivers = new List<Contact>{
        new Contact(AccountId = customer.Id, FirstName = 'Inês', LastName = 'Tejo', Email = 'ines.tejo@example.test'),
        new Contact(AccountId = customer.Id, FirstName = 'Miguel', LastName = 'Serra', Email = 'miguel.serra@example.test')
    };
    insert drivers;
    List<Vehicle__c> vehicles = new List<Vehicle__c>{
        new Vehicle__c(VIN__c = 'CRMFLEETDEMA00001', Registration__c = 'AA-00-AB', Model__c = 'Demo Van'),
        new Vehicle__c(VIN__c = 'CRMFLEETDEMA00002', Registration__c = 'AA-00-AC', Model__c = 'Demo City')
    };
    insert vehicles;
    List<Contract> periods = new List<Contract>{
        new Contract(AccountId = customer.Id, StartDate = Date.newInstance(2027, 1, 1), ContractTerm = 1,
                     CRM_End_Date__c = Date.newInstance(2027, 1, 31), Description = 'CRM DEMO - January'),
        new Contract(AccountId = customer.Id, StartDate = Date.newInstance(2027, 2, 1), ContractTerm = 1,
                     CRM_End_Date__c = Date.newInstance(2027, 2, 28), Description = 'CRM DEMO - February'),
        new Contract(AccountId = customer.Id, StartDate = Date.newInstance(2027, 1, 31), ContractTerm = 1,
                     CRM_End_Date__c = Date.newInstance(2027, 2, 15), Description = 'CRM DEMO - boundary conflict')
    };
    insert periods;
    insert new List<Contract_Vehicle__c>{
        new Contract_Vehicle__c(Contract__c = periods[0].Id, Vehicle__c = vehicles[0].Id),
        new Contract_Vehicle__c(Contract__c = periods[1].Id, Vehicle__c = vehicles[0].Id),
        new Contract_Vehicle__c(Contract__c = periods[1].Id, Vehicle__c = vehicles[1].Id)
    };
    insert new List<Driver_Assignment__c>{
        new Driver_Assignment__c(Contract__c = periods[0].Id, Vehicle__c = vehicles[0].Id, Driver__c = drivers[0].Id),
        new Driver_Assignment__c(Contract__c = periods[1].Id, Vehicle__c = vehicles[0].Id, Driver__c = drivers[0].Id),
        new Driver_Assignment__c(Contract__c = periods[1].Id, Vehicle__c = vehicles[0].Id, Driver__c = drivers[1].Id),
        new Driver_Assignment__c(Contract__c = periods[1].Id, Vehicle__c = vehicles[1].Id, Driver__c = drivers[1].Id)
    };
    insert new List<Case>{
        new Case(Subject = 'CRM DEMO - Contract change', Origin = 'Phone', Request_Type__c = 'Contract Change',
                 AccountId = customer.Id, ContactId = drivers[0].Id, Related_Contract__c = periods[0].Id,
                 Related_Vehicle__c = vehicles[0].Id),
        new Case(Subject = 'CRM DEMO - Documentation copy', Origin = 'Phone', Request_Type__c = 'Documentation Copy',
                 AccountId = customer.Id, ContactId = drivers[0].Id, Related_Contract__c = periods[0].Id),
        new Case(Subject = 'CRM DEMO - Third-party request', Origin = 'Phone', Request_Type__c = 'Documentation Copy',
                 Source_System__c = 'Third Party', External_Request_Id__c = 'CRM-DEMO-001', AccountId = customer.Id),
        new Case(Subject = 'CRM DEMO - Quote to accept', Origin = 'Phone', Request_Type__c = 'New Contract Quote',
                 Prospect_Company__c = 'CRM DEMO - Maré Autocarros', Prospect_Last_Name__c = 'Costa',
                 Prospect_Email__c = 'costa@example.test'),
        new Case(Subject = 'CRM DEMO - Accepted quote', Origin = 'Phone', Request_Type__c = 'New Contract Quote',
                 AccountId = customer.Id, ContactId = drivers[0].Id, Sales_Accepted__c = true)
    };
    System.debug(LoggingLevel.ERROR, 'CRM_DEMO_CREATED');
}
