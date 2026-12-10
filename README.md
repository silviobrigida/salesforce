# Salesforce Customer Request Management

Projeto Salesforce DX para pedidos de serviço, cotações e histórico de frota. Os metadados estão em `force-app/main/default`. Consulte o [ERD](docs/ERD.md), a [arquitetura técnica](docs/arquitetura.md) e o [relatório de execução](docs/relatorio.md).

## Validar e instalar na Developer Edition

Use Salesforce CLI e um administrador da Developer Edition. Se `sf` estiver fora do PATH, instale a CLI oficial ou use o caminho completo para o executável. No VS Code, instale o Salesforce Extension Pack e aponte o Apex Language Server para o JDK 21.

```powershell
Set-Location 'C:\Silvio\VWFS\Salesforce'
java -version
javac -version
code --version
code --list-extensions | Select-String 'salesforce.salesforcedx-vscode'
sf --version
git --version

sf org list
# Apenas se CRM-DEV ainda não estiver autenticada, use a URL My Domain da Developer Edition.
sf org login web --instance-url 'https://<my-domain>.develop.my.salesforce.com' --alias CRM-DEV
sf project deploy start --dry-run --target-org CRM-DEV --source-dir force-app --test-level RunLocalTests --wait 30
sf project deploy start --target-org CRM-DEV --source-dir force-app --test-level RunLocalTests --wait 30
sf apex run test --target-org CRM-DEV --tests CRMCaseManagementTest,CRMFleetManagementTest --code-coverage --result-format human --wait 30
```

Confirme em Setup → Flows os dois Flows ativos. O pacote inclui a atribuição dos três layouts CRM ao perfil System Administrator para os registos sem record type. Para outros perfis ou record types, atribua os layouts em Object Manager → Page Layouts → Page Layout Assignment. Adicione os utilizadores às filas e atribua os Permission Sets correspondentes. Consulte o modelo de partilha na [arquitetura](docs/arquitetura.md).

## Demonstração

```powershell
sf apex run --target-org CRM-DEV --file scripts/apex/seed-demo.apex
sf org open --target-org CRM-DEV
```

A carga usa dados fictícios e sai sem alterações se o Account marcador já existir. Abra **Customer Requests** no App Launcher, escolha a lista **All Cases** ou a vista da fila e procure `CRM DEMO`.

1. Abra **Documentation copy** e confirme a fila **Service - Document Division**. Crie um **Contract Change** sem Related Contract e tente gravar.
2. Abra **Quote to accept**, marque **Sales Accepted** e grave. Confirme Account e Contact e abra a lista **Quote Opportunities** no separador Related. Edite a descrição do Case e confirme que continua a existir uma única Opportunity.
3. Crie um Case **Documentation Copy** com o Account de demonstração, Source System **Third Party** e External Request ID `CRM-DEMO-001`. O pedido repetido é rejeitado.
4. Compare **Last Business Progress Date** após editar Description e depois após mudar **Customer Action Required**. Ao fechar, indique uma **Resolution**.
5. Abra o veículo VIN `CRMFLEETDEMA00001`. Confirme os vínculos consecutivos com janeiro e fevereiro. Tente ligá-lo ao contrato **CRM DEMO - boundary conflict**, que começa a 31 de janeiro. O vínculo é rejeitado. Tente criar um Driver Assignment no mesmo contrato com esse veículo. A falta de vínculo é rejeitada.
6. Observe os testes de DML parcial e as operações de 200 registos no relatório Apex. O [relatório](docs/relatorio.md) mapeia os dez cenários para os métodos.

Para repetir a prova de concorrência em PowerShell 7, execute `./scripts/verify-concurrency.ps1 -TargetOrg CRM-DEV`. O script cria uma fixture fictícia com VIN único, envia duas gravações em paralelo e verifica que persistiu uma única associação. A fixture fica disponível na org com o prefixo `CRM RACE`.
