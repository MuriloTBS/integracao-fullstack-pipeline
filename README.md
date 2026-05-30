# Pipeline de Desenvolvimento Automatizado com IA

Pipeline que integra **VS Code → n8n (Railway) → Groq/Llama 3.3 → Render** para refatorar código com IA e fazer deploy contínuo com validação de qualidade — rodando **24/7 na nuvem**.

---

## Infraestrutura

| Serviço | URL | Status |
|---|---|---|
| **n8n** (Railway) | `https://n8n-railway-production-adca.up.railway.app` | 24/7 |
| **App** (Render) | `https://integracao-fullstack-app.onrender.com` | 24/7 |
| **Webhook** | `POST .../webhook/trigger-ai` | Ativo |
| **IA** | Groq — Llama 3.3 70B | Gratuito |
| **Repositório app** | `github.com/MuriloTBS/integracao-fullstack-app` | main |
| **Repositório n8n** | `github.com/MuriloTBS/n8n-railway` | main |

---

## Diagrama do Fluxo

```
┌─────────────┐   bash script /    ┌──────────────────────────────┐
│   VS Code   │ ── VS Code Task ──► │  n8n — Railway (24/7)        │
│  (dev local)│                     │  webhook/trigger-ai          │
└─────────────┘                     └────────────┬─────────────────┘
                                                  │
                                     ┌────────────▼─────────────┐
                                     │  Groq API                │
                                     │  Llama 3.3 70B (grátis)  │
                                     │  Refatora o código       │
                                     └────────────┬─────────────┘
                                                  │
                                     ┌────────────▼─────────────┐
                                     │  Validação de Qualidade  │
                                     │  (console.log, TODO...)  │
                                     └──────┬─────────┬─────────┘
                                            │ pass    │ fail
                                   ┌────────▼───┐  ┌──▼──────────────┐
                                   │   Render   │  │  Retorna erros  │
                                   │   Deploy   │  │  para VS Code   │
                                   └────────────┘  └─────────────────┘
```

---

## Como Usar

### Uso básico — refatorar um arquivo

```bash
bash .vscode/scripts/trigger-ai.sh caminho/do/arquivo.js
```

### Refatorar e fazer deploy no Render

```bash
bash .vscode/scripts/trigger-ai.sh caminho/do/arquivo.js --deploy
```

### Pelo VS Code

| Atalho / Task | Ação |
|---|---|
| `Ctrl+Shift+A` | Refatorar arquivo atual |
| `Tasks: AI: Refatorar arquivo atual` | Mesmo que acima |
| `Tasks: AI: Refatorar + Deploy (main)` | Refatora e faz deploy |
| `Tasks: n8n: Subir containers` | Inicia o n8n local (opcional) |
| `Tasks: n8n: Ver logs` | Logs do container local |

---

## Exemplo de Output

**Código enviado (sujo):**
```js
function calcularTotal(itens) {
  console.log('calculando...')  // removido
  let total = 0
  // TODO: aplicar desconto      // removido
  for (let i = 0; i < itens.length; i++) {
    total = total + itens[i].preco  // simplificado
  }
  return total
}
```

**Resposta do pipeline:**
```json
{
  "status": "success",
  "file": "app/src/utils/calcular.js",
  "qualityStatus": "pass",
  "deployTriggered": false,
  "refactoredCode": "function calcularTotal(itens) {\n  let total = 0;\n  for (let i = 0; i < itens.length; i++) {\n    total += itens[i].preco;\n  }\n  return total;\n}",
  "tokens": { "input": 152, "output": 52 },
  "timestamp": "2026-05-30T03:04:32.648Z"
}
```

**Terminal do VS Code:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 Pipeline: app/src/utils/calcular.js
 Branch: main
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✓ Qualidade: pass
─  Deploy não acionado (passe --deploy para acionar)
```

---

## Estrutura do Projeto

```
Integração Fullstack/
│
├── app/                              # Aplicação deployada no Render
│   ├── src/index.js                  # Servidor Node.js com /health endpoint
│   ├── package.json
│   ├── package-lock.json
│   └── render.yaml                   # Configuração do Render (autoDeploy: false)
│
├── n8n/
│   ├── docker-compose.yml            # Container local (desenvolvimento)
│   ├── Dockerfile.railway            # Imagem para Railway
│   ├── railway.toml                  # Config de deploy no Railway
│   ├── .env                          # Credenciais locais (não commitar)
│   ├── .env.example                  # Template
│   └── workflows/
│       └── pipeline-claude-render.json   # Workflow importável
│
├── .vscode/
│   ├── tasks.json                    # Tasks do VS Code
│   ├── extensions.json               # Extensões recomendadas
│   └── scripts/
│       ├── trigger-ai.sh             # Script principal do pipeline
│       └── test-webhook.sh           # Teste do webhook
│
├── scripts/
│   ├── setup.sh                      # Setup automático
│   └── mock-claude-api.js            # Mock para desenvolvimento offline
│
├── .gitignore
└── README.md
```

---

## Credenciais e Acessos

### n8n — Painel de Automações
```
URL:   https://n8n-railway-production-adca.up.railway.app
Email: sergiomurilonogueira@gmail.com
Senha: Pipeline@2024!
```

### Webhook
```
URL:   POST https://n8n-railway-production-adca.up.railway.app/webhook/trigger-ai
Token: X-Auth-Token: b30da6b92e4eacfe990eff6f7e225a159c5b56a208845547
```

### Variáveis de ambiente (`n8n/.env`)
```bash
N8N_WEBHOOK_TOKEN=b30da6b92e4eacfe990eff6f7e225a159c5b56a208845547
N8N_WEBHOOK_URL=https://n8n-railway-production-adca.up.railway.app/webhook/trigger-ai
RENDER_DEPLOY_HOOK_URL=https://api.render.com/deploy/srv-d8d3tbho3t8c73e513jg?key=IKUHdz2jU4I
```

---

## Regras de Qualidade

O pipeline rejeita código que contenha:

| Problema | Impacto |
|---|---|
| `console.log` | Debug em produção |
| `TODO` | Tarefa pendente |
| `FIXME` | Bug conhecido |
| `debugger` | Breakpoint acidental |
| Código < 5 chars | Falha da IA |

Para adicionar regras: edite o nó **"Qualidade"** em `https://n8n-railway-production-adca.up.railway.app`.

---

## Criando Novas Automações no n8n

Qualquer workflow criado no painel do n8n Railway roda 24/7 automaticamente:

1. Acesse `https://n8n-railway-production-adca.up.railway.app`
2. Clique em **+ New Workflow**
3. Monte os nós e ative o toggle
4. O webhook/trigger fica disponível imediatamente, sem precisar do computador

### Nós mais usados

| Nó | Para quê |
|---|---|
| **Webhook** | Receber chamadas externas |
| **HTTP Request** | Chamar qualquer API |
| **Code** | Lógica em JavaScript |
| **IF** | Condições e bifurcações |
| **Schedule Trigger** | Executar em horário fixo |
| **Gmail / Slack** | Notificações |
| **GitHub** | Integrar com repositórios |
| **Google Sheets** | Ler e gravar planilhas |

---

## Em Quais Projetos Usar

### Ideais

| Projeto | Como usar |
|---|---|
| **APIs Node.js / Python** | Limpa logs de debug, padroniza erros, faz deploy direto |
| **Microsserviços** | Um trigger por serviço, cada um com seu deploy hook |
| **Projetos de equipe** | Automatiza itens mecânicos do code review |
| **Freelance / cliente** | Entrega código limpo sem retrabalho manual |
| **MVPs** | Edita → refatora → deploy em segundos |

### Com adaptação

| Projeto | Adaptação necessária |
|---|---|
| **Frontend React/Vue** | Troque Render por Vercel/Netlify no nó HTTP Request |
| **TypeScript** | Adicione regra de qualidade para checagem de tipos |
| **Monorepo** | Configure `Root Directory` no Render por serviço |
| **Migrations** | Não use `--deploy` para arquivos de migration sem revisão humana |

---

## Trocar a IA

O nó **"Groq API"** usa a API da Groq (formato OpenAI). Para trocar, edite o nó HTTP Request no n8n:

### Anthropic (Claude)
```
URL:    https://api.anthropic.com/v1/messages
Header: x-api-key: sk-ant-...
Modelo: claude-opus-4-8
```

### OpenAI (GPT-4o)
```
URL:    https://api.openai.com/v1/chat/completions
Header: Authorization: Bearer sk-...
Modelo: gpt-4o
```

### Outras APIs OpenAI-compatíveis
Qualquer provedor (Together AI, Mistral, etc.) funciona trocando URL e chave.

---

## Operação Local (opcional)

Para rodar o n8n localmente durante desenvolvimento:

```bash
# Iniciar
cd "Integração Fullstack/n8n"
docker compose --env-file .env up -d

# Parar
docker compose down

# Logs
docker logs -f n8n_pipeline

# Painel local
http://localhost:5678
```

---

## Segurança

- O webhook usa `X-Auth-Token` — nunca exponha sem autenticação
- Chaves de API ficam apenas no `.env` e nas variáveis do Railway — nunca no git
- O `RENDER_DEPLOY_HOOK_URL` deve ser tratado como senha — regenere se vazado
- O `.env` está no `.gitignore` e nunca será commitado

---

## Troubleshooting

| Problema | Solução |
|---|---|
| `webhook not registered` | Reative o workflow no painel do n8n Railway |
| `Error in workflow` | Veja Executions no painel do n8n |
| Qualidade reprovada | Veja `qualityIssues` na resposta |
| Chave Groq inválida | Gere nova em `console.groq.com` |
| Deploy Render não inicia | Verifique `RENDER_DEPLOY_HOOK_URL` nas variáveis do Railway |
| Railway offline | Verifique em `railway.app` o status do serviço |
