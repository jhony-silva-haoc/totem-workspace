# Roteiros de teste — Fluxo ambulatorial (DEV)

**Ambiente:** somente **dev**, base **dbprojeto1**. Nunca produção.
**Regras testadas:** [01-fluxo-ambulatorial.md](../regras-de-negocio/01-fluxo-ambulatorial.md) (§ indica a seção).
**Ferramentas:** collection [`postman/totem-fluxo-ambulatorial.postman_collection.json`](../../postman/totem-fluxo-ambulatorial.postman_collection.json)
com o environment [`postman/totem-dev.postman_environment.json`](../../postman/totem-dev.postman_environment.json),
e consultas Q7–Q9 de [01-fluxo-ambulatorial.sql](../consultas-banco/01-fluxo-ambulatorial.sql).

## Antes de começar

1. Preencha o environment (os valores **não** são versionados):
   - `api_totem_url` e `management_url` de **dev** (o management termina em `/api`);
   - `management_token`: faça login no app_totem de dev e copie o `token` do `localStorage`
     (DevTools → Application → Local Storage);
   - `totem_id`: um totem de dev (CT01).
2. Escolha os pacientes de teste com a **Q7** (agendamentos de hoje na dbprojeto1). Os dados da base
   são embaralhados, mas **não copie CPF nem nome para este arquivo**: registre só `nr_seq_agenda` e
   o caso.
3. Os testes marcados com ⚠️ **escrevem na dbprojeto1** (abrem atendimento, geram senha, gravam
   check-in). Um agendamento usado num CT de escrita não serve para repetir o mesmo CT, a menos que
   seja resetado (endpoint de debug ⛔, só com aprovação).
4. Registre cada execução na tabela **Resultados** no fim do arquivo.

## Casos de teste

### Configuração

| CT | O que testar | Como | Resultado esperado (fonte) |
|---|---|---|---|
| CT01 | Ordem real das telas e traits do totem de dev | Postman 1 → `GET totem por id` | JSON com as telas na ordem e as traits (`check-schedule`, `scheduling_time`, `print-bracelet`). **Registrar a ordem**: fecha a pendência "ordem real das telas" (§1) |

### Identificação (§3)

| CT | O que testar | Como | Resultado esperado (fonte) |
|---|---|---|---|
| CT02 | CPF com consulta hoje | Postman 2 com o CPF de um agendamento tipo 3 da Q7 | Dados do paciente + `agendamentos` de hoje, ordenados pelo horário (§3.1) |
| CT03 | A view ignora agendamentos com atendimento ou status L/B/C | Comparar a lista do CT02 com a Q8 (todos os agendamentos de hoje do paciente) | Só aparecem os sem `nr_atendimento` e com status diferente de Livre/Bloqueada/Cancelada (§3.1) |
| CT04 | CPF que não existe na base | Postman 2 com um CPF válido inventado | **Registrar** a resposta (código e corpo). Não está documentado; serve para completar o §3.3 |
| CT05 | Check-in já feito hoje | Postman 2 com um paciente que já passou pelo CT06 hoje | `checkin_realizar = 'N'` no agendamento (§5) |

### Dados pessoais (§5)

| CT | O que testar | Como | Resultado esperado (fonte) |
|---|---|---|---|
| CT06 ⚠️ | Atualização grava check-in do totem | Postman 3 → `PUT atualizar paciente` (só e-mail/telefone fictícios) e depois Q9 | Resposta com os dados atualizados; Q9 mostra 1 linha nova em `haoc_checkin_realizado` com `origem = 'TOTEM'` e data de hoje (§5) |

### Abertura do atendimento (§6, §7)

| CT | O que testar | Como | Resultado esperado (fonte) |
|---|---|---|---|
| CT07 ⚠️ | Consulta, convênio **267 (Particular)** | Postman 4 → `POST abrir atendimento` com um agendamento tipo 3 do convênio 267 | Pula autorização, elegibilidade e guia; volta com `nr_atendimento` preenchido (§7, passos 2, 3 e 5) |
| CT08 ⚠️ | Consulta, convênio que usa **Beecare** | Idem, com convênio sem linha `false` na regra 116 (ex.: 136, 333, 350) | Se a regra de cobertura do plano (`ie_regra`) for 0, 4 ou 6: passa por autorização TASY + Beecare e, se elegível, abre atendimento e gera guia. Se for 1, 2, 5, 8, 9 ou nula: para no passo 1. **Registrar qual aconteceu** (§7) |
| CT09 | Consulta, convênio que usa **Overmind** (619 ou 1969) | **Não executável na dbprojeto1**: esses convênios estão `false`/`false` na regra 116 para consulta, então a cadeia para no passo 1 antes da Overmind | Fica para quando houver configuração que habilite (§7) |
| CT10 ⚠️ | **Exame particular** (tipo 2, convênio 267) | Idem | Pula os passos 2 e 3 (particular) e **para no passo 4** (`cd_tipo_agenda ≠ 3`): não abre atendimento; HTTP **200** com o campo vazio (§7) |
| CT10b | **Exame de convênio** (tipo 2) | Idem | **Para no passo 1** (regra 116 `false`/`false` para exame), com o erro "regra 116"; HTTP **200**. Não chega a escrever no TASY (§7) |
| CT11 | Agendamento com **mais de 30 min de atraso** | Idem, com agendamento de hoje cujo horário já passou há mais de 30 min | HTTP **400** "Agendamento não foi encontrado para o dia de hoje" (§6). Não escreve nada |
| CT12 | Consulta de convênio **não habilitado** na regra 116 | Idem, com convênio `false`/`false` para consulta (ex.: 52) | Cadeia para no passo 1 com o erro "regra 116 / Totem - Habilitar integração com a Beecare"; HTTP **200** com campos vazios. Não escreve no TASY (§7) |

### Fila e senha (§9)

| CT | O que testar | Como | Resultado esperado (fonte) |
|---|---|---|---|
| CT13 | Fila decidida por `query_search_queue` | Postman 6 → `POST executar query da fila` com o `queue_id` de uma fila do totem (CT01) | **Registrar** o retorno. Fecha a pendência "gera uma ou duas senhas? qual?" junto com o CT14 (§9.3) |
| CT14 ⚠️ | Geração de senha | Postman 6 → `POST gerar senha` (`regular`, depois `priority`) | Volta `nr_senha` e `nr_seq_senha` preenchidos (§9.4) |

### Testes no app (app_totem de dev, não dá para fazer só no Postman)

| CT | O que testar | Como | Resultado esperado (fonte) |
|---|---|---|---|
| CT15 | Falha ao gerar senha | Com o app de dev, forçar erro na geração (ex.: fila inexistente configurada no totem de dev) | **Registrar** se o app imprime a senha vazia (pendência; §9.4 diz que o fluxo não para) |
| CT16 | Falha na impressão do lembrete | App de dev sem o agente de impressão (`localhost:4566`) rodando | **Registrar** se o totem fica parado até o alerta de inatividade (pendência, §10) |
| CT17 | Fluxo completo de ponta a ponta | App de dev com um paciente de consulta | Telas na ordem do CT01, atendimento aberto, senha impressa |

## Agendamentos escolhidos (dbprojeto1, 2026-12-23)

Vêm da Q7 de 23/12/2026. **Só servem nesse dia**: o totem e a procedure só consideram agendamentos
de hoje, e `POST /atendimento` só aceita agendamento com até 30 min de atraso
(`agendado_para + 30 min >= sysdate`). Em outro dia, rode a Q7 de novo.

| CT | `nr_seq_agenda` | Tipo | Convênio | Horário | Observação |
|---|---|---|---|---|---|
| CT02, CT03, CT04 | 62028514 | 3 | 136 Sul América | 08:00 | Só leitura: o `GET` mostra os agendamentos do dia inteiro, sem tolerância |
| CT11 | 62028514 | 3 | 136 Sul América | 08:00 | Mais de 30 min de atraso → espera-se 400. Não escreve no TASY |
| CT10b | 4078424181 | 2 | 136 Sul América | 20:30 | Para no passo 1; grava só o log da jornada |
| CT07, CT08, CT10, CT12 | a escolher | | | | Precisam de agendamento **dentro da tolerância**; às 17:51 de 23/12 não havia consulta disponível (a última era 17:30). Fazer num dia útil, de manhã, com Q7 nova |

## Resultados

| Data | CT | `nr_seq_agenda` | Resultado obtido | Igual ao esperado? | Observação |
|---|---|---|---|---|---|
| | | | | | |
