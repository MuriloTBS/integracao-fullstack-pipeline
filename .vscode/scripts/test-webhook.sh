#!/usr/bin/env bash
# Testa o webhook do n8n com um payload de exemplo (sem chamar Claude de verdade)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ENV_FILE="$PROJECT_ROOT/n8n/.env"

if [ -f "$ENV_FILE" ]; then
  set -a; source "$ENV_FILE"; set +a
fi

N8N_URL="${N8N_WEBHOOK_URL:-http://localhost:5678/webhook/trigger-ai}"
N8N_TOKEN="${N8N_WEBHOOK_TOKEN:-}"

SAMPLE_CODE=$(cat <<'EOCODE'
function calcularTotal(itens) {
  console.log('calculando...');
  let total = 0;
  // TODO: aplicar desconto
  for (let i = 0; i < itens.length; i++) {
    total = total + itens[i].preco;
  }
  return total;
}
EOCODE
)

PAYLOAD=$(jq -n \
  --arg code "$SAMPLE_CODE" \
  --arg file "app/src/utils/calcular.js" \
  --arg context "Projeto: teste-pipeline | Branch: main" \
  --arg deploy "" \
  '{code: $code, file: $file, context: $context, deploy: $deploy}')

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " Testando webhook: $N8N_URL"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

curl -v -X POST "$N8N_URL" \
  -H "Content-Type: application/json" \
  -H "X-Auth-Token: $N8N_TOKEN" \
  --max-time 120 \
  -d "$PAYLOAD" 2>&1 | grep -v "^*" | grep -v "^}" || true

echo ""
echo "Teste concluído."
