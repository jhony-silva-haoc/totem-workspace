#!/usr/bin/env bash
# Recria os links simbólicos dos projetos do totem na raiz deste workspace.
# Os links não são versionados (ver .gitignore) porque o destino depende da máquina.
#
# Uso: scripts/criar-links.sh [pasta_dos_repos_totem] [pasta_do_oracle_sql]
#   Padrões: ~/github-projects/totem e ~/infra-ops/oracle_sql
#
# Nunca sobrescreve nada: se já existir arquivo, pasta ou link com outro destino, só avisa.
# Sai com código 1 se algum link não pôde ser criado.

set -euo pipefail

WORKSPACE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_TOTEM="${1:-$HOME/github-projects/totem}"
ORACLE_SQL="${2:-$HOME/infra-ops/oracle_sql}"
BASE_TOTEM="${BASE_TOTEM%/}"
ORACLE_SQL="${ORACLE_SQL%/}"

PROJETOS_TOTEM=(
  api_totem
  api_totem-management
  api_totem-pa
  app_totem
  app_totem-pa
  ms_queue-generate
)

falhas=0

criar_link() {
  local nome="$1" destino="$2" link="$WORKSPACE/$1"

  if [[ ! -d "$destino" ]]; then
    echo "AVISO  $nome: destino não existe ($destino) — clone o repositório antes"
    falhas=$((falhas + 1))
    return
  fi

  if [[ -L "$link" ]]; then
    if [[ "$(readlink "$link")" == "$destino" ]]; then
      echo "OK     $nome: já aponta para $destino"
    else
      echo "AVISO  $nome: link já existe apontando para $(readlink "$link") — não alterado"
      falhas=$((falhas + 1))
    fi
    return
  fi

  if [[ -e "$link" ]]; then
    echo "AVISO  $nome: já existe arquivo ou pasta com esse nome — não alterado"
    falhas=$((falhas + 1))
    return
  fi

  ln -s "$destino" "$link"
  echo "CRIADO $nome -> $destino"
}

for projeto in "${PROJETOS_TOTEM[@]}"; do
  criar_link "$projeto" "$BASE_TOTEM/$projeto"
done
criar_link oracle_sql "$ORACLE_SQL"

if (( falhas > 0 )); then
  echo "$falhas link(s) não criado(s). Veja os avisos acima."
  exit 1
fi
