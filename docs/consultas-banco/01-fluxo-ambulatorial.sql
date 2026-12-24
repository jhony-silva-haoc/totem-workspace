-- =============================================================================
-- Consultas de verificação — Fluxo ambulatorial do Totem
-- AMBIENTE: SOMENTE dbprojeto1 (dev/teste). NUNCA rodar em produção.
-- Todas são SELECT (somente leitura). Pendências relacionadas: docs/PENDENCIAS.md
-- Se alguma der erro de privilégio (ORA-00942 / ORA-01031), me devolva o erro:
-- troco DBA_* por ALL_* ou ajusto.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- Q1. View HAOC_AGENDAMENTOS: existe, está válida e qual o texto atual?
--     Objetivo: comparar com oracle_sql/AGENDAS/Consulta de Agendamentos/HAOC_AGENDAMENTOS.sql
-- -----------------------------------------------------------------------------
SELECT owner, object_name, object_type, status, created, last_ddl_time
  FROM all_objects
 WHERE object_name = 'HAOC_AGENDAMENTOS';

-- Texto da view (devolva o resultado em arquivo; é longo)
SELECT dbms_metadata.get_ddl('VIEW', 'HAOC_AGENDAMENTOS', 'TASY') AS ddl
  FROM dual;


-- -----------------------------------------------------------------------------
-- Q2. Packages do totem: status e última alteração (DDL) no banco
-- -----------------------------------------------------------------------------
SELECT owner, object_name, object_type, status, last_ddl_time
  FROM all_objects
 WHERE object_name IN ('API_JORNADA_TOTEM', 'API_JORNADA_TOTEM_PA',
                       'API_JORNADA_TOTEM_PCK', 'API_JORNADA_TOTEM_PCK_NEW')
 ORDER BY object_name, object_type;

-- Trecho de HAOC_OBTER_DADOS_PC que calcula CHECKIN_REALIZAR
-- (confirma se considera só ORIGEM = 'TOTEM')
SELECT line, text
  FROM all_source
 WHERE owner = 'TASY'
   AND name  = 'API_JORNADA_TOTEM'
   AND type  = 'PACKAGE BODY'
   AND (UPPER(text) LIKE '%CHECKIN_REALIZAR%' OR UPPER(text) LIKE '%ORIGEM%')
 ORDER BY line;


-- -----------------------------------------------------------------------------
-- Q3. Procedures chamadas pela api_totem existem no package do banco?
--     (GERARATENDTOTEM não aparece no SPEC versionado)
-- -----------------------------------------------------------------------------
SELECT object_name, procedure_name
  FROM all_procedures
 WHERE owner = 'TASY'
   AND object_name = 'API_JORNADA_TOTEM'
   AND procedure_name IN ('HAOC_DADOS_PACIENTE', 'HAOC_OBTER_DADOS_PC', 'HAOC_OBTER_DADOS_AUTO',
                          'HAOC_ATUAL_DADOS_PS', 'BUSCAR_FLUXO_ATENDIMENTO', 'GERAR_ATENDIMENTO',
                          'GERAR_AUTORIZACAO', 'ATUALIZAR_CARTEIRINHA', 'GERAR_SENHA_PACIENTE',
                          'HAOC_VINC_SENHA_ATEND', 'GERARATENDTOTEM')
 ORDER BY procedure_name;

-- Assinatura (parâmetros) de cada uma, para comparar com o código Node
SELECT package_name, object_name AS procedure_name, overload, position, argument_name, in_out, data_type
  FROM all_arguments
 WHERE owner = 'TASY'
   AND package_name = 'API_JORNADA_TOTEM'
   AND object_name IN ('BUSCAR_FLUXO_ATENDIMENTO', 'GERAR_ATENDIMENTO', 'GERAR_AUTORIZACAO',
                       'GERAR_SENHA_PACIENTE', 'HAOC_OBTER_DADOS_PC')
 ORDER BY object_name, overload, position;


-- -----------------------------------------------------------------------------
-- Q4. Status de agenda excluídos pela view (L, B, C): o que significam?
--     Primeiro descobre o domínio do atributo no dicionário do TASY.
--     Se TABELA_ATRIBUTO não existir/der erro, me avise.
-- -----------------------------------------------------------------------------
SELECT nm_tabela, nm_atributo, cd_dominio
  FROM tasy.tabela_atributo
 WHERE nm_tabela  IN ('AGENDA_PACIENTE', 'AGENDA_CONSULTA')
   AND nm_atributo = 'IE_STATUS_AGENDA';

-- Depois, com o(s) cd_dominio encontrado(s) acima:
-- SELECT cd_dominio, vl_dominio, ds_valor_dominio
--   FROM tasy.valor_dominio
--  WHERE cd_dominio = :cd_dominio
--  ORDER BY vl_dominio;


-- -----------------------------------------------------------------------------
-- Q5. Regras de conversão usadas pelo totem (tasy.conversao_meio_externo)
--     39  = agenda (cd_interno) -> setor (cd_externo)          [view HAOC_AGENDAMENTOS]
--     100 = convênio usa Overmind p/ elegibilidade se ds_conv_longa = 'A'   [api_totem]
--     104 = convênio usa Overmind p/ autorização  se ds_conv_longa = 'A'    [api_totem]
--     116 = citada na mensagem "Totem - Habilitar integração com a Beecare" [api_totem]
-- -----------------------------------------------------------------------------
SELECT nr_seq_regra, COUNT(*) AS qtd
  FROM tasy.conversao_meio_externo
 WHERE nr_seq_regra IN (39, 100, 104, 116)
 GROUP BY nr_seq_regra
 ORDER BY nr_seq_regra;

SELECT nr_seq_regra, cd_interno, cd_externo, ds_conv_longa, nm_tabela, nm_atributo, ie_sistema_externo
  FROM tasy.conversao_meio_externo
 WHERE nr_seq_regra IN (100, 104, 116)
 ORDER BY nr_seq_regra, cd_externo;


-- -----------------------------------------------------------------------------
-- Q6. Convênio 267: qual é?
-- -----------------------------------------------------------------------------
SELECT cd_convenio, ds_convenio
  FROM tasy.convenio
 WHERE cd_convenio = 267;


-- =============================================================================
-- RODADA 2 (2026-12-23) — complementos das consultas acima
-- AMBIENTE: SOMENTE dbprojeto1. Todas são SELECT.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- Q1b. Texto completo da view HAOC_AGENDAMENTOS, em pedaços de 4000 caracteres
--      (na Q1 o DDL voltou cortado pelo SQL Developer). Exporte o resultado (CSV ou texto).
-- -----------------------------------------------------------------------------
SELECT LEVEL AS parte,
       dbms_lob.substr(ddl, 4000, (LEVEL - 1) * 4000 + 1) AS texto
  FROM (SELECT dbms_metadata.get_ddl('VIEW', 'HAOC_AGENDAMENTOS', 'TASY') AS ddl FROM dual)
CONNECT BY LEVEL <= CEIL(dbms_lob.getlength(ddl) / 4000)
 ORDER BY parte;


-- -----------------------------------------------------------------------------
-- Q2b. O body de API_JORNADA_TOTEM no banco tem as mudanças versionadas de 11/11 e 16/11?
--      No arquivo versionado: body com 8367 linhas, spec com 397;
--      'nr_seq_cor_pele' entrou na GMUD 1352 (16/11); 'function haoc_tipo_guia' fica na linha 5573.
-- -----------------------------------------------------------------------------
SELECT type, COUNT(*) AS linhas
  FROM all_source
 WHERE owner = 'TASY'
   AND name  = 'API_JORNADA_TOTEM'
 GROUP BY type;

SELECT line, text
  FROM all_source
 WHERE owner = 'TASY'
   AND name  = 'API_JORNADA_TOTEM'
   AND type  = 'PACKAGE BODY'
   AND (LOWER(text) LIKE '%nr_seq_cor_pele%' OR LOWER(text) LIKE '%function haoc_tipo_guia%')
 ORDER BY line;


-- -----------------------------------------------------------------------------
-- Q3b. Os 3 últimos parâmetros de GERAR_ATENDIMENTO têm default no banco?
--      (o Node passa só os 7 primeiros)
-- -----------------------------------------------------------------------------
SELECT position, argument_name, in_out, data_type, defaulted
  FROM all_arguments
 WHERE owner = 'TASY'
   AND package_name = 'API_JORNADA_TOTEM'
   AND object_name  = 'GERAR_ATENDIMENTO'
 ORDER BY position;


-- -----------------------------------------------------------------------------
-- Q4b. Significado dos status de agenda (domínio 83, de AGENDA_CONSULTA.IE_STATUS_AGENDA)
-- -----------------------------------------------------------------------------
SELECT cd_dominio, vl_dominio, ds_valor_dominio
  FROM tasy.valor_dominio
 WHERE cd_dominio = 83
 ORDER BY vl_dominio;


-- =============================================================================
-- APOIO AOS TESTES (2026-12-23) — usadas em docs/testes/01-fluxo-ambulatorial.md
-- AMBIENTE: SOMENTE dbprojeto1. Todas são SELECT.
-- Não copie CPF/nome para a documentação: registre só nr_seq_agenda.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- Q7. Agendamentos de hoje que o totem enxerga (candidatos aos casos de teste)
--     cd_tipo_agenda: 2 = exame, 3 = consulta. Convênios: 267 = Particular;
--     619/1969 = Overmind (elegibilidade); demais = Beecare.
-- -----------------------------------------------------------------------------
SELECT ag.nr_sequencia   AS nr_seq_agenda,
       ag.cd_pessoa_fisica,
       pf.nr_cpf,
       ag.cd_tipo_agenda,
       ag.cd_convenio,
       ag.ds_convenio,
       TO_CHAR(ag.agendado_para, 'DD/MM/YYYY HH24:MI') AS agendado_para,
       ag.checkin_realizar
  FROM tasy.haoc_agendamentos ag
  JOIN tasy.pessoa_fisica pf ON pf.cd_pessoa_fisica = ag.cd_pessoa_fisica
 WHERE ag.agendado_para >= TRUNC(SYSDATE)
   AND ag.agendado_para <  TRUNC(SYSDATE) + 1
 ORDER BY ag.cd_tipo_agenda, ag.cd_convenio, ag.agendado_para
 FETCH FIRST 100 ROWS ONLY;


-- -----------------------------------------------------------------------------
-- Q8. Todos os agendamentos de consulta de hoje do paciente (CT03), inclusive os que a view esconde
-- -----------------------------------------------------------------------------
SELECT ac.nr_sequencia, ac.dt_agenda, ac.ie_status_agenda, ac.nr_atendimento, ac.cd_convenio
  FROM tasy.agenda_consulta ac
 WHERE ac.cd_pessoa_fisica = :cd_pessoa_fisica
   AND ac.dt_agenda >= TRUNC(SYSDATE)
   AND ac.dt_agenda <  TRUNC(SYSDATE) + 1
 ORDER BY ac.dt_agenda;


-- -----------------------------------------------------------------------------
-- Q9. Check-ins gravados hoje para o paciente (CT05/CT06)
-- -----------------------------------------------------------------------------
SELECT nr_sequencia, cd_pessoa_fisica, nr_seq_agenda, cd_tipo_agenda, origem, dt_checkin
  FROM tasy.haoc_checkin_realizado
 WHERE cd_pessoa_fisica = :cd_pessoa_fisica
   AND TRUNC(dt_checkin) = TRUNC(SYSDATE)
 ORDER BY dt_checkin;
