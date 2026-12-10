# Arquitetura técnica

```mermaid
flowchart TD
    Intake["Lightning ou Salesforce REST API"] --> Case["Case"]
    Case --> Progress["Flow before-save: progresso"]
    Progress --> Route["Apex before-save: fila e chave externa"]
    Route --> Rules["Validation Rules, resolução no fecho e índice único"]
    Rules --> Ownership["Contract Division, Document Division ou Sales Team"]
    Rules --> Handoff["Flow after-save: aceitação de cotação"]
    Handoff --> Sales["Apex: Account, Contact e Opportunity"]
    Sales --> Unique["Índice único por Case"]
    Edit["Novo vínculo ou alteração de datas"] --> VehicleLock["Bloqueio dos Vehicles afetados"]
    VehicleLock --> Scan["Leitura dos vínculos e comparação inclusiva"]
    Scan --> Commit["Commit ou erro no registo em conflito"]
    Driver["Nova atribuição de condutor"] --> ContractLock["Bloqueio do Contract"]
    ContractLock --> Membership["Cancelamento, adesão e índice único"]
```

## Decisões de implementação

- **Case**. Os três tipos encaminham para as filas do enunciado. Uma alteração de tipo reavalia o destino. A edição técnica preserva a atribuição manual do agente. Apex consulta a configuração de `CaseStatus` para exigir resolução em qualquer estado de fecho. O Flow atualiza o progresso quando nasce um pedido tipificado ou muda o tipo, estado, resolução, ação do cliente, aceitação de Sales, contrato ou veículo relacionado. O campo é DateTime e fica de leitura para os utilizadores.
- **Handoff**. Sales aceita a cotação no Case. Se existe Contact, é usado o respetivo Account. Num Account selecionado, procura-se o Contact por email normalizado e pede-se seleção explícita se existirem múltiplos resultados. Sem Account, os dados do prospeto criam uma conta. A associação, a alteração do Case e a Opportunity integram a mesma transação. As criações de Account e Contact e a edição de Case usam modo de utilizador. A criação de Opportunity verifica as permissões para os campos comerciais e atribui os campos técnicos protegidos em Apex. A data de fecho inicial é de 30 dias e o estágio é o primeiro estágio aberto ativo por ordem de configuração.
- **Idempotência**. Um índice único, sensível a maiúsculas, protege a chave `third-party:<External Request ID>`. Apex remove espaços nas extremidades, preserva a grafia e impede a eliminação do Case de integração. Para repetir um POST que devolveu `DUPLICATE_VALUE`, a integração consulta o Case pela chave, sob a sua partilha, e usa o número do pedido existente. Um Case bloqueado durante o handoff e um índice único por Case protegem a Opportunity mesmo perante pedidos concorrentes. Possíveis duplicados entre canais devem ser sinalizados para triagem por cliente/contacto, tipo, contrato/veículo, assunto normalizado e janela temporal. O agente decide se liga os Cases.
- **Períodos contratuais**. As datas de Contract definem a vigência para todos os veículos ligados. A data explícita `CRM_End_Date__c` suporta precisão ao dia independentemente da configuração de cálculo de `EndDate`. Sem essa data, o motor usa `EndDate` standard. Com data final indeterminada, o fim é aberto. O cancelamento usa `CRM_Cancelled__c` e impede novas associações. Os períodos históricos continuam a contar para sobreposição. Para terminar o uso de um veículo após cancelamento, ajuste a data final ao último dia real de vigência.
- **Bloqueios**. A criação de um vínculo bloqueia o Contract para impedir disputas com cancelamento ou alterações de datas. Os dois caminhos de validação de períodos bloqueiam os Vehicles afetados com `FOR UPDATE`, depois consultam os vínculos e datas efetivas. A consulta inclui as alterações ainda por confirmar da própria transação. Para cada veículo, os intervalos ordenam pelo início, e cada um é comparado com o maior fim anterior e com o próximo início. O empate de datas é sobreposição. Em DML parcial, Salesforce pode reexecutar os registos restantes após remover os rejeitados. O serviço lê o estado novamente sem cache transacional. Um `UNABLE_TO_LOCK_ROW` deve ser tratado com repetição limitada e atraso variável. [Apex Locking Statements](https://developer.salesforce.com/docs/platform/apex-dev/references/apex-dev/langcon-apex-locking-statements.html)
- **Escala e histórico**. A validação consulta as associações históricas dos veículos afetados e falha a transação quando um limite Salesforce é atingido. Se os volumes por veículo crescerem, use um modelo indexado de períodos e uma carga de teste representativa. A identidade dos vínculos é imutável. As regras admitem acrescentar novos vínculos para períodos distintos e bloqueiam a eliminação dos vínculos existentes. Datas corrigidas alteram o período atual do contrato e os seus vínculos. Para produzir uma linha temporal de cada revisão em produção, acrescente auditoria de campo ou um registo de versões contratuais aprovado pelo negócio.

## Acesso e configuração do ambiente

| Persona | Permission Set | Acesso a registos |
|---|---|---|
| Service | `CRM_Service` | Membros das filas Service. Acesso aos Accounts e Contacts dos clientes e aos contratos e registos de frota do seu âmbito. |
| Sales | `CRM_Sales` | Membros da fila Sales Team e acesso às contas e contactos em que trabalham. Podem mudar Sales Accepted e trabalhar Opportunities. |
| Integração | `CRM_Integration` | Utilizador técnico com API e licença compatível. Partilha de leitura dos Cases Third Party após o routing e acesso de leitura somente às referências necessárias. |

Use perfis base com acesso mínimo, atribua Permission Sets e adicione participantes nominais às filas. Os Permission Sets são aditivos. Confirme FLS dos campos standard usados pelo processo e configure partilha com grupos, equipas ou critérios conforme as divisões existentes. Numa Developer Edition dedicada, reveja os defaults de partilha de Case, Account, Contact, Contract e Opportunity, porque os metadados do projeto preservam a configuração da org. Os três objetos customizados são privados. Em produção, configure partilha seletiva de frota entre Sales e Service, através de grupos públicos ou partilha programática se a segmentação depender de contratos. Para integração, uma regra de partilha de Case por Source System com grupo técnico dedicado evita dar acesso a todos os Cases das três filas. Valide o acesso efetivo usando três utilizadores com os perfis finais.

O pacote atribui os três layouts CRM ao System Administrator para os registos sem record type. Estenda a atribuição aos perfis e record types usados na operação. Pode ativar a app por utilizador com os Permission Sets ou com o perfil do administrador responsável pela demonstração. Se a org tiver Case Assignment Rules externas ao projeto, configure o cliente de integração para não os aplicar a estes pedidos e verifique a precedência antes de usar um canal existente.
