# Relatório de implementação

**Salesforce Customer Request Management** · 10 de dezembro de 2026

Projeto em `C:\Silvio\VWFS\Salesforce` · Developer Edition `CRM-DEV`

## Resultados na Salesforce

| Operação | Resultado |
|---|---|
| Validação sem gravação | Succeeded · `0Afak00000wHEMvCAO` · 19 testes aprovados |
| Deployment | Succeeded · `0Afak00000wGTsgCAG` · 74 componentes, 0 erros de componentes e 0 erros de testes |
| Execução Apex após deployment | 19 de 19 métodos de teste aprovados · `707ak00002IuKzq` |
| Cobertura dos componentes do projeto no deployment | **95,86%** · 255 de 266 linhas executáveis |
| Cobertura da org reportada pela CLI | 95% |
| Flows com versão ativa | 2 de 2 |
| Ensaio com dois pedidos em paralelo na Developer Edition | 1 sucesso, 1 conflito de datas, 1 vínculo gravado |
| Dados de demonstração | 5 Cases CRM DEMO e 1 Opportunity associada, confirmados por SOQL |
| Acesso à demonstração | CRM Sales e CRM Service atribuídos ao utilizador administrador autenticado |

O resumo da CLI indicou 21 aprovações, enquanto a lista detalhada contém 19 métodos de teste nomeados, todos aprovados. O ensaio confirma a unicidade do resultado em duas transações distintas despachadas em paralelo. A duração da espera de bloqueio não foi medida.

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

## Ferramentas verificadas

| Ferramenta | Resultado |
|---|---|
| Java e javac | JDK 23.0.1 ativo. JDK 17.0.12 também presente. JDK 21 não encontrado. |
| Visual Studio Code | 1.148.0 x64 |
| Salesforce Extension Pack | Não listado pelo VS Code. |
| Salesforce CLI | 2.161.16 validada e usada com uma instalação isolada. |
| Git | 2.47.0.windows.2, repositório inicializado na branch `main`. |

## Executar a demonstração

1. Abra `CRM-DEV` com `sf org open --target-org CRM-DEV` e selecione **Customer Requests** no App Launcher. Os dados já estão carregados.
2. Em **Cases**, procure `CRM DEMO` e verifique **Documentation copy** na fila da Document Division. Em **Quote to accept**, marque **Sales Accepted**, grave e confirme a Opportunity em **Related**.
3. Use o VIN `CRMFLEETDEMA00001` para rever janeiro e fevereiro. Tente adicionar o mesmo veículo ao contrato **CRM DEMO - boundary conflict** para demonstrar a colisão no dia 31 de janeiro.
4. No terminal do projeto, execute `sf apex run test --target-org CRM-DEV --tests CRMCaseManagementTest,CRMFleetManagementTest --code-coverage --result-format human --wait 30` para repetir os testes e `./scripts/verify-concurrency.ps1 -TargetOrg CRM-DEV` para repetir a prova de concorrência em PowerShell 7.
