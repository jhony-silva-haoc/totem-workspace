# Fluxo ambulatorial do Totem — regras de negócio

Totem ambulatorial: `app_totem` (front Electron), `api_totem` (backend), `api_totem-management`
(configuração) e Oracle TASY.

## Como ler este documento

| Marca | Significado |
|---|---|
| ✅ **Código** | Comprovado pela leitura do código na versão indicada abaixo. Não garante que produção roda essa versão. |
| ⚠️ **A confirmar** | Depende de banco, configuração, ambiente ou teste. Está em [PENDENCIAS.md](../PENDENCIAS.md). |

**Versão lida (2026-12-22):**

| Repo | Branch | Commit |
|---|---|---|
| app_totem | master | `be9641a` (2026-11-03) |
| api_totem | master | `97dc8a0` (2026-11-03) |
| api_totem-management | master | `2b3b228` (2025-09-30) |
| oracle_sql | main | `ba18847` (2026-12-17) |

> ⚠️ **Não se sabe qual commit/branch está em produção** (há linhas `*-v2` paralelas no app_totem
> e no management). PL/SQL lido é o **versionado** em `oracle_sql`, que pode diferir do banco.
> Diagramas: [fluxos/fluxo-ambulatorial.md](../fluxos/fluxo-ambulatorial.md).

---

## 1. A sequência de telas é configuração, não código

- ✅ **Código** — O `app_totem` não tem fluxo fixo. A rota `/totem/:id/fluxo` (`src/views/Flow.vue`)
  busca o totem no management (`GET /totem/:id`) e renderiza `totem.screens` **na ordem
  configurada**. Cada item aponta para um componente de `src/views/totem/*.vue`.
- ✅ **Código** — Telas disponíveis: `Init`, `Identifier`, `Birth`, `PersonalData`, `ContactData`,
  `Schedule`, `GuideSignature`, `ServiceMenu`, `ServiceMenuPAVariant`, `QueueSelection`,
  `QueueMessage`, `SendToDepartment`.
- ✅ **Código** — Navegação: `next` avança um índice; `to('<Tela>')` pula para a tela com esse
  componente; `start` volta ao índice 0. Passar do último índice volta ao início.
- ✅ **Código** — Se o totem não tiver telas **ou** não tiver filas, aparece "Totem não
  configurado … ramal 0055".
- ✅ **Código** — Cada tela tem *traits* (features) configuráveis; o app lê com
  `hasFeature(slug)`. Slugs usados no fluxo: `check-schedule`, `scheduling_time`,
  `print-bracelet`.
- ⚠️ **A confirmar** — A ordem real das telas de cada totem (só existe no Mongo do management).

## 2. Regras gerais da sessão do paciente

- ✅ **Código** — **Inatividade:** depois de 80 s sem clique ou tecla, fora da tela inicial e sem
  requisição em andamento, aparece o alerta de inatividade (`Flow.vue`, `idleScreenTimeoutSeconds`).
- ✅ **Código** — **Voltar ao início** (cancelar, timeout, fim do fluxo): se havia paciente, o app
  chama `POST /paciente/:cd/atendimento/finalizar`, que fecha a "chegada" do paciente nos logs.
  Não mexe em atendimento do TASY.
- ✅ **Código** — "Voltar" fica bloqueado nas telas `QueueMessage` e `ServiceMenu`.
- ✅ **Código** — Erros de carga do totem e de impressão são enviados ao **Teams** por webhook.
  A URL fica no `settings.json` local de cada totem (`electron/Channel.ts`, chave `webhookURL`).
- ✅ **Código** — Feriado: a cada volta ao início o app consulta `GET /tasy/feriado/now`
  (tabela `tasy.FERIADO`).

## 3. Identificação (tela `Identifier`)

- ✅ **Código** — O paciente digita o CPF; o app remove `.`/`-` e chama
  `GET /paciente/:cpf?totem_id=…` na api_totem.
- ✅ **Código** — A busca usa a procedure `tasy.api_jornada_totem.haoc_obter_dados_pc`. No PL/SQL
  versionado, o valor é procurado **nesta ordem**: CPF → RNE (`nr_reg_geral_estrang`) →
  passaporte → `cd_pessoa_fisica`.
- ✅ **Código** — Paciente não encontrado → HTTP 404, alerta "Cadastro não encontrado" → vai para
  `ServiceMenu` (ou para `Init` se for erro de rede).
- ✅ **Código** — Cada busca cria uma **chegada** (`patient_arrivals`), mesmo quando o paciente não
  é encontrado (nesse caso guarda o CPF em `external_id`), e um log `find-patient`.
- ✅ **Código** — Com CEP cadastrado, a API sobrescreve o endereço da resposta com os dados do
  ViaCEP (só na resposta; não grava no TASY nesse momento).
- ✅ **Código** — Depois de achar o paciente, o app consulta termos pendentes (`VITE_API_TERMS_URL`,
  `/api/capturarTermosPendentes`). Sucesso = tem termo pendente.
- ✅ **Código** — Atalhos: filas com `show_in_identifier_screen = true` aparecem como botões na tela
  de identificação e levam direto à `QueueSelection`.

### 3.1 Agendamentos de hoje

- ✅ **Código** — `patient.agendamentos` vem da view `tasy.haoc_agendamentos`, com filtro
  `cd_pessoa_fisica` e **data de hoje** (`TO_CHAR(agendado_para) = TO_CHAR(CURRENT_DATE)`),
  ordenado pelo horário.
- ✅ **Código** (view versionada) — A view só traz agendamentos **sem atendimento**
  (`nr_atendimento is null`) e com status diferente de `L`, `B`, `C`. Tipos: `2` (exame,
  `agenda_paciente`) e `3` (consulta, `agenda_consulta`).
- ✅ **Código** (view versionada) — O setor do agendamento (`cd_setor_agenda`) vem de
  `tasy.conversao_meio_externo` com **regra 39** (agenda → setor).
- ✅ **Banco dbprojeto1** (Q1, 2026-12-23) — A view `TASY.HAOC_AGENDAMENTOS` existe e está `VALID`
  (criada em 06/08/24, último DDL em 19/11/26).
- ✅ **Banco dbprojeto1** (Q1b, 2026-12-23) — O texto da view no banco é **idêntico** ao versionado
  (comparação token a token, ignorando espaços, comentários e maiúsculas: 1975 tokens, 0 diferenças).
- ✅ **Banco dbprojeto1** (Q4b, 2026-12-23) — Pelo domínio **83** (`AGENDA_CONSULTA.IE_STATUS_AGENDA`):
  `L` = **Livre**, `B` = **Bloqueada**, `C` = **Cancelada**. Ou seja, a view ignora horário vago,
  bloqueado e cancelado.
- ⚠️ **A confirmar** — Em `AGENDA_PACIENTE` (exames) o atributo não tem domínio cadastrado no
  dicionário. Os mesmos significados são prováveis, mas não comprovados.

### 3.2 Classificação dos agendamentos (só com a trait `check-schedule`)

Sem a trait `check-schedule`, o app segue para a próxima tela sem classificar.

- ✅ **Código** — **wrong** (outro setor): o setor do agendamento não está em `totem.departments`.
- ✅ **Código** — **right** (deste setor e já pode fazer check-in): o setor está no totem **e**
  (não há trait `scheduling_time` **ou** é exame `cd_tipo_agenda = 2` **ou** faltam no máximo
  `scheduling_time` minutos para o horário).
- ✅ **Código** — **reminder** (deste setor, mas cedo demais): é consulta e faltam mais que
  `scheduling_time` minutos.
- ✅ **Código** — Ou seja: a antecedência mínima vale **só para consultas**. Exame do setor sempre
  entra como `right`.

### 3.3 Alertas da identificação

O app mostra o **primeiro** caso verdadeiro, na ordem abaixo. Se nenhum se aplica, segue para a
próxima tela. *"Só fila de serviço"* = o totem tem alguma fila **sem** `departments`
(`justScheduleQueue` no código).

| # | Quando | Mensagem | Ação |
|---|---|---|---|
| 1 | Sem agendamento hoje **e** há fila de serviço | "Você não possui agendamentos para hoje." + "Deseja realizar outro serviço?" | Sim → `ServiceMenu`; Não → início |
| 2 | Sem agendamento hoje **e** nenhum `reminder` | "Você não possui agendamentos para hoje." | Ok → `ServiceMenu` se há fila de serviço, senão início |
| 3 | Nenhum `reminder` nem `right`, há `wrong`, **sem** fila de serviço | "No momento, você não possui agendamentos neste setor" + lista | Ok → início |
| 4 | Igual ao 3, mas **com** fila de serviço | Igual + "Deseja realizar outro serviço?" | Sim → `ServiceMenu`; Não → início |
| 5 | Há `right` e `wrong`, e o 1º `right` é **depois** do último `wrong` | "Agendamento Pendente!" em outro setor | Sim → segue; Não → início |
| 6 | Há `reminder` e `wrong`, e o 1º `reminder` é depois do último `wrong` | "Agendamento Pendente!" + horário para voltar | Ok → início |
| 7 | Há `reminder`, nenhum `right`, **sem** fila de serviço | "Sua consulta está agendada para as HH:MM" + voltar a partir de HH:MM | Ok → início |
| 8 | Igual ao 7, mas **com** fila de serviço | Igual + "Deseja realizar outro serviço?" | Sim → `ServiceMenu`; Não → início |

- ✅ **Código** — Horário de retorno (casos 6 a 8) = agora + (minutos até o agendamento −
  `scheduling_time`).

## 4. Data de nascimento (tela `Birth`)

- ✅ **Código** — Compara a data digitada com `dt_nascimento` do cadastro.
- ✅ **Código** — Na **4ª tentativa errada**, vai para `ServiceMenu` (sem check-in).
- ✅ **Código** — Com termo pendente, abre o site de termos num frame
  (`VITE_APP_TERMS_URL/termos?cdPessoaFisica=…&origem=3`) e segue quando recebe qualquer
  `postMessage`.

## 5. Dados pessoais e de contato (telas `PersonalData` e `ContactData`)

- ✅ **Código** — Os campos visíveis vêm da configuração da tela (`screen.setting` ou
  `screen.template_setting`).
- ✅ **Código** — Listas: gênero, estado civil, nacionalidade, religião, raça/cor e UF, todas de
  `GET /tasy/*` na api_totem.
- ✅ **Código** — Ao confirmar o contato, o app chama `PUT /paciente/:cd_pessoa_fisica`, que executa
  `tasy.api_jornada_totem.haoc_atual_dados_ps`. Se o retorno não for `codigo = 1`, a API devolve
  HTTP 400.
- ✅ **Código** — **O app segue para a próxima tela mesmo se a atualização falhar** (o erro só vai
  para o console).
- ✅ **Código** — Se a atualização der certo e ainda não houver check-in hoje, a API grava em
  `tasy.haoc_checkin_realizado` com `origem = 'TOTEM'`.
- ✅ **Código** (PL/SQL versionado) — `checkin_realizar = 'N'` quando já existe registro em
  `haoc_checkin_realizado` com `origem = 'TOTEM'` **hoje**. Nesse caso:
  - `PersonalData` mostra "check-in já realizado antecipadamente nas plataformas digitais" e segue;
  - `ContactData` é pulada.
- ✅ **Banco dbprojeto1** (Q2, 2026-12-23) — No banco, o package `API_JORNADA_TOTEM` também só conta
  `origem = 'TOTEM'` com `trunc(dt_checkin) = trunc(sysdate)` (linhas 3218–3225 do body, as mesmas
  do arquivo versionado). Ou seja, a procedure não é diferente: **a mensagem "plataformas digitais"
  não condiz com a condição**.
- ⚠️ **A confirmar** — Se a intenção era considerar check-in de outras origens (pergunta ao responsável).

## 6. Agendamentos e check-in (tela `Schedule`)

- ✅ **Código** — Mostra só os agendamentos `right`. Se não houver nenhum, pula a tela.
- ✅ **Código** — Mostra a carteirinha por convênio (um por convênio, **exceto o convênio 267**).
  Carteirinha editada → `PUT /paciente/:cd/carteirinha`
  (`tasy.api_jornada_totem.atualizar_carteirinha`) antes de abrir o atendimento.
- ✅ **Código** — Abre o atendimento com `POST /paciente/:cd/atendimento`
  `{ schedules: [nr_sequencia…], totem_id }`.
- ✅ **Código** — A API só considera agendamentos do paciente com
  `agendado_para + SCHEDULE_TOLERANCE_IN_MINUTES (padrão 30) >= sysdate`, ou seja, **até 30 min de
  atraso**. Nenhum válido → HTTP 400 "Agendamento não foi encontrado para o dia de hoje".
- ✅ **Código** — Erro HTTP na abertura → app vai para `ServiceMenu`. Sucesso → guarda o retorno em
  `schedules.processed` e, com a trait `print-bracelet`, imprime a pulseira.
- ✅ **Banco dbprojeto1** (Q6, 2026-12-23) — O convênio **267** é **Particular**
  (`tasy.convenio.ds_convenio`). Por isso ele é exceção em vários pontos: sem carteirinha, sem
  autorização, sem elegibilidade e sem guia.

## 7. Abertura do atendimento — cadeia de passos (api_totem)

`src/patient/services/attendance.service.ts`. Para **cada** agendamento, em paralelo, a API cria um
`schedule_log` e executa os passos **na ordem**:

| # | Passo (handler) | O que faz | Pula quando | Para a cadeia quando |
|---|---|---|---|---|
| 1 | `FlowHandler` | `api_jornada_totem.buscar_fluxo_atendimento` → JSON com `autorizacao`, `elegibilidade`, `gerarpdf`, `tipoguia`, `relatorio` | — | `autorizacao` e `elegibilidade` falsos **e** convênio ≠ 267 (erro "regra 116 / Totem - Habilitar integração com a Beecare") |
| 2 | `TasyAuthorizationHandler` | `api_jornada_totem.gerar_autorizacao` (com `elegivel='false'`, `sucesso_verificacao='false'`) | convênio 267 | procedure retorna vazio ou dá erro |
| 3 | `RPAHandler` (elegibilidade/autorização) | Se `fluxo.elegibilidade` → elegibilidade; senão → autorização. Driver: **Overmind** quando `conversao_meio_externo` (regra **100** p/ elegibilidade, **104** p/ autorização) tem `ds_conv_longa = 'A'` para o convênio; senão **Beecare** | convênio 267 | erro na chamada **ou** resposta sem `elegivel` verdadeiro |
| 4 | `AttendanceHandler` | `api_jornada_totem.gerar_atendimento` → `nr_atendimento`, `nr_prescricao` | — | **`cd_tipo_agenda ≠ 3`** (não é consulta) ou procedure sem `nr_atendimento` |
| 5 | `ProviderDocumentHandler` | Gera a guia: `obter_dados_guia` + relatório na API REST do TASY | convênio 267 ou `fluxo.gerarpdf` falso | erro |
| 6 | `GenerateBraceletHandler` | Gera a pulseira: relatório `CATE3265` na API REST do TASY | — | erro |

**Conferido no banco dbprojeto1 (2026-12-23, Q3/Q5):**

- ✅ Todas as procedures chamadas pela cadeia existem em `TASY.API_JORNADA_TOTEM`. A assinatura de
  `gerar_atendimento` no banco tem 10 parâmetros e o Node passa 7: os 3 últimos
  (`cd_estabelecimento_p`, `opcaosetor`, `abriratend`) têm default no banco (`DEFAULTED = Y`, Q3b),
  então a chamada é válida.
- ✅ O package `API_JORNADA_TOTEM` no banco corresponde ao versionado atual (Q2b): body com 8368
  linhas (arquivo: 8367, sem quebra de linha no fim), spec com 398 (arquivo: 397), e as marcas das
  mudanças de 11/11 e 16/11 (GMUD 1352, `nr_seq_cor_pele` e `haoc_tipo_guia`) estão nas **mesmas
  linhas** do arquivo. O `LAST_DDL_TIME` do body (03/11/26) é anterior a esses commits, então os
  commits foram feitos depois da aplicação no banco. Não é uma comparação byte a byte.
- ✅ `GerarAtendTotem` **não existe** no package do banco. Na api_totem ele só é usado em
  `ScheduleRepository.openAttendance()`, que ninguém chama (o controller chama
  `AttendanceService.openAttendance()`, que não passa por ele). É código morto, sem impacto.
- ✅ Regra **100** (Overmind para elegibilidade): 35 convênios cadastrados, mas só **619 (Omint)** e
  **1969 (OMINT – KIPP Saúde)** têm `ds_conv_longa = 'A'`, então só eles usam Overmind. Os demais
  usam Beecare.
- ✅ Regra **104** (Overmind para autorização): **nenhuma linha**. Nenhum convênio usa Overmind para
  autorização; todos usam Beecare.
- ✅ Regra **116** (habilita elegibilidade/autorização/guia por convênio e tipo de agenda): 26
  linhas. Ex.: `ELEGIBILIDADE`/`AUTORIZACAO` = `true` para todos os convênios (`T`) no tipo 3 e
  `false` para convênios específicos. A leitura detalhada da regra (`buscar_fluxo_atendimento`) fica
  para o roteiro de teste.
- ⚠️ **A confirmar** — Essas tabelas de configuração foram lidas na **dbprojeto1**. Não se sabe se
  estão iguais às de produção.

**O que `buscar_fluxo_atendimento` devolve (PL/SQL versionado, igual ao banco de dev; lido em 2026-12-23):**

- ✅ **Código** — Lê o agendamento de **hoje** na view. Os valores de `elegibilidade` e `autorizacao`
  saem da regra **116**: vale a linha específica do convênio para o tipo de agenda (`false` tem
  prioridade sobre `true`); se não houver, vale a linha `T` (todos os convênios).
- ✅ **Código** — **Consulta (tipo 3)**: também depende da regra de cobertura do plano do paciente
  (`api_jornada_cobertura_pck.func_consiste_plano_convenio`, código `ie_regra`):
  - `ie_regra` 0, 6 ou 4 (ou convênio 1825): usa os valores da regra 116;
  - `ie_regra` 1, 2, 5, 8, 9 ou nulo: devolve tudo `false`;
  - convênio 267: devolve `false`/`false` (e o `FlowHandler` deixa seguir, por ser particular).
- ✅ **Código** — **Exame (tipo 2)**: `autorizacao` é sempre `false`; `elegibilidade` vem da regra 116.
- ✅ **Código** — Qualquer erro na procedure devolve tudo `false` (o `FlowHandler` então para a cadeia,
  exceto para o 267).
- ✅ **Banco dbprojeto1** (Q5) — Com a configuração atual da regra 116:
  - consulta: `true`/`true` por padrão; `false`/`false` para os convênios **52, 325, 618, 619, 1708,
    1820, 1956 e 1969**; só elegibilidade `false` para **340, 739 e 1847**;
  - exame: `false`/`false` para **todos** os convênios.
  - Consequência: na dbprojeto1, **exame de convênio para no passo 1** e **a Overmind nunca é
    chamada** (619/1969 estão `false`/`false` em consulta, exame é sempre `false`, e a regra 104 está
    vazia).
- ⚠️ **A confirmar** — As linhas `PROCEDIMENTO` da regra 116 (`nm_atributo = 211461`) **nunca se
  aplicam**: a consulta exige que o mesmo `nm_atributo` seja igual ao tipo de agenda **e** ao
  procedimento ao mesmo tempo, e isso só acontece com `T`. Pode ser erro na regra ou no cadastro
  (pergunta ao responsável).

Regras derivadas, todas ✅ **Código**:

- **O totem só abre atendimento de consulta (`cd_tipo_agenda = 3`).** Para exame (tipo 2), a cadeia
  termina no passo 4, sem atendimento.
- **Paciente não elegível** (passo 3) → sem atendimento.
- **Qualquer erro num passo interrompe a cadeia daquele agendamento** (`logService.handler` grava o
  log e relança o erro), mas **a API responde 200** com a lista de agendamentos: os erros por
  agendamento são engolidos (`.catch(_ => {})`). O front descobre o que falhou pelos campos que
  vieram vazios (`atendimento`, `guia`, `pulseira`).
- Todo passo grava log (`log_details`) com slug: `flow`, `tasy-authorization`, `elegibility` /
  `authorization`, `attendance`, `create-document`, `create-bracelet`.
- A API REST do TASY é acessada com usuário de serviço (`TASY_USERNAME`). O token fica em memória e
  também em `storage/logs/token.json`.

⚠️ **Risco de concorrência — comprovado no código, ocorrência em produção não confirmada:**
as classes de procedure são instâncias únicas (escopo padrão do NestJS) e recebem os parâmetros
via `Object.assign(this, …)`. A lib `oracle-procedure@0.3.2` faz `await queryRunner.connect()`
**antes** de ler os parâmetros (`dist/src/Procedure.js`). Com vários agendamentos em paralelo, ou
vários totens ao mesmo tempo, uma chamada pode executar com os parâmetros de outra. Ver
[PENDENCIAS.md](../PENDENCIAS.md).

## 8. Assinatura da guia (tela `GuideSignature`)

- ✅ **Código** — Só aparece se algum agendamento processado tem `guia`; senão pula.
- ✅ **Código** — Exibe o PDF via `GET /tasy/arquivo/:pdfFileName` (api_totem). Esse endpoint baixa
  o PDF da API do TASY, salva em `storage/app`, **descriptografa com `qpdf` e copia para o
  compartilhamento do GED** (`/mnt/rep-ged`, CIFS `NETWORK_GED_PATH`).
- ✅ **Código** — Assinatura: `POST` no serviço local `VITE_API_SIGNATURE`
  (`localhost:5000/api/CaptureSignature`), com `Modelo` + `Atendimento` de cada guia.
- ✅ **Código** — O resultado é gravado com `POST /paciente/:cd/log-assinatura` (log `signature`).
- ✅ **Código** — Falha na assinatura, ou algum agendamento sem atendimento/guia → `ServiceMenu`.
  Sucesso → pulseira (se trait `print-bracelet`) e segue.

## 9. Escolha da fila (telas `ServiceMenu` e `QueueSelection`)

### 9.1 `ServiceMenu`, com agendamento `right`

A fila é escolhida **automaticamente**, nesta ordem:

1. ✅ **Código** — Algum agendamento ganhou `nr_atendimento` **e** o totem tem
   `flow.attendance.nr_seq_fila_comum` → usa a fila de `flow.attendance`.
2. ✅ **Código** — **Todos** os `right` são exame (tipo 2) **e** há `flow.exam.nr_seq_fila_comum` →
   pergunta "Você possui exames laboratoriais para realizar hoje?". Sim → fila de `flow.exam`.
   Não → regra 3.
3. ✅ **Código** — Filas do totem cujo `departments` contém o setor do **1º** agendamento `right`.
   Se houver várias: a que tem em `schedules` a agenda (`cd_agenda`) de algum `right`; senão a
   primeira **sem** `schedules`; senão a primeira da lista. Nenhuma fila → fica na tela.

### 9.2 `ServiceMenu`, sem agendamento `right`

- ✅ **Código** — Lista as filas do totem para o paciente escolher. Sem fila de serviço → início.
- ✅ **Código** — Ao escolher, valida:
  - **feriado** + `except_holiday` → mensagem "Horário de atendimento no feriado";
  - **janela de atendimento** (`day_of_week_start..end`, `start_time..end_time`), quando os
    4 campos estão preenchidos; fora da janela → mensagem com o horário e `queue.message`.
- ✅ **Código** — A janela compara o índice do dia (Domingo = 0 … Sábado = 6) com `>=` / `<=`.
  Faixa que "vira" a semana (ex.: Sábado a Segunda) **nunca** é válida.
- ✅ **Código** — Essas validações só acontecem na **escolha manual**. A escolha automática (9.1)
  não verifica feriado nem horário.

### 9.3 `QueueSelection` — qual senha é gerada

Campos da fila: `nr_seq_fila_comum` (obrigatório), `nr_seq_fila_preferencial`,
`nr_seq_fila_preferencial_80`, `nr_seq_fila_atrasado`, `query_search_queue`, entre outros.

1. ✅ **Código** — Com agendamento `right` e `query_search_queue` configurada → o app chama
   `POST /tasy/fila/execute-query` no management. A query vira o `WHERE` de
   `SELECT nr_sequencia FROM fila_espera_senha`, com `:totem_id` e `:nr_seq_agendamento`
   substituídos por texto. Achou → senha comum nessa fila.
2. ✅ **Código** — Algum `right` com horário **já passado** **e** fila com `nr_seq_fila_atrasado`
   → senha comum na fila de atrasados.
3. ✅ **Código** — Fila com `nr_seq_fila_preferencial_80` **e** paciente com 80+ → senha
   preferencial nessa fila. A idade é **ano atual − ano de nascimento** (ignora mês e dia).
4. ✅ **Código** — Fila com `nr_seq_fila_preferencial` → mostra os botões para o paciente escolher
   (comum, preferencial e, quando configuradas, preferencial 80+ e insulino).
5. ✅ **Código** — Senão → senha comum em `nr_seq_fila_comum`.

- ⚠️ **A confirmar (testar em dev)** — Com `query_search_queue`, a chamada da regra 1 não é
  aguardada e as regras 2 a 5 continuam rodando na sequência. Como o componente de loading só
  executa **um** callback por abertura, o resultado pode ser: só a senha da query, só a senha de
  outra regra, ou duas senhas. Comportamento real ainda não testado.

### 9.4 Geração da senha (api_totem)

- ✅ **Código** — `POST /tasy/fila` → `tasy.api_jornada_totem.gerar_senha_paciente`
  (`nm_usuario = 'CHECKIN_API'`, `ie_senha_prioritaria` = `regular` | `priority` | `late`).
- ✅ **Código** — Senha exibida = `fila_espera_senha.ds_letra_verificacao` +
  `paciente_senha_fila.cd_senha_gerada`.
- ✅ **Código** — Com paciente identificado, a API também chama
  `api_jornada_totem.haoc_vinc_senha_atend` **sem aguardar** (erro nessa etapa não aparece).
- ✅ **Código** — **Falha ao gerar a senha não para o fluxo no front.** O erro só vai para o console
  e o app segue para `QueueMessage` com a senha vazia.

## 10. Impressão (telas `QueueMessage` e `SendToDepartment`)

- ✅ **Código** — A impressão é feita pelo Electron (`window.api.print`), que renderiza as rotas
  `/senha`, `/lembrete` e `/department`.
- ✅ **Código** — `QueueMessage`: se há agendamentos `wrong` ou `reminder`, imprime primeiro o
  **lembrete** com os outros agendamentos do dia e depois a **senha**. Depois de 15 s volta ao
  início.
- ✅ **Código** — Erro ao imprimir a senha → alerta "Falha ao imprimir a senha. Por favor anote a sua
  senha…" + aviso no Teams.
- ✅ **Código** — Na impressão do **lembrete**, o `try/catch` não aguarda a promessa: falha nessa
  impressão **não** mostra alerta, **não** imprime a senha e não inicia o timer. O totem só sai da
  tela pelo alerta de inatividade.
- ✅ **Código** — `SendToDepartment`: só imprime se **todos** os agendamentos processados têm
  atendimento **e** guia. Imprime local, nº do atendimento, nome do paciente e médico. Tem o mesmo
  problema de `try/catch` sem `await`.
- ✅ **Código** — A pulseira vai para um agente local de etiquetas (`https://localhost:4566/labels/...`,
  `electron/Channel.ts`).
- ⚠️ **A confirmar** — Qual impressora e qual agente de impressão cada totem usa
  (`defaultPrinter`, `defaultBraceletPrinter` no `settings.json` local).
