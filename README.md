# Salesforce Customer Request Management

Projeto Salesforce DX para pedidos de serviço, cotações e histórico de frota. Os metadados estão em `force-app/main/default`. Consulte o [ERD](docs/ERD.md), a [arquitetura técnica](docs/arquitetura.md) e o [relatório de execução](docs/relatorio.md).

## Fluxo de alterações no GitHub

Prepare as alterações em `develop` e abra um pull request de `develop` para `main`. O GitHub exige um pull request para atualizar `main`, bloqueia pushes diretos e verifica se o PR vem de `develop` deste repositório. Após o merge, sincronize a sua branch local com `origin/develop`.

## Validar e instalar na Developer Edition

Use Salesforce CLI e um administrador da Developer Edition. No PowerShell do Windows, use `sf.cmd` para chamar a CLI quando a política de execução bloquear `sf.ps1`. Se `sf.cmd` estiver fora do PATH, instale a CLI oficial ou indique o caminho completo.

```powershell
Set-Location 'C:\Silvio\VWFS\Salesforce'
java -version
javac -version
code --version
code --list-extensions | Select-String 'salesforce.salesforcedx-vscode'
sf.cmd --version
git --version

sf.cmd org list
# Apenas se CRM-DEV ainda não estiver autenticada, use a URL My Domain da Developer Edition.
sf.cmd org login web --instance-url 'https://<my-domain>.develop.my.salesforce.com' --alias CRM-DEV
sf.cmd project deploy start --dry-run --target-org CRM-DEV --source-dir force-app --test-level RunLocalTests --wait 30
sf.cmd project deploy start --target-org CRM-DEV --source-dir force-app --test-level RunLocalTests --wait 30
```

Confirme em Setup → Flows os dois Flows ativos. O pacote inclui a atribuição dos três layouts CRM ao perfil System Administrator para os registos sem record type. Para outros perfis ou record types, atribua os layouts em Object Manager → Page Layouts → Page Layout Assignment. Adicione os utilizadores às filas e atribua os Permission Sets correspondentes. Consulte o modelo de partilha na [arquitetura](docs/arquitetura.md).

## VS Code e testes Apex

O Salesforce Extension Pack **68.18.1** e o **Eclipse Temurin JDK 21.0.13.1 LTS** estão instalados. Neste projeto, `.vscode/settings.json` aponta `salesforcedx-vscode-apex.java.home` para o JDK 21 e configura o ambiente do terminal integrado. Noutra máquina, use o caminho local do JDK. Abra a pasta do projeto no VS Code e, se reconhecer a origem da pasta, confirme a confiança através de **Workspace Trust**. Abra um ficheiro `.cls` para ativar a extensão Apex.

Em 10 de dezembro de 2026 às 13:30:30, o log do VS Code registou `Apex Language Server initialized`. O processo ativo executava `apex-jorje-lsp.jar` e o seu executável Java devolveu a versão **21.0.13.1**.

No terminal integrado, a partir da pasta do projeto, execute:

```powershell
sf.cmd apex run test --target-org CRM-DEV --tests CRMCaseManagementTest --tests CRMFleetManagementTest --code-coverage --result-format human --wait 10
```

A execução `707ak00002Isxf2AAB`, iniciada às 13:24 na `CRM-DEV`, aprovou **19 de 19 métodos**, com **0 falhas** e **95,86% de cobertura** (255 de 266 linhas). A CLI mostra **96%** para esta execução e **95%** de cobertura global da org. Consulte a [cobertura por componente](docs/relatorio.md#cobertura-por-componente).

## Demonstração

```powershell
sf.cmd apex run --target-org CRM-DEV --file scripts/apex/seed-demo.apex
sf.cmd org open --target-org CRM-DEV
```

A carga usa dados fictícios e sai sem alterações se o Account marcador já existir. Abra **Customer Requests** no App Launcher, escolha a lista **All Cases** ou a vista da fila e procure `CRM DEMO`.

1. Abra **Documentation copy** e confirme a fila **Service - Document Division**. Crie um **Contract Change** sem Related Contract e tente gravar.
2. Abra **Quote to accept**, marque **Sales Accepted** e grave. Confirme Account e Contact e abra a lista **Quote Opportunities** no separador Related. Edite a descrição do Case e confirme que continua a existir uma única Opportunity.
3. Crie um Case **Documentation Copy** com o Account de demonstração, Source System **Third Party** e External Request ID `CRM-DEMO-001`. O pedido repetido é rejeitado.
4. Compare **Last Business Progress Date** após editar Description e depois após mudar **Customer Action Required**. Ao fechar, indique uma **Resolution**.
5. Abra o veículo VIN `CRMFLEETDEMA00001`. Confirme os vínculos consecutivos com janeiro e fevereiro. Tente ligá-lo ao contrato **CRM DEMO - boundary conflict**, que começa a 31 de janeiro. O vínculo é rejeitado. Tente criar um Driver Assignment no mesmo contrato com esse veículo. A falta de vínculo é rejeitada.
6. Observe os testes de DML parcial e as operações de 200 registos no relatório Apex. O [relatório](docs/relatorio.md) mapeia os dez cenários para os métodos.

Para repetir a prova de concorrência em PowerShell 7, execute `./scripts/verify-concurrency.ps1 -TargetOrg CRM-DEV -SalesforceCli sf.cmd`. O script cria uma fixture fictícia com VIN único, envia duas gravações em paralelo e verifica que persistiu uma única associação. A fixture fica disponível na org com o prefixo `CRM RACE`.
