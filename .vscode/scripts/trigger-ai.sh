#!/usr/bin/env bash
# Envia o arquivo atual para o pipeline n8n → Claude → Render
set -euo pipefail

FILE_PATH="${1:-}"
DEPLOY_FLAG="${2:-}"

# ─── Validações ────────────────────────────────────────────────────────────────
if [ -z "$FILE_PATH" ]; then
  echo "Erro: informe o caminho do arquivo como argumento." >&2
  exit 1
fi

if [ ! -f "$FILE_PATH" ]; then
  echo "Erro: arquivo não encontrado: $FILE_PATH" >&2
  exit 1
fi

# ─── Carrega variáveis de ambiente ─────────────────────────────────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ENV_FILE="$PROJECT_ROOT/n8n/.env"

if [ -f "$ENV_FILE" ]; then
  set -a
  # shellcheck source=/dev/null
  source "$ENV_FILE"
  set +a
fi

N8N_URL="${N8N_WEBHOOK_URL:-http://localhost:5678/webhook/trigger-ai}"
N8N_TOKEN="${N8N_WEBHOOK_TOKEN:-}"

if [ -z "$N8N_TOKEN" ]; then
  echo "Aviso: N8N_WEBHOOK_TOKEN não definido. Configure n8n/.env" >&2
fi

# ─── Contexto git ──────────────────────────────────────────────────────────────
BRANCH="$(git -C "$PROJECT_ROOT" branch --show-current 2>/dev/null || echo 'sem-git')"
PROJECT_NAME="$(basename "$PROJECT_ROOT")"
RELATIVE_PATH="$(python3 -c "import os; print(os.path.relpath('$FILE_PATH', '$PROJECT_ROOT'))" 2>/dev/null || echo "$FILE_PATH")"

# ─── Monta payload ─────────────────────────────────────────────────────────────
CODE=$(jq -Rs . < "$FILE_PATH")

PAYLOAD=$(jq -n \
  --argjson code "$CODE" \
  --arg file  "$RELATIVE_PATH" \
  --arg deploy "$DEPLOY_FLAG" \
  --arg context "Projeto: $PROJECT_NAME | Branch: $BRANCH" \
  '{code: $code, file: $file, deploy: $deploy, context: $context}')

# ─── Envia para n8n ────────────────────────────────────────────────────────────
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " Pipeline: $RELATIVE_PATH"
echo " Branch:   $BRANCH"
[ -n "$DEPLOY_FLAG" ] && echo " Deploy:   ativado"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

RESPONSE=$(curl -sf -X POST "$N8N_URL" \
  -H "Content-Type: application/json" \
  -H "X-Auth-Token: $N8N_TOKEN" \
  --max-time 120 \
  -d "$PAYLOAD" 2>&1) || {
    echo "✗ Falha ao conectar com n8n em: $N8N_URL"
    echo "  Verifique se o container está rodando: docker ps"
    exit 1
  }

# ─── Exibe resultado ───────────────────────────────────────────────────────────
STATUS=$(echo "$RESPONSE" | jq -r '.status // "unknown"' 2>/dev/null || echo "unknown")
QUALITY=$(echo "$RESPONSE" | jq -r '.qualityStatus // "unknown"' 2>/dev/null || echo "unknown")

echo "$RESPONSE" | jq '.' 2>/dev/null || echo "$RESPONSE"
echo ""

case "$STATUS" in
  "success")
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " ✓  Qualidade: $QUALITY"
    DEPLOY_TRIGGERED=$(echo "$RESPONSE" | jq -r '.deployTriggered' 2>/dev/null)
    if [ "$DEPLOY_TRIGGERED" = "true" ]; then
      DEPLOY_ID=$(echo "$RESPONSE" | jq -r '.deployId // ""' 2>/dev/null)
      echo " ✓  Deploy iniciado no Render (ID: $DEPLOY_ID)"
    else
      echo " ─  Deploy não acionado (passe --deploy para acionar)"
    fi
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ;;
  "quality_fail")
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " ✗  Qualidade reprovada"
    echo "$RESPONSE" | jq -r '.qualityIssues[]' 2>/dev/null | while read -r issue; do
      echo "    • $issue"
    done
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    exit 1
    ;;
  *)
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo " ? Status desconhecido: $STATUS"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    ;;
esac
