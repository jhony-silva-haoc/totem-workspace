# Fluxo ambulatorial — diagramas

As regras detalhadas, com a fonte de cada uma, estão em
[regras-de-negocio/01-fluxo-ambulatorial.md](../regras-de-negocio/01-fluxo-ambulatorial.md).
Os diagramas mostram o que o **código** faz (versão indicada lá). Para visualizar no VS Code, use o
preview de Markdown com suporte a Mermaid.

> A ordem real das telas é **configurada por totem** no management. O diagrama 1 mostra a ordem
> mais completa possível; cada totem pode ter menos telas.

## 1. Telas e desvios

```mermaid
flowchart TD
    Init[Init<br/>Iniciar atendimento] --> Ident[Identifier<br/>CPF]
    Ident -->|atalho de fila na tela| QSel
    Ident -->|não encontrado| SMenu
    Ident -->|alerta 1..8| Alertas{{Alertas de agendamento<br/>ver diagrama 2}}
    Alertas -->|segue| Birth
    Alertas -->|outro serviço| SMenu
    Alertas -->|não / ok| Init
    Ident -->|sem alerta| Birth[Birth<br/>data de nascimento]
    Birth -->|4ª tentativa errada| SMenu
    Birth -->|termo pendente| Termos[Frame de termos] --> PData
    Birth -->|ok| PData[PersonalData]
    PData --> CData[ContactData<br/>PUT /paciente]
    CData --> Sched[Schedule<br/>POST /paciente/:cd/atendimento]
    Sched -->|erro HTTP| SMenu
    Sched --> Guide[GuideSignature<br/>assinatura da guia]
    Guide -->|falha ou sem atendimento/guia| SMenu
    Guide --> SMenu[ServiceMenu<br/>escolha da fila]
    SMenu --> QSel[QueueSelection<br/>gera senha]
    QSel --> QMsg[QueueMessage<br/>imprime lembrete + senha]
    QMsg --> Dept[SendToDepartment<br/>imprime orientação]
    Dept --> Init

    PData -. "check-in TOTEM hoje: alerta e segue" .-> CData
    CData -. "check-in TOTEM hoje: pula" .-> Sched
```

## 2. Alertas da identificação (com trait `check-schedule`)

`right` = agendamento deste setor liberado para check-in · `wrong` = outro setor ·
`reminder` = deste setor, mas cedo demais · *serviço* = o totem tem fila sem `departments`.

```mermaid
flowchart TD
    A[Agendamentos de hoje<br/>view haoc_agendamentos] --> B{Setor do agendamento<br/>está no totem?}
    B -->|não| W[wrong]
    B -->|sim| C{Exame tipo 2<br/>ou sem scheduling_time?}
    C -->|sim| R[right]
    C -->|não| D{Faltam mais que<br/>scheduling_time min?}
    D -->|sim| M[reminder]
    D -->|não| R

    R & W & M --> E{Primeiro caso verdadeiro}
    E -->|1: sem agendamento + serviço| C1[Pergunta outro serviço]
    E -->|2: sem agendamento + sem reminder| C2[Ok → ServiceMenu ou início]
    E -->|3/4: só wrong| C3[Sem agendamento neste setor]
    E -->|5: right depois do último wrong| C5[Pendente em outro setor<br/>Sim segue / Não início]
    E -->|6: reminder depois do último wrong| C6[Pendente + volte às HH:MM]
    E -->|7/8: só reminder| C7[Consulta às HH:MM, volte às HH:MM]
    E -->|nenhum| N[Segue para a próxima tela]
```

## 3. Abertura do atendimento (api_totem)

```mermaid
sequenceDiagram
    autonumber
    participant App as app_totem (Schedule)
    participant API as api_totem
    participant ORA as Oracle TASY
    participant RPA as Beecare / Overmind
    participant TREST as TASY REST

    App->>API: POST /paciente/:cd/atendimento {schedules}
    API->>ORA: haoc_agendamentos (até 30 min de atraso)
    alt nenhum agendamento válido
        API-->>App: 400 "Agendamento não foi encontrado"
    end
    loop cada agendamento (em paralelo)
        API->>ORA: grava schedule_log
        API->>ORA: buscar_fluxo_atendimento
        Note over API: sem autorização e sem elegibilidade e convênio ≠ 267 → PARA
        opt convênio ≠ 267
            API->>ORA: gerar_autorizacao
            API->>RPA: elegibilidade ou autorização
            Note over API: não elegível → PARA
        end
        Note over API: cd_tipo_agenda ≠ 3 → PARA (exame não abre atendimento)
        API->>ORA: gerar_atendimento → nr_atendimento
        opt convênio ≠ 267 e gerarpdf
            API->>ORA: obter_dados_guia
            API->>TREST: gera guia (PDF)
        end
        API->>TREST: gera pulseira (CATE3265)
    end
    API-->>App: 200 + agendamentos (campos vazios = passo que falhou)
```

## 4. Escolha da fila e da senha

```mermaid
flowchart TD
    S[ServiceMenu] --> H{Tem agendamento right?}
    H -->|não| L[Lista filas<br/>valida feriado e horário]
    L --> Q
    H -->|sim| F1{Abriu atendimento e<br/>flow.attendance configurado?}
    F1 -->|sim| QA[Fila flow.attendance] --> Q
    F1 -->|não| F2{Todos right são exame e<br/>flow.exam configurado?}
    F2 -->|sim| P{Tem exame laboratorial hoje?}
    P -->|sim| QE[Fila flow.exam] --> Q
    P -->|não| F3
    F2 -->|não| F3[Filas com o setor do 1º right<br/>prioriza a com a agenda em schedules] --> Q

    Q[QueueSelection] --> Q1{query_search_queue?}
    Q1 -->|sim| X[execute-query no management] -.-> Q2
    Q1 -->|não| Q2{Atrasado e fila de atrasados?}
    Q2 -->|sim| SA[Senha comum: atrasados]
    Q2 -->|não| Q3{80+ e fila preferencial 80?}
    Q3 -->|sim| SP[Senha preferencial 80+]
    Q3 -->|não| Q4{Tem fila preferencial?}
    Q4 -->|sim| BT[Paciente escolhe o tipo]
    Q4 -->|não| SC[Senha comum]
```

> O tracejado em `execute-query` indica comportamento **a confirmar em teste**: a geração da senha
> pela query pode concorrer com as regras seguintes (ver regra 9.3 no documento de regras).
