# Workspace Totem — mapa dos projetos

Pasta de trabalho (repositório git local, só de documentação) que reúne, via links simbólicos, os repositórios do
**Totem de autoatendimento** do Hospital Alemão Oswaldo Cruz (HAOC). Serve de índice para
entender quem faz o quê e como as peças conversam.

> Levantamento feito por leitura de código em 2026-12-21. Nada foi validado no banco.

## Documentação do workspace

| Onde | O que tem |
|---|---|
| [docs/regras-de-negocio/](docs/regras-de-negocio/) | Regras por fluxo, com a fonte de cada uma (✅ comprovado no código / ⚠️ a confirmar) |
| [docs/fluxos/](docs/fluxos/) | Diagramas Mermaid dos fluxos |
| [docs/PENDENCIAS.md](docs/PENDENCIAS.md) | Dúvidas abertas: perguntas ao responsável, queries, testes, riscos |
| [docs/consultas-banco/](docs/consultas-banco/) | SELECTs de verificação para rodar **só na dbprojeto1** |
| docs/testes/ | Roteiros e resultados de teste em dev (a criar) |
| postman/ | Collection e environment de **dev** (a criar) |
| runbook/ | Sala de crise: sintoma → onde olhar → como resolver (a criar) |
| [scripts/criar-links.sh](scripts/criar-links.sh) | Recria os links simbólicos dos projetos (não versionados): `scripts/criar-links.sh [pasta_repos_totem] [pasta_oracle_sql]`. Padrões: `~/github-projects/totem` e `~/infra-ops/oracle_sql`. Nunca sobrescreve nada |
| [scripts/inspecionar-instalador.mjs](scripts/inspecionar-instalador.mjs) | Mostra versão, ambiente e URLs de um instalador do totem: `node scripts/inspecionar-instalador.mjs "<arquivo.exe>"` |

Andamento: ✅ fluxo ambulatorial (regras + diagramas) · ⏳ PA · ⏳ painel administrativo ·
⏳ Postman · ⏳ testes · ⏳ runbook.

## Sumário

- [Documentação do workspace](#documentação-do-workspace)
- [Visão geral da arquitetura](#visão-geral-da-arquitetura)
- [Projetos](#projetos)
  - [api_totem](#api_totem)
  - [api_totem-management](#api_totem-management)
  - [api_totem-pa](#api_totem-pa)
  - [app_totem](#app_totem)
  - [app_totem-pa](#app_totem-pa)
  - [ms_queue-generate](#ms_queue-generate)
  - [oracle_sql](#oracle_sql)
- [Objetos Oracle usados pelo Totem](#objetos-oracle-usados-pelo-totem)
- [Deploy e ambientes](#deploy-e-ambientes)
- [Pontos de atenção encontrados](#pontos-de-atenção-encontrados)

## Visão geral da arquitetura

![alt text](image.png)

Fluxo do paciente no totem ambulatorial (resumo):

1. O `app_totem` (Electron no totem físico) carrega a configuração do totem (telas, filas,
   fluxo) do `api_totem-management`.
2. O paciente se identifica (CPF/data de nascimento) → `api_totem` busca dados e agendamentos
   do dia no TASY.
3. Atualiza dados pessoais/contato/carteirinha → procedures do `API_JORNADA_TOTEM`.
4. Check-in (`POST /paciente/:cd/atendimento`) dispara a cadeia de handlers na `api_totem`:
   **fluxo → autorização TASY → elegibilidade (Beecare) → abertura do atendimento →
   documentos/relatórios → pulseira**. Cada passo grava log (`schedule_logs`, `log_details`).
5. A fila é decidida por uma **query SQL configurada por fila do totem** (guardada no Mongo e
   executada pelo management), e a senha é gerada no TASY (`FILA_ESPERA_SENHA` /
   `PACIENTE_SENHA_FILA`) e impressa.

Fluxo do paciente no totem do PA (resumo):

1. O `app_totem-pa` autentica o totem em `POST /api/auth` da `api_totem-pa` (usuário do
   totem/unidade → JWT).
2. O paciente informa o CPF → `GET /api/patient` (`API_JORNADA_TOTEM_PA.haoc_lista_paciente`).
3. Se não existe, cadastra (`POST /api/patient` → `haoc_vida_pessoa`); se existe, atualiza
   (`PUT /api/patient` → `haoc_atualiza_paciente`).
4. Abre o atendimento de PA (`POST /api/attendance` → `HAOC_API_GERAR_ATEND`).
5. Gera a senha direto no `ms_queue-generate` (`/queue-pa-raw` → `HAOC_GERAR_SENHA_PAC`) e
   imprime.

## Projetos

### api_totem

Backend principal do totem ambulatorial. Link: `~/github-projects/totem/api_totem`.

| Item | Detalhe |
|---|---|
| Stack | NestJS 9, TypeScript, TypeORM (Oracle, thick mode), lib `oracle-procedure`, `@haocruz/opentelemetry` |
| Porta | 3000 no container (`APP_PORT` no host, ex.: 3002) |
| Banco | Oracle TASY, usuário `app_checkin_online` (env `DB_*`) |
| Integrações | API REST do TASY (`TASY_URL`, login/refresh OAuth, PDFs de relatório), Beecare autorização/elegibilidade, ViaCEP, Overmind (`http://overmind.ai`, fixo no código), compartilhamento GED via CIFS (`NETWORK_GED_PATH`) |
| Testes | Jest (`npm test`, `npm run test:e2e`) — praticamente só o esqueleto + `warehouse.service.spec.ts` |
| Deploy | Azure Pipelines (`dev`/`stage`/`master`), imagem imutável com rollback, `.env` via Variable Group. Há um workflow GitHub antigo (branch `v2`) aparentemente obsoleto |

Módulos e rotas:

| Módulo | Rotas | O que faz |
|---|---|---|
| `patient` | `POST /paciente`, `GET /paciente/:cpf`, `PUT /paciente/:cd_pessoa_fisica`, `POST .../atendimento`, `POST .../log-assinatura`, `PUT .../carteirinha`, `POST /paciente/:id/atendimento/finalizar` | Cadastro/consulta do paciente, check-in e abertura de atendimento (cadeia de handlers em `src/patient/handlers/open-attendance`) |
| `tasy` | `/tasy/relatorio`, `nacionalidade`, `status-civil`, `religiao`, `genero`, `uf`, `cep/:cep`, `fila`, `arquivo/:name`, `feriado/now`, `raca-cor`; `/log/type` | Domínios do TASY, CEP, geração de senha de fila, PDFs |
| `visitor` | `GET /visitante/:nrSeqControle` | Consulta de visita (`atendimento_visita`) |
| `invoice` | `GET /nota-fiscal` | Consulta de nota fiscal |
| `shared` | `GET /pessoa-juridica/:cnpj` | Consulta de PJ |
| `warehouse` | `POST /warehouse/ticket`, `GET /warehouse/ticket/:id`, `GET /warehouse/tickets` | Senhas de fila de fornecedores (almoxarifado) — tabela `supplier_queue_tickets` |
| `debug` | `/debug/check`, `/debug/schedule/today`, `POST /debug/schedule/:id/reset` | **Só carrega com `APP_ENV=debug`**; reseta agendamento (`tasy.reset_schedule`) para testes |

### api_totem-management

Backend de **administração** do totem (configura totens, filas, telas e mostra indicadores).
Link: `~/github-projects/totem/api_totem-management`.

| Item | Detalhe |
|---|---|
| Stack | PHP 8 / Laravel 10, `yajra/laravel-oci8` (Oracle), `mongodb/laravel-mongodb`, Socialite (Azure AD) |
| Bancos | **MongoDB** (`totens`, `queues`, `screens`, `settings`, `template_settings`, `features`, `traits`) e **Oracle** (logs do totem: `logs`, `group_logs`, `log_types`, `log_details`, `schedule_logs`, `patient_arrivals`; leitura de tabelas TASY) |
| Autenticação | Rotas administrativas com `auth:azure` + permissões (`totem.*`, `queue.*`, `log.view`) via roles/scopes; rotas lidas pelo totem usam o middleware `application` |
| Deploy | Azure Pipelines (template `backend/laravel.yml`), `/docker/apps/totem/management`; URLs `api-totem-management[dev|-stage].haoc.net` |
| Testes | Só os exemplos padrão do Laravel |

Rotas principais (`routes/api.php`): `token`/`refresh`/`me`/`logout`; `totem` (CRUD, filas do
totem, telas, settings, `flow`); `queue` (CRUD); `tasy/*` (estabelecimento, setor, agenda,
convênio, tipo de agenda, filas, `fila/test-query`, `fila/execute-query`, `search-queue`);
`log/*` (indicadores: pacientes, atendimentos por totem, sucesso x erro, tempo de jornada,
chegadas); `file`; `feature`; `screen`.

Observação: as migrations (`database/migrations`) criam as tabelas de log no Oracle que a
`api_totem` também usa — **as duas APIs compartilham essas tabelas**.

### api_totem-pa

Backend do **totem do Pronto Atendimento**, consumido pelo `app_totem-pa`.
Link: `~/github-projects/totem/api_totem-pa`. Branch `main`.

| Item | Detalhe |
|---|---|
| Stack | Node.js (CommonJS) + Express, `oracledb` 5, PM2 (`ecosystem.config.js`), OpenTelemetry (`tracing.js`) + New Relic, Swagger em `/doc` |
| Porta | 3017 fixa no código (`index.js`); `APP_PORT` só mapeia no host |
| Banco | Oracle TASY (env `DB_*`); só chama procedures do package `API_JORNADA_TOTEM_PA` |
| Integrações | `API_QUEUE_GENERATE` → ms_queue-generate (`/api/queue-pa`) |
| Autenticação | `POST /api/auth` valida usuário/senha contra `src/data/autorizedUsers.json` (caminho em `PATH_AUTORIZEDUSERS`) e devolve JWT assinado com `JWT_SECRET`, com unidade e setor do totem |
| Testes | Não há |
| Deploy | `docker-compose-prod.yml` na rede `docker_prod`. O `azure-pipelines.yml` só roda Snyk + SonarQube na branch `dev` (o build/deploy está comentado). URL dev: `api-totem-padev.haoc.net` |

Rotas:

| Método e rota | Procedure / destino | O que faz |
|---|---|---|
| `POST /api/auth` | `autorizedUsers.json` | Login do totem → JWT |
| `GET /api/patient` | `API_JORNADA_TOTEM_PA.haoc_lista_paciente` | Busca paciente por CPF |
| `POST /api/patient` | `API_JORNADA_TOTEM_PA.haoc_vida_pessoa` | Cadastra paciente |
| `PUT /api/patient` | `API_JORNADA_TOTEM_PA.haoc_atualiza_paciente` | Atualiza paciente |
| `POST /api/attendance` | `API_JORNADA_TOTEM_PA.HAOC_API_GERAR_ATEND` | Abre atendimento de PA |
| `POST /api/queue` | ms_queue-generate `/api/queue-pa` | Gera senha (o `app_totem-pa` atual não usa esta rota: chama o ms_queue-generate direto) |
| `GET /` | — | Health check |

### app_totem

Front-end do totem ambulatorial **e** do painel de administração, empacotado como app
Electron para Windows. Link: `~/github-projects/totem/app_totem`. Versão `2.6.1`.

| Item | Detalhe |
|---|---|
| Stack | Vue 3 + Vite + Vuetify 3 + Pinia, Electron 24, `electron-updater` (atualização automática via GitHub Releases) |
| Consome | `VITE_API_BASE_URL` → api_totem; `VITE_API_MANAGEMENT_URL` → api_totem-management; Microsoft Graph (foto/perfil do usuário Azure); `VITE_API_SIGNATURE` (serviço local de captura de assinatura, `localhost:5000`); `VITE_API_TERMS_URL` (ms-termouso); `VITE_API_AGENT_URL` (agente local de impressão de etiquetas) |
| Telas do paciente | `src/views/totem/*`: Init, Identifier, Birth, PersonalData, ContactData, Schedule, GuideSignature, ServiceMenu, QueueSelection, QueueMessage, SendToDepartment; impressão em `src/views/print/*` |
| Telas admin | Login (Azure), Totem (lista/edição), Flow, Queue, Screen, Log |
| Build | `npm run build-dev` / `build-prod` / `deploy` (gera instalador NSIS e publica no GitHub). O front web também sobe via Azure Pipelines (`totemdev.haoc.net`) |
| Testes | Não há |

### app_totem-pa

Totem do **Pronto Atendimento** (PA). Projeto mais antigo, separado do app_totem.
Link: `~/github-projects/totem/app_totem-pa`.
Versão em **produção: `1.16.0`** (informado pelo usuário em 2026-12-24), gerada da branch
`feat/aviso-mascara-pele-respiratorio` (commit `cc96f32`, PR aberto). A `main` local está na `1.15.2`
(`f326269`); o merge do PR não foi conferido no remoto.

| Item | Detalhe |
|---|---|
| Stack | Vue 2 + Vue CLI + Vuetify 2 + Vuex, Electron 13, vee-validate |
| Consome | `VUE_APP_BACKEND_URL` → [api_totem-pa](#api_totem-pa) (`/auth`, `/patient`, `/attendance`; o front também tem chamadas para `/tasy/*`, `/user`, `/cor-pele` e `/genero`, que **não existem** na api_totem-pa — ver pontos de atenção); `VUE_APP_QUEUE_BACKEND_URL` → ms_queue-generate (`/queue-pa-raw`, `/generate-password`); `VUE_APP_INDICACAO_URL` → ms-indicacao |
| Telas | Home, Cpf, PersonalData, CreatePatient, Password, Credentials, QueueNumber, QueuePriority |
| Testes | Mocha (`npm run test:unit`) — só exemplos |
| Deploy | Sem pipeline no repositório; instalador via `electron:build` |

Comprovado no código (2026-12-22):

- O auto-update (`electron-updater`) só roda no modo dev (`background.ts`, ramo
  `WEBPACK_DEV_SERVER_URL`); no app instalado a atualização é manual.
- As URLs e o token (`VUE_APP_*`) ficam fixos no build: trocar de ambiente exige gerar outro instalador.
- Gerar o build Windows no WSL (`electron:build:wsl-to-windows`) troca o `keytar.node` do
  `node_modules` pela versão Windows; depois, restaurar com `npx electron-builder install-app-deps`.
- `Queues.vue` tem `<style>` sem `scoped`: as classes dele valem para o app inteiro.
- O timer de 7 s da tela da senha (`Password.vue`) não é cancelado ao sair da tela.

### ms_queue-generate

Microsserviço de **geração de senha de fila** no TASY. Link:
`~/github-projects/totem/ms_queue-generate`.

| Item | Detalhe |
|---|---|
| Stack | Node.js (CommonJS) + Express, `oracledb` 5, New Relic, Swagger (`/api-doc`) |
| Porta | `APP_PORT` (ex.: 3017) |
| Banco | Oracle TASY, usuário `app_checkin_online` |
| Rotas | `POST /api/queue` (senha ambulatorial, fila decidida por unidade/bloco/serviço em `src/data/servicesType.js`), `POST /api/queue-pa`, `POST /api/queue-pa-raw`, `POST /api/generate-password` |
| Procedures | `API_JORNADA_TOTEM_PCK_NEW.GERAR_SENHA_PACIENTE`, `API_JORNADA_TOTEM_PCK_NEW.HAOC_VINC_SENHA_ATEND`, `API_JORNADA_TOTEM_PA.HAOC_GERAR_SENHA_PAC`; leitura de `FILA_ESPERA_SENHA` + `PACIENTE_SENHA_FILA` |
| Testes / Deploy | Não há testes; Dockerfile (Node 16 + Instant Client), sem pipeline no repositório. URL dev: `ms-queue-generatordev.haoc.net` |

Os IDs de fila por unidade (1A, 1B, 17A, 17B, 1D, Onco…) estão **fixos no código**
(`src/data/servicesType.js`).

### oracle_sql

Repositório **corporativo** de SQL/PL-SQL do HAOC (todas as áreas, não só o totem).
Link: `~/infra-ops/oracle_sql`. Tem README próprio com padrões de nomenclatura, uso de
packages, transações e log (`HAOC_PCK_LOG_ERRO`), e `CONTRIBUTING.md`.

Para o totem, o que importa está em `AUTOATENDIMENTO/`:

| Arquivo | Objeto |
|---|---|
| `API_JORNADA_TOTEM_SPEC/BODY.sql` | Package `API_JORNADA_TOTEM` — o usado pela `api_totem` |
| `API_JORNADA_TOTEM_PCK_NEW_SPEC/BODY.sql` | Package `API_JORNADA_TOTEM_PCK_NEW` — usado pelo `ms_queue-generate` |
| `API_JORNADA_TOTEM_PCK_SPEC/BODY.sql` | Package `API_JORNADA_TOTEM_PCK` — versão antiga (uso não identificado nesta pasta) |
| `API_JORNADA_TOTEM_PA_SPEC/BODY.sql` | Package `API_JORNADA_TOTEM_PA` — fluxo do PA (paciente, atendimento, senha, tempo de fila, painel); usado por api_totem-pa, ms_queue-generate e api_totem |
| `HAOC_ATEND_CONSULTAS_TOTEM.sql` | View de consultas/atendimentos do totem |
| `HAOC_AUTOATEND_CONSULTAS.sql` | Procedure de relatório de autoatendimento |

Relacionados em outras pastas: `FATURAMENTO/Autorizações/HAOC_DADOS_AUTORIZACAO.sql`,
`API_JORNADA_BEEECARE_BODY.sql`; `AGENDAS/Consulta de Agendamentos/HAOC_AGENDAMENTOS.sql`;
`MEU OSWALDO/Agendamento realizado/API_AGENDAMENTOS_REALIZ_PKG_BODY.sql`.

## Objetos Oracle usados pelo Totem

**Procedures chamadas pela `api_totem`** (`src/**/procedures/*.ts`):

- `tasy.api_jornada_totem`: `haoc_dados_paciente`, `haoc_obter_dados_pc`, `haoc_obter_dados_auto`,
  `haoc_atual_dados_ps`, `buscar_fluxo_atendimento`, `gerar_atendimento`, `gerar_autorizacao`,
  `atualizar_carteirinha`, `gerar_senha_paciente`, `haoc_vinc_senha_atend`, `GerarAtendTotem`
- `tasy.api_jornada_totem_pa.haoc_vida_pessoa`
- `tasy.reset_schedule` (só módulo debug)

**Procedures chamadas pela `api_totem-pa`** (`src/repositories/*.js`):
`tasy.API_JORNADA_TOTEM_PA`: `haoc_lista_paciente`, `haoc_vida_pessoa`,
`haoc_atualiza_paciente`, `HAOC_API_GERAR_ATEND`.

**Procedures chamadas pelo `ms_queue-generate`:** `API_JORNADA_TOTEM_PCK_NEW.GERAR_SENHA_PACIENTE`,
`API_JORNADA_TOTEM_PCK_NEW.HAOC_VINC_SENHA_ATEND`, `API_JORNADA_TOTEM_PA.HAOC_GERAR_SENHA_PAC`.

> `API_JORNADA_TOTEM_PA` é compartilhado por três projetos (`api_totem`, `api_totem-pa`,
> `ms_queue-generate`): alterar assinatura afeta todos.

**Tabelas/views TASY lidas** (entities TypeORM / models Laravel): `pessoa_fisica`,
`pessoa_juridica`, `agenda`, `agenda_consulta`, `agenda_paciente`, `autorizacao_convenio`,
`convenio`, `estabelecimento`, `setor_atendimento`, `procedimento_paciente`,
`fila_espera_senha`, `paciente_senha_fila`, `agendas_lib_fila_senha`, `valor_dominio`,
`cor_pele`, `genero`, `cep_compl_pf_v`, `feriado`, `nota_fiscal`, `atendimento_visita`,
`conversao_meio_externo`, `usuario`, `api_agendamentos_realizados`, `haoc_agendamentos`,
`haoc_checkin_realizado`, `haoc_dados_autorizacao`, `tb_haoc_autorizacao_antecipada`,
`debug_agendamentos`.

**Tabelas próprias do totem** (schema do usuário da aplicação, criadas pelas migrations do
management): `logs`, `group_logs`, `log_types`, `log_details`, `schedule_logs`,
`patient_arrivals`, `supplier_queue_tickets`.

## Deploy e ambientes

| Projeto | Como sobe | Dev | Prod |
|---|---|---|---|
| api_totem | Azure Pipelines + azure-templates (imagem Docker, rollback) | branch `dev` | branch `master` (com approval) |
| api_totem-management | Azure Pipelines (`backend/laravel.yml`) | `api-totem-managementdev.haoc.net` | `api-totem-management.haoc.net` |
| app_totem (web) | Azure Pipelines (`front/index.yml`) | `totemdev.haoc.net` | `totem.haoc.com.br` |
| app_totem (Electron) | `npm run deploy` → GitHub Releases + auto-update nos totens | `build-dev` | `build-prod` |
| api_totem-pa | Docker Compose manual (`docker-compose-prod.yml`, rede `docker_prod`); pipeline só faz Snyk/Sonar | `api-totem-padev.haoc.net` | não identificado |
| app_totem-pa | Build Electron manual | — | — |
| ms_queue-generate | Docker, sem pipeline no repo | `ms-queue-generatordev.haoc.net` | não identificado |

Base de desenvolvimento/testes: `dbprojeto1` (`scan-dbprojeto1.oswaldocruz.intranet`).
