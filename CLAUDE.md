# CLAUDE.md — Workspace Totem

## Regras deste workspace (prioridade máxima)
O totem é crítico: se ele parar, o atendimento do hospital para. Por isso:

1. **Certeza de 100% em toda afirmação.** Só afirme o que foi comprovado (código lido, query
   executada, teste rodado, resposta do usuário/responsável). Sempre diga a fonte.
2. **Na dúvida, pergunte antes de explicar ou agir.** Peça informação, acesso, query para o
   usuário rodar ou confirmação com o responsável. Nunca preencha lacuna com suposição.
3. **Separe fato de hipótese.** O que não foi confirmado fica marcado como
   "não confirmado" e vai para `docs/PENDENCIAS.md` (ou o arquivo de dúvidas do workspace).
4. **NUNCA mexer em produção** — nem leitura. Testes (app, painel, Postman) só em **dev** com a
   base `dbprojeto1`. Environment de produção não existe neste workspace.
5. **Banco:** não tenho acesso direto. Escrevo os SELECTs (dicionário de dados, código dos
   packages) e o usuário roda e devolve o resultado.
6. **Mudança em código do totem** segue a Regra nº 1 global com rigor dobrado: mapear impacto
   em todos os repos desta pasta e no `oracle_sql` antes de propor.

## Propósito do workspace
Estudo, desenvolvimento de features e **sala de crise** do Totem.

Mapa completo em `README.md`. A pasta é um repo git local só de documentação; cada subpasta de projeto é link
simbólico para um repositório (`~/github-projects/totem/*` e `~/infra-ops/oracle_sql`).

## Organização da documentação
- `docs/regras-de-negocio/NN-<fluxo>.md` — regras com fonte e marca ✅ Código / ⚠️ A confirmar;
  topo registra branch+commit lidos.
- `docs/fluxos/` — Mermaid. `docs/PENDENCIAS.md` — toda dúvida vai para cá.
- `docs/consultas-banco/` — só SELECT, cabeçalho "SOMENTE dbprojeto1".
- `postman/` (só environment dev), `docs/testes/`, `runbook/`.

## Projetos (resumo)
- **api_totem** — NestJS + TypeORM (Oracle, usuário `app_checkin_online`). Backend do totem
  ambulatorial. Check-in = cadeia de handlers em `src/patient/handlers/open-attendance`
  (fluxo → autorização TASY → elegibilidade Beecare → atendimento → documentos → pulseira).
  Procedures em `src/**/procedures/*.ts` (package `tasy.api_jornada_totem`). Módulo `debug`
  só com `APP_ENV=debug`.
- **api_totem-management** — Laravel 10. Config. de totens/filas/telas no **MongoDB**; logs
  e leituras TASY no **Oracle**; login Azure AD (`auth:azure` + permissões por scope).
- **app_totem** — Vue 3 + Electron. Totem físico **e** painel admin. Auto-update via GitHub
  Releases. Consome api_totem (`VITE_API_BASE_URL`) e management (`VITE_API_MANAGEMENT_URL`).
- **api_totem-pa** — Express + oracledb (porta 3017 fixa). Backend do totem do PA: login do
  totem por JSON de usuários → JWT; paciente/atendimento via `API_JORNADA_TOTEM_PA`.
  Deploy manual por docker compose (pipeline só Snyk/Sonar).
- **app_totem-pa** — Vue 2 + Electron, totem do PA. Consome api_totem-pa, ms_queue-generate
  (senha direto, `/queue-pa-raw`) e **ms-indicacao** (fora desta pasta).
- **ms_queue-generate** — Express + oracledb. Gera senha de fila (`API_JORNADA_TOTEM_PCK_NEW`,
  `API_JORNADA_TOTEM_PA`). IDs de fila por unidade fixos em `src/data/servicesType.js`.
- **oracle_sql** — repo corporativo de PL/SQL. Totem em `AUTOATENDIMENTO/`. Seguir o README
  dele (packages obrigatórios, nomenclatura, `HAOC_PCK_LOG_ERRO`).

## Dependências críticas
- Tabelas de log (`logs`, `group_logs`, `log_types`, `log_details`, `schedule_logs`,
  `patient_arrivals`) são criadas pelas migrations do management e usadas também pela
  api_totem: mudança de estrutura afeta as duas.
- A fila do totem é decidida por SQL guardado no Mongo (`query_search_queue`), executado pelo
  management (`tasy/fila/execute-query`).
- `API_JORNADA_TOTEM_PA` é usado por api_totem, api_totem-pa e ms_queue-generate.
- Base de dev/teste: `dbprojeto1`.

## Atenção
- Segredos versionados (token GitHub em `electron-builder.json` dos dois apps, JWT em
  `app_totem-pa/.env.example`) — não replicar; tratar como pendência de rotação.
- `ms_queue-generate` tem SQL concatenado (`displayQueue`) — não seguir esse padrão.
- api_totem-pa: senhas em texto puro em `src/data/autorizedUsers.json`, rotas de paciente sem
  JWT aplicado, `console.log` de dados de paciente (LGPD).
- Testes quase inexistentes em todos os projetos.
