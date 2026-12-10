# Modelo de dados

```mermaid
erDiagram
    ACCOUNT o|--o{ CONTACT : "conta do contacto"
    ACCOUNT ||--o{ CONTRACT : "cliente"
    ACCOUNT o|--o{ CASE : "cliente"
    CONTACT o|--o{ CASE : "contacto"
    CONTRACT o|--o{ CASE : "contrato relacionado"
    VEHICLE o|--o{ CASE : "veiculo relacionado"
    CONTRACT ||--o{ CONTRACT_VEHICLE : "periodo"
    VEHICLE ||--o{ CONTRACT_VEHICLE : "historico"
    CONTACT ||--o{ DRIVER_ASSIGNMENT : "condutor"
    CONTRACT ||--o{ DRIVER_ASSIGNMENT : "contrato"
    VEHICLE ||--o{ DRIVER_ASSIGNMENT : "veiculo"
    ACCOUNT o|--o{ OPPORTUNITY : "cliente"
    CONTACT o|--o{ OPPORTUNITY : "contacto da cotacao"
    CASE o|--o| OPPORTUNITY : "origem da cotacao"

    CONTRACT {
        date StartDate
        date CRM_End_Date__c "precede EndDate"
        boolean CRM_Cancelled__c
    }
    VEHICLE {
        text VIN__c UK
    }
    CONTRACT_VEHICLE {
        text Assignment_Key__c UK "Contrato e veiculo"
    }
    DRIVER_ASSIGNMENT {
        text Assignment_Key__c UK "Contrato, veiculo e condutor"
    }
    CASE {
        text External_Request_Key__c UK
        datetime Last_Business_Progress_Date__c
        boolean Sales_Accepted__c
    }
    OPPORTUNITY {
        text Source_Case_Key__c UK
    }
```

O condutor é um Contact. Os lookups obrigatórios com exclusão restrita mantêm histórico e permitem controlar a partilha dos dois objetos de junção de forma independente. O trigger de Driver Assignment confirma que o par Contract/Vehicle existe antes de persistir o condutor. Cada Opportunity de cotação guarda a referência ao Case e ao Contact escolhido. As restantes Opportunities continuam disponíveis para os processos existentes.
