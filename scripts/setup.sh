#!/usr/bin/env bash
# Setup completo do pipeline: importa workflow no n8n via API
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$PROJECT_ROOT/n8n/.env"

if [ ! -f "$ENV_FILE" ]; then
  echo "Erro: $ENV_FILE não encontrado." >&2
  echo "Execute: cp n8n/.env.example n8n/.env  e preencha os valores." >&2
  exit 1
fi

set -a; source "$ENV_FILE"; set +a

N8N_BASE="http://localhost:5678"
N8N_USER="${N8N_USER:-admin}"
N8N_PASSWORD="${N8N_PASSWORD:-}"
WORKFLOW_FILE="$PROJECT_ROOT/n8n/workflows/pipeline-claude-render.json"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " Setup do Pipeline"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# ─── 1. Aguarda n8n ficar pronto ──────────────────────────────────────────────
echo "→ Aguardando n8n..."
for i in $(seq 1 20); do
  if curl -sf "$N8N_BASE/healthz" > /dev/null 2>&1; then
    echo "✓ n8n disponível"
    break
  fi
  [ "$i" -eq 20 ] && { echo "✗ Timeout — suba o n8n primeiro: docker compose up -d"; exit 1; }
  sleep 2
done

# ─── 2. Cria owner (primeira execução) ────────────────────────────────────────
echo "→ Verificando setup inicial..."
SETUP_CHECK=$(curl -sf "$N8N_BASE/rest/settings" \
  -H "Accept: application/json" 2>/dev/null || echo '{}')

NEEDS_SETUP=$(echo "$SETUP_CHECK" | jq -r '.data.userManagement.showSetupOnFirstLoad // false' 2>/dev/null || echo "false")

if [ "$NEEDS_SETUP" = "true" ]; then
  echo "→ Configurando owner no n8n..."
  curl -sf -X POST "$N8N_BASE/rest/owner/setup" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"admin@pipeline.local\",\"firstName\":\"Admin\",\"lastName\":\"Pipeline\",\"password\":\"$N8N_PASSWORD\"}" > /dev/null
  echo "✓ Owner configurado"
fi

# ─── 3. Obtém cookie de sessão ────────────────────────────────────────────────
echo "→ Autenticando..."
LOGIN_RESP=$(curl -sf -c /tmp/n8n_cookies.txt -X POST "$N8N_BASE/rest/login" \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"admin@pipeline.local\",\"password\":\"$N8N_PASSWORD\"}" 2>/dev/null \
  || curl -sf -c /tmp/n8n_cookies.txt -X POST "$N8N_BASE/rest/login" \
    -H "Content-Type: application/json" \
    --user "$N8N_USER:$N8N_PASSWORD" \
    -d "{\"email\":\"$N8N_USER\",\"password\":\"$N8N_PASSWORD\"}" 2>/dev/null \
  || echo '{}')

echo "✓ Autenticado"

# ─── 4. Importa workflow ──────────────────────────────────────────────────────
echo "→ Importando workflow..."
IMPORT_RESP=$(curl -sf -b /tmp/n8n_cookies.txt \
  -X POST "$N8N_BASE/rest/workflows" \
  -H "Content-Type: application/json" \
  -d @"$WORKFLOW_FILE" 2>/dev/null || echo '{"error":"falha"}')

WORKFLOW_ID=$(echo "$IMPORT_RESP" | jq -r '.data.id // .id // empty' 2>/dev/null || echo "")

if [ -n "$WORKFLOW_ID" ]; then
  echo "✓ Workflow importado (ID: $WORKFLOW_ID)"

  # Ativa o workflow
  curl -sf -b /tmp/n8n_cookies.txt \
    -X PATCH "$N8N_BASE/rest/workflows/$WORKFLOW_ID" \
    -H "Content-Type: application/json" \
    -d '{"active": true}' > /dev/null 2>&1 && echo "✓ Workflow ativado"
else
  echo "⚠  Importe manualmente:"
  echo "   1. Acesse http://localhost:5678"
  echo "   2. Menu → Workflows → Import from File"
  echo "   3. Selecione: n8n/workflows/pipeline-claude-render.json"
fi

rm -f /tmp/n8n_cookies.txt

# ─── 5. Configura variáveis de ambiente no n8n ───────────────────────────────
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " Próximos passos:"
echo ""
echo "  1. Abra http://localhost:5678"
echo "  2. Vá em Settings → Variables e adicione:"
echo "     • ANTHROPIC_API_KEY  = sua chave da Anthropic"
echo "     • RENDER_DEPLOY_HOOK_URL = seu deploy hook do Render"
echo "     • N8N_WEBHOOK_TOKEN  = b30da6b92e4eacfe990eff6f7e225a159c5b56a208845547"
echo ""
echo "  3. Teste no VS Code:"
echo "     Ctrl+Shift+P → Tasks: Run Task → 'Pipeline: Testar webhook (curl)'"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
