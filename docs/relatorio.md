# Relatório de implementação

**Salesforce Customer Request Management** · 10 de dezembro de 2026

Projeto em `C:\Silvio\VWFS\Salesforce` · Developer Edition `CRM-DEV`

## Validação final do deploy na CRM-DEV

| Verificação | Resultado |
|---|---|
| Commit de `main` validado | `2263fd0870efe04674645746be9b9d7c5e436e8b` |
| ID da validação | `0Afak00000wKlB3CAK` |
| Resultado | **Succeeded** · 74 componentes validados, 0 erros de componentes |
| Testes Apex | **19 de 19 aprovados**, 0 falhas · 10 em `CRMCaseManagementTest` e 9 em `CRMFleetManagementTest` |
| Cobertura Apex da validação | **95,86%** · 255 de 266 linhas executáveis, 0 avisos de cobertura |
| Alterações aplicadas à `CRM-DEV` | **Nenhuma** · a Salesforce confirmou `checkOnly: true` |

A validação foi executada a partir de uma cópia extraída diretamente do commit de `origin/main`, com a CLI em modo `--dry-run` e o nível de testes `RunLocalTests`.

## Proteção da branch main no GitHub

O repositório público usa `main` como branch predefinida e `develop` para preparar alterações. A regra ativa de `main` exige um pull request e o check obrigatório do GitHub Actions `Verify PR is from develop`. O check valida se o PR foi aberto a partir de `develop` do próprio repositório. A regra também bloqueia force pushes e a eliminação de `main`, sem exceções configuradas. [Regra de proteção da main](https://github.com/silviobrigida/salesforce/rules?ref=refs%2Fheads%2Fmain)

| Teste | Resultado verificado |
|---|---|
| Push direto para `main` com a conta proprietária | **Bloqueado**. O GitHub devolveu `GH013` e indicou que as alterações exigem um pull request. |
| PR de `test/main-source-rule-525dadc9` para `main` | **Merge bloqueado**. O check `Verify PR is from develop` falhou e a API do GitHub rejeitou a tentativa de merge com **HTTP 405**. [PR de teste #3](https://github.com/silviobrigida/salesforce/pull/3) · [Execução do check](https://github.com/silviobrigida/salesforce/actions/runs/48611227646/job/149383813256) |

O PR de teste foi fechado sem merge e a respetiva branch remota foi apagada. Após os dois testes, `main` continuava no commit `49a7d6c9e7ba2b2647022a0e1bf9c10b86231871`.

## Resultados na Salesforce

| Operação | Resultado |
|---|---|
| Validação sem gravação | Succeeded · `0Afak00000wHEMvCAO` · 19 testes aprovados |
| Validação sem gravação do commit `f1d4d104d716aac4fb67f1c8a9e69c768f48b72f` | Succeeded · `0Afak00000wHgPdCAK` · 19 de 19 testes aprovados · 95,86% de cobertura Apex |
| Validação sem gravação do commit `8a2dc5e5335f03017e121bbace5c41c4e4be4e23` | Succeeded · `0Afak00000wJvFlCAK` · 19 de 19 testes aprovados · 95,86% de cobertura Apex |
| Deployment | Succeeded · `0Afak00000wGTsgCAG` · 74 componentes, 0 erros de componentes e 0 erros de testes |
| Execução Apex após deployment | 19 de 19 métodos de teste aprovados · `707ak00002IuKzq` |
| Cobertura dos componentes do projeto no deployment | **95,86%** · 255 de 266 linhas executáveis |
| Execução Apex no terminal integrado do VS Code | Passed · `707ak00002Isxf2AAB` · **19 de 19 métodos aprovados**, 0 falhas |
| Cobertura da execução no terminal integrado | **95,86%** · 255 de 266 linhas executáveis · arredondada para 96% pela CLI |
| Cobertura global da org reportada pela CLI | **95%** |
| Flows com versão ativa | 2 de 2 |
| Ensaio com dois pedidos em paralelo na Developer Edition | 1 sucesso, 1 conflito de datas, 1 vínculo gravado |
| Dados de demonstração | 5 Cases CRM DEMO e 1 Opportunity associada, confirmados por SOQL |
| Acesso à demonstração | CRM Sales e CRM Service atribuídos ao utilizador administrador autenticado |

A execução do terminal integrado iniciou às 13:24 em 10 de dezembro de 2026 e durou 16,449 segundos de tempo de teste reportado pela CLI. O detalhe Salesforce confirma 10 métodos aprovados em `CRMCaseManagementTest` e 9 em `CRMFleetManagementTest`. O ensaio de concorrência confirma a unicidade do resultado em duas transações distintas despachadas em paralelo.

## Implementação entregue

- Projeto DX e Git local com metadados para Account, Contact, Case, Contract, Opportunity e os três objetos de frota. Os cinco triggers delegam a lógica em serviços Apex. O sistema usa Validation Rules, dois Flows de Case, três filas de routing, três Permission Sets e a app Lightning **Customer Requests**.
- Datas inclusivas revalidadas em novas associações e em edições de Contract. O bloqueio por veículo antecede a leitura de conflitos. O histórico é preservado quando o contrato termina ou é cancelado. Contact representa o condutor.
- O handoff liga Case, Account, Contact e Opportunity numa transação. Chaves únicas na base de dados protegem o pedido de integração, a Opportunity do Case e as associações de frota.
- O repositório inclui `README.md`, `docs/ERD.md`, `docs/arquitetura.md` e scripts para a carga fictícia e para a prova de concorrência. A configuração de membros nas filas, perfis operacionais e partilha da integração depende dos utilizadores efetivos. A configuração de layouts do projeto inclui o administrador default para a demonstração.

## Cenários obrigatórios

| Nº | Cenário | Teste Apex executado |
|---:|---|---|
| 1 | Contract Change sem contrato | `contractChangeRequiresContract` |
| 2 | Routing de Documentation Copy | `documentsRouteToDocumentDivisionAndRerouteOnTypeChange` |
| 3 | Cotação e repetição do handoff | `acceptingProspectCreatesCustomerAndOneOpportunityOnRetry` |
| 4 | Repetição do pedido externo | `thirdPartyRetryIsRejectedByUniqueKeyAndRetainsIdentity` |
| 5 | Data de progresso e alteração técnica | `onlyBusinessProgressChangesStamp` |
| 6 | Contratos consecutivos | `allowsAdjacentContractsAndPreservesHistoricalAssignments` |
| 7 | Interseção com limite inclusivo | `rejectsPersistedConflictIncludingSameCalendarDay` |
| 8 | Interseção no mesmo lote | `rejectsOverlappingLinksInSamePartialTransaction` |
| 9 | Condutor sem o vínculo exigido | `requiresMatchingContractVehicleForDriver` |
| 10 | Processamento de 200 registos | `bulkAcceptsTwoHundredAndMatchesExistingContact` / `bulkProcessesTwoHundredLinksDriversAndContractDateChanges` |

Também passaram os testes de alteração coordenada de períodos, cancelamento e histórico, relações muitos-para-muitos dos condutores, rollback do handoff e restantes regras de intake.

## Cobertura por componente

Os valores abaixo foram confirmados na execução do terminal integrado `707ak00002Isxf2AAB`.

| Componente | Executadas | Total | Cobertura |
|---|---:|---:|---:|
| `CRMCaseIntake` | 44 | 45 | 97,78% |
| `CRMCaseTrigger` | 5 | 5 | 100,00% |
| `CRMContractOverlap` | 60 | 62 | 96,77% |
| `CRMContractTrigger` | 1 | 1 | 100,00% |
| `CRMContractVehicleTrigger` | 7 | 7 | 100,00% |
| `CRMDriverAssignmentTrigger` | 5 | 5 | 100,00% |
| `CRMFleetAssignments` | 36 | 36 | 100,00% |
| `CRMOpportunityTrigger` | 5 | 5 | 100,00% |
| `CRMQuoteIdentity` | 19 | 20 | 95,00% |
| `CRMSalesHandoff` | 73 | 80 | 91,25% |

## Erros identificados e corrigidos

| Evidência | Correção |
|---|---|
| Validações iniciais rejeitaram campos standard em falta nos layouts | Incluídos os campos obrigatórios de Case, Contract e Opportunity. |
| Uma coluna do related list de Opportunity foi rejeitada pelo Metadata API | Alterados os identificadores das colunas para os nomes de layout de Opportunity. |
| O compilador Apex confundiu variáveis locais e constantes de teste com a mesma grafia | Alterados os nomes das constantes para evitar a colisão case-insensitive. |
| 18/19 testes na primeira execução completa. O teste de fecho expôs o valor derivado de `Case.IsClosed` antes da persistência | A validação consulta os estados fechados da configuração Salesforce e verifica `Status`. |
| A CLI estava ausente do PATH e a rede do sandbox não alcançava o npm | Instalada a CLI oficial no diretório de trabalho temporário e usada a execução autorizada para o OAuth e deployment. |
| A confirmação dos Flows e a preparação do ensaio exigiram ajustes aos comandos locais | Usados `--use-tooling-api` e um ficheiro Apex temporário com extensão `.apex`. A verificação dos Flows e o ensaio passaram. |
| O PowerShell do terminal integrado bloqueou `sf.ps1` | A execução integrada usou `sf.cmd` com a política de execução existente. |
| A pasta do projeto abriu em Restricted Mode e a extensão Apex ficou por ativar | Depois de o utilizador confiar em `C:\Silvio\VWFS\Salesforce` em Workspace Trust, o VS Code ativou a extensão e iniciou o servidor. |

## Ferramentas verificadas

| Ferramenta | Resultado |
|---|---|
| Java e javac | Eclipse Temurin JDK 21.0.13.1 LTS instalado e configurado para o projeto. |
| Visual Studio Code | 1.148.0 x64 |
| Salesforce Extension Pack | 68.18.1 instalado e extensão Apex ativada. |
| Salesforce CLI | 2.161.16 no PATH do utilizador. `sf.cmd` validado no terminal integrado com o alias `CRM-DEV`. |
| Git | 2.47.0.windows.2, repositório inicializado na branch `main`. |

Em 10 de dezembro de 2026 às **13:30:30**, o log do VS Code registou `Apex Language Server initialized`. O processo associado, PID `16092`, executava `apex-jorje-lsp.jar` através de `C:\Users\dfern\AppData\Local\Programs\Eclipse Adoptium\jdk-21.0.13.1+2\bin\java.exe`. A consulta da versão a esse executável confirmou **OpenJDK 21.0.13.1 LTS**.

## Executar a demonstração

1. Abra `CRM-DEV` com `sf.cmd org open --target-org CRM-DEV` e selecione **Customer Requests** no App Launcher. Os dados já estão carregados.
2. Em **Cases**, procure `CRM DEMO` e verifique **Documentation copy** na fila da Document Division. Em **Quote to accept**, marque **Sales Accepted**, grave e confirme a Opportunity em **Related**.
3. Use o VIN `CRMFLEETDEMA00001` para rever janeiro e fevereiro. Tente adicionar o mesmo veículo ao contrato **CRM DEMO - boundary conflict** para demonstrar a colisão no dia 31 de janeiro.
4. No terminal integrado, execute os testes Apex.

   ```powershell
   sf.cmd apex run test --target-org CRM-DEV --tests CRMCaseManagementTest --tests CRMFleetManagementTest --code-coverage --result-format human --wait 10
   ```

5. Para o ensaio de concorrência, confirme que o terminal encontra o PowerShell 7 e a Salesforce CLI com `Get-Command pwsh.exe,sf.cmd`. Se `pwsh.exe` estiver instalado fora do PATH, use o caminho completo para o executável. Se precisar de instalar o PowerShell 7 no Windows, use `winget install --id Microsoft.PowerShell --exact --source winget`, reabra o VS Code e confirme a versão com `pwsh.exe --version`. [Instalação do PowerShell 7](https://learn.microsoft.com/en-us/powershell/scripting/install/installing-powershell-on-windows#install-powershell-using-winget)

   A partir da pasta do projeto, execute o script numa sessão própria de PowerShell 7. A opção `-ExecutionPolicy Bypass` aplica-se a essa sessão. Se uma política de grupo bloquear a execução, verifique `Get-ExecutionPolicy -List`. [Políticas de execução do PowerShell](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_execution_policies#execution-policy-scope-and-precedence)

   ```powershell
   pwsh.exe -NoProfile -ExecutionPolicy Bypass -File ".\scripts\verify-concurrency.ps1" -TargetOrg CRM-DEV -SalesforceCli sf.cmd
   ```

   Mostre o VIN da execução e os valores `Requests: 2`, `Succeeded: 1`, `Rejected: 1` e `Persisted: 1`. O script cria dados fictícios que permanecem na CRM-DEV.

## Revalidação dos comandos na CRM-DEV em 12 de dezembro de 2026

| Verificação | Resultado |
|---|---|
| Ferramentas e ligação | PowerShell 7.6.9 disponível no ambiente do Codex, `sf.cmd` resolvido e consulta à CRM-DEV executada. No terminal integrado, o erro `CommandNotFoundException` indicou que `pwsh.exe` não era encontrado pelo nome. |
| Testes Apex | **Passed**, execução `707ak00002JbR7N`. Os 19 métodos de teste passaram. O resumo JSON da CLI apresentou 21 entradas aprovadas, incluindo os dois métodos de preparação, e 0 falhas. |
| Cobertura Apex | **96%** na execução e **95%** de cobertura global da org, conforme o resumo JSON da CLI. |
| Concorrência | **Aprovado**, VIN `CRMRACEC762F0F97C`. Dois pedidos em paralelo, um aceite, um rejeitado por sobreposição e exatamente um vínculo confirmado por SOQL. |

Na primeira repetição do ensaio, a Salesforce devolveu `System.QueryException: Record Currently Unavailable` durante o bloqueio do veículo. O script passou a reconhecer essa resposta como bloqueio transitório, além de `UNABLE_TO_LOCK_ROW`, e a repetir uma vez o pedido bloqueado para confirmar a rejeição por sobreposição. A execução seguinte passou. O ajuste foi feito no script de demonstração e o ensaio não exigiu deployment de metadados.
