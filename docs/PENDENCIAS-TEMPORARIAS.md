# Pendências temporárias — aviso de máscara (app_totem-pa)

Demanda pausada em 2026-12-23: aviso para o paciente usar máscara nas filas **Doenças de Pele
Transmissíveis** (`skin`) e **Sintomas Respiratórios** (`respiratory`) do totem do PA.
Quando a demanda for retomada ou encerrada, levar o que for permanente para
[PENDENCIAS.md](PENDENCIAS.md) e apagar este arquivo.

## Estado em que ficou

- Repo `app_totem-pa`, branch `feat/aviso-mascara-pele-respiratorio` (criada da `main` 1.15.2), com os
  commits `0e43b7c` (feat: mensagens de máscara) e `cc96f32` (v1.16.0). PR aberto pelo usuário.
- Tela da senha: "POR FAVOR, COLOQUE UMA MÁSCARA COBRINDO O NARIZ E A BOCA." (só `skin`/`respiratory`).
- Home: "Por favor, use máscara cobrindo nariz e boca." entre o botão e a lista, nos dois botões.
- Instaladores gerados (não versionados, em `dist_electron/`): `Totem (PA) v1.16.0-TESTE-DEV.exe` (aponta
  para dev, cópia em Downloads) e `Totem (PA) v1.16.0.exe` (aponta para **prod**, gerado de código não
  commitado; SHA-256 `0044980880e9aa4302171777af598e2c304e3bf637119c237160294d3848a106`).
  **Nenhum dos dois deve ir para um totem.**

## Pendências

| Pendência | Com quem | Desde |
|---|---|---|
| `.env` local do `app_totem-pa` está com valores de **produção**: voltar para dev antes de rodar o app | Você | 2026-12-22 |
| Texto em inglês dos dois avisos (hoje é tradução não aprovada) | Quem pediu a demanda | 2026-12-22 |
| O aviso vale também para o Vergueiro? (hoje aparece em todas as unidades) Os 7 s da tela da senha bastam? | Quem pediu a demanda | 2026-12-22 |
| Trocar `v-html` por `{{ }}` na tela da senha (o texto não tem mais `<br />`) e criar testes unitários de `verifyService()` e do aviso no `Queues` | Você (decisão) | 2026-12-22 |
| Qual versão do app está nos totens do PA hoje? | Responsável | 2026-12-22 |
| Como o build oficial é gerado: versão do Node (o script exige ≥ 17), WSL com Wine ou Windows, e de onde vem o `.env` de prod | Responsável | 2026-12-22 |
| O instalador da 1.15.2 está guardado para rollback? | Responsável | 2026-12-22 |
| O instalador de prod copiado para Downloads sumiu logo após a cópia (antivírus? não confirmado). O Defender bloqueia o instalador nos totens? | Você + responsável | 2026-12-22 |
| O `app_totem-pa` consome o ms-indicacao? Não há URL dele em `src/` (o CLAUDE.md diz que sim) | Responsável | 2026-12-22 |
| Todo build leva o token do GitHub em `resources/app-update.yml` (reforça a revogação já listada em PENDENCIAS.md) | Responsável / admin GitHub | 2026-12-22 |
| `Home.vue`: recarga por horário só para `PA-1`/`PA-2` usa 05:50–22:00 e `showBtnExams` não é usado. Código morto? (o botão Exames real usa 05:50–21:00 em `Queues.vue`) | Responsável | 2026-12-22 |

## Observações técnicas (para não esquecer)

- O auto-update só roda no modo dev (`background.ts`, ramo `WEBPACK_DEV_SERVER_URL`): em produção a
  instalação é manual.
- Gerar o build Windows no WSL troca o `keytar.node` do `node_modules` pela versão Windows. Depois do
  build, restaurar com `npx electron-builder install-app-deps` (Node 16).
- `Queues.vue` tem `<style>` **sem** `scoped`: as classes dele valem para o app inteiro.
- O `setTimeout` de 7 s da tela da senha não é cancelado ao sair da tela (`destroyed` cancela outra
  variável). Já existia antes da demanda.
