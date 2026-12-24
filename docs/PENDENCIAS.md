# Pendências

O que falta verificar, decidir ou perguntar. Ao resolver, registrar a resposta no documento de regras
correspondente e remover a linha daqui.

**Com quem:** *Responsável* = quem hoje cuida do totem (sai de férias por volta de 2027-01-22,
então priorize essas perguntas) · *Você (banco)* = query em
[consultas-banco](consultas-banco/) para rodar na `dbprojeto1` · *Teste dev* = executar o fluxo em
dev.

## Urgentes (dependem do responsável)

| Pendência | Com quem | Desde |
|---|---|---|
| Qual branch/commit de cada repo está em **produção** hoje? As linhas `master-v2`/`dev-v2` (app_totem e management) estão em uso? Substituem a `master`? | Responsável | 2026-12-22 |
| Como é feito o deploy do **app_totem Electron** nos totens (quem roda `npm run deploy`, como o auto-update é controlado)? | Responsável | 2026-12-22 |
| O totem deveria abrir atendimento para **exame** (`cd_tipo_agenda = 2`)? Hoje só abre para consulta (tipo 3). É regra ou limitação? | Responsável | 2026-12-22 |
| Já houve caso de paciente com **atendimento, guia ou senha de outro paciente**? (risco de concorrência nas procedures, ver regras §7) | Responsável | 2026-12-22 |
| Quem mais chama `GET /tasy/arquivo/:name`, além da tela de assinatura? | Responsável | 2026-12-22 |
| Onde fica o código do serviço de assinatura (`localhost:5000/api/CaptureSignature`) e do agente de etiquetas (`localhost:4566`) instalados nos totens? | Responsável | 2026-12-22 |
| Mensagem "check-in já realizado nas plataformas digitais": a regra deveria considerar check-in de outras origens (app/site) e não só `TOTEM`? | Responsável | 2026-12-22 |
| Quais são os principais incidentes já vividos com o totem e como foram resolvidos? (base do runbook) | Responsável | 2026-12-22 |
| app_totem-pa: como o build oficial é gerado (Node ≥ 17 exigido pelo script, WSL com Wine ou Windows, origem do `.env` de prod) e como o instalador chega aos totens | Responsável | 2026-12-22 |
| app_totem-pa: o Windows Defender bloqueia o instalador? (o instalador de prod copiado para Downloads sumiu logo após a cópia; causa não confirmada) | Você + responsável | 2026-12-22 |
| app_totem-pa consome o ms-indicacao? Não há URL dele em `src/` | Responsável | 2026-12-22 |
| app_totem-pa: `Home.vue` tem recarga por horário só para `PA-1`/`PA-2` (05:50–22:00) e `showBtnExams` não é usado; o botão Exames real usa 05:50–21:00 em `Queues.vue`. Código morto? | Responsável | 2026-12-22 |
| Regra 116: as linhas `PROCEDIMENTO` (`nm_atributo = 211461`) nunca se aplicam pela forma como `buscar_fluxo_atendimento` filtra. É intencional? Em produção a Overmind é chamada? (na dbprojeto1 nunca é) | Responsável | 2026-12-23 |

## Banco (queries para rodar na dbprojeto1)

| Pendência | Com quem | Desde |
|---|---|---|
| As regras 100/104/116 da `conversao_meio_externo` em produção são iguais às da dbprojeto1? | Responsável | 2026-12-23 |

## Testes em dev

| Pendência | Com quem | Desde |
|---|---|---|
| Fila com `query_search_queue`: gera uma ou duas senhas? Qual delas? | Teste dev | 2026-12-22 |
| Falha ao gerar senha: o app imprime senha vazia? | Teste dev | 2026-12-22 |
| Falha na impressão do lembrete: o totem fica parado até o alerta de inatividade? | Teste dev | 2026-12-22 |
| Ordem real das telas e das traits de cada totem de dev (`GET /totem/:id` no management) | Teste dev — CT01 | 2026-12-22 |

## Riscos encontrados (decidir tratamento)

| Pendência | Com quem | Desde |
|---|---|---|
| Concorrência: procedures singleton com parâmetros compartilhados na api_totem (`oracle-procedure` faz `await connect()` antes de ler os binds) | Responsável + você | 2026-12-22 |
| `GET /tasy/arquivo/:name` monta comando de shell (`qpdf`) com o nome vindo da URL | Responsável + você | 2026-12-22 |
| Token do GitHub em `electron-builder.json` (app_totem e app_totem-pa): revogar. Ele também vai dentro de todo instalador gerado (`resources/app-update.yml`) | Responsável / admin GitHub | 2026-12-21 |
| api_totem-pa: senhas em texto puro em `autorizedUsers.json`, rotas sem JWT e dados de paciente em log | Responsável + você | 2026-12-21 |
| api_totem sem autenticação: nenhum guard no código, então qualquer um na rede consulta paciente por CPF e abre atendimento. Não conferi se a lib `@haocruz/opentelemetry` (`configureApp`) adiciona alguma proteção | Responsável + você | 2026-12-23 |
