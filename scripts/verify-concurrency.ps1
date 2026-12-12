#requires -Version 7.0
param(
    [string]$TargetOrg = 'CRM-DEV',
    [string]$SalesforceCli = 'sf'
)

$ErrorActionPreference = 'Stop'
$cli = (Get-Command $SalesforceCli).Source
$vin = 'CRMRACE' + [guid]::NewGuid().ToString('N').Substring(0, 10).ToUpperInvariant()
$apex = @"
Account customer = new Account(Name = 'CRM RACE $vin');
insert customer;
Vehicle__c vehicle = new Vehicle__c(VIN__c = '$vin');
insert vehicle;
Date startDay = Date.newInstance(2027, 3, 1);
Date endDay = Date.newInstance(2027, 3, 31);
List<Contract> periods = new List<Contract>{
    new Contract(AccountId = customer.Id, StartDate = startDay, ContractTerm = 1, CRM_End_Date__c = endDay),
    new Contract(AccountId = customer.Id, StartDate = startDay, ContractTerm = 1, CRM_End_Date__c = endDay)
};
insert periods;
System.debug(LoggingLevel.ERROR, 'CRM_RACE_FIXTURE=' + periods[0].Id + ',' + periods[1].Id + ',' + vehicle.Id);
"@
$tempFile = Join-Path ([System.IO.Path]::GetTempPath()) "crm-race-$vin.apex"
try {
    Set-Content -LiteralPath $tempFile -Value $apex -Encoding utf8NoBOM
    $fixture = (& $cli apex run --target-org $TargetOrg --file $tempFile --json) -join "`n"
    if ($LASTEXITCODE -ne 0) {
        $problem = $fixture | ConvertFrom-Json
        throw "Falha na criação da fixture CRM RACE. $($problem.message)"
    }
    if ($fixture -notmatch 'CRM_RACE_FIXTURE=([a-zA-Z0-9]{15,18}),([a-zA-Z0-9]{15,18}),([a-zA-Z0-9]{15,18})') {
        throw 'A Salesforce não devolveu os três identificadores da fixture CRM RACE no log.'
    }
    $contracts = @($Matches[1], $Matches[2])
    $vehicle = $Matches[3]
} finally {
    Remove-Item -LiteralPath $tempFile
}

$attempts = $contracts | ForEach-Object -ThrottleLimit 2 -Parallel {
    $command = $using:cli
    $target = $using:TargetOrg
    $vehicleId = $using:vehicle
    $contractId = $_
    $result = (& $command data create record --target-org $target --sobject Contract_Vehicle__c --values "Contract__c=$contractId Vehicle__c=$vehicleId" --json) -join "`n"
    [pscustomobject]@{ Contract = $contractId; Success = ($LASTEXITCODE -eq 0); Result = $result }
}

$successful = @($attempts | Where-Object Success)
$rejected = @($attempts | Where-Object { -not $_.Success })
if ($successful.Count -ne 1 -or $rejected.Count -ne 1) {
    throw "Esperava exatamente uma gravação e uma rejeição. Resultados: $($attempts.Result -join ' | ')"
}

$rejection = $rejected[0].Result
if ($rejection -match 'UNABLE_TO_LOCK_ROW|System\.QueryException:\s*Record Currently Unavailable:') {
    $retryContract = $rejected[0].Contract
    $rejection = (& $cli data create record --target-org $TargetOrg --sobject Contract_Vehicle__c --values "Contract__c=$retryContract Vehicle__c=$vehicle" --json) -join "`n"
}
if ($rejection -notmatch 'The vehicle already belongs to a contract on one or more of these dates') {
    throw "A rejeição ocorreu por uma causa diferente de sobreposição. $rejection"
}

$check = & $cli data query --target-org $TargetOrg --query "SELECT Id FROM Contract_Vehicle__c WHERE Vehicle__c = '$vehicle'" --json |
    ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or $check.result.totalSize -ne 1) {
    throw 'A consulta final não encontrou exatamente uma associação.'
}
[pscustomobject]@{ VehicleVIN = $vin; Requests = 2; Succeeded = 1; Rejected = 1; Persisted = 1 } | ConvertTo-Json
