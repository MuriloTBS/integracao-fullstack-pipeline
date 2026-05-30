# Pipeline de Desenvolvimento Automatizado com IA

Pipeline que integra **VS Code → n8n → IA (Groq/Llama) → Render** para refatorar código automaticamente e fazer deploy contínuo com validação de qualidade.

---

## Visão Geral

```
┌─────────────┐   arquivo salvo    ┌──────────────────┐
│   VS Code   │ ────────────────►  │  n8n (webhook)   │
│  (dev local)│   ou task manual   │  :5678           │
└─────────────┘                    └────────┬─────────┘
                                            │
                                 ┌──────────▼──────────┐
                                 │  Groq API           │
                                 │  Llama 3.3 70B      │
                                 │  (gratuito)         │
                                 └──────────┬──────────┘
                                            │
                                 ┌──────────▼──────────┐
                                 │  Validação de       │
                                 │  Qualidade          │
                                 │  (regras estáticas) │
                                 └────┬──────────┬─────┘
                                      │ pass      │ fail
                               ┌──────▼──────┐  ┌▼──────────────┐
                               │ Render      │  │ Retorna erros  │
                               │ Deploy Hook │  │ para VS Code   │
                               └──────┬──────┘  └───────────────┘
                                      │
                               ┌──────▼──────┐
                               │  App live   │
                               │  na nuvem   │
                               └─────────────┘
```

---

## Componentes

| Componente | Função | Tecnologia |
|---|---|---|
| **VS Code** | Ambiente de desenvolvimento | Scripts + Tasks |
| **n8n** | Orquestrador de automação | Docker (local) |
| **Groq API** | Refatoração de código com IA | Llama 3.3 70B (grátis) |
| **Render** | Deploy e hospedagem | Web Service (free tier) |
| **GitHub** | Repositório de código | Git |

---

## Como Usar

### Uso básico — só refatorar

Execute no terminal do VS Code ou use `Ctrl+Shift+P → Tasks: Run Task`:

```bash
bash .vscode/scripts/trigger-ai.sh caminho/do/arquivo.js
```

**O que acontece:**
1. O script lê o arquivo e envia para o n8n
2. O n8n chama a Groq API com o código
3. O Llama 3.3 refatora: remove `console.log`, `TODO`, `FIXME`, simplifica loops
4. A validação de qualidade verifica o resultado
5. O código refatorado é retornado no terminal

**Exemplo de output:**
```
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
 Pipeline: src/utils/calcular.js
 Branch: main
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

{
  "status": "success",
  "qualityStatus": "pass",
  "refactoredCode": "...",
  "tokens": { "input": 152, "output": 52 }
}

✓ Qualidade aprovada.
```

---

### Uso com deploy automático

```bash
bash .vscode/scripts/trigger-ai.sh caminho/do/arquivo.js --deploy
```

Com `--deploy`, após aprovação de qualidade o Render é acionado automaticamente e um novo deploy é iniciado em produção.

---

### Atalhos do VS Code

| Atalho / Task | Ação |
|---|---|
| `Ctrl+Shift+A` | Refatorar arquivo atual |
| `Tasks: AI: Refatorar arquivo atual` | Mesmo que acima |
| `Tasks: AI: Refatorar + Deploy (main)` | Refatora e faz deploy |
| `Tasks: n8n: Subir containers` | Inicia o n8n |
| `Tasks: n8n: Ver logs` | Logs do container |
| `Tasks: Pipeline: Testar webhook (curl)` | Teste rápido do pipeline |

---

## Estrutura do Projeto

```
Integração Fullstack/
│
├── app/                          # Aplicação deployada no Render
│   ├── src/
│   │   └── index.js              # Servidor Node.js com /health endpoint
│   ├── package.json
│   ├── package-lock.json
│   └── render.yaml               # Configuração do Render
│
├── n8n/
│   ├── docker-compose.yml        # Container do n8n
│   ├── .env                      # Credenciais (não commitar)
│   ├── .env.example              # Template de configuração
│   └── workflows/
│       └── pipeline-claude-render.json   # Workflow importável
│
├── .vscode/
│   ├── tasks.json                # Tasks do VS Code
│   ├── extensions.json           # Extensões recomendadas
│   └── scripts/
│       ├── trigger-ai.sh         # Script principal do pipeline
│       └── test-webhook.sh       # Teste do webhook
│
├── scripts/
│   ├── setup.sh                  # Setup automático (reimporta workflow)
│   └── mock-claude-api.js        # Mock da API para desenvolvimento
│
├── .gitignore
└── README.md
```

---

## Configuração

### Variáveis de ambiente (`n8n/.env`)

```bash
# n8n
N8N_USER=admin
N8N_PASSWORD=sua_senha_forte
N8N_ENCRYPTION_KEY=chave_32_chars_aleatoria
N8N_WEBHOOK_TOKEN=token_para_autenticar_webhook

# IA — escolha um:
# Groq (gratuito): console.groq.com
# Anthropic (pago): console.anthropic.com
GROQ_API_KEY=gsk_...
# ANTHROPIC_API_KEY=sk-ant-...

# Render deploy hook
# Render Dashboard → Settings → Deploy Hook
RENDER_DEPLOY_HOOK_URL=https://api.render.com/deploy/srv-XXX?key=YYY
```

### Workflow n8n

O arquivo `n8n/workflows/pipeline-claude-render.json` é o workflow completo. Para reimportar após uma reinstalação:

```bash
bash scripts/setup.sh
```

---

## Regras de Qualidade

O pipeline rejeita código que contenha:

| Problema | Motivo |
|---|---|
| `console.log` | Debug não deve ir para produção |
| `TODO` | Tarefa pendente não resolvida |
| `FIXME` | Bug conhecido não corrigido |
| `debugger` | Breakpoint acidental |
| Código < 5 chars | Possível falha da IA |

Para adicionar ou remover regras, edite o nó **"Qualidade"** no workflow n8n (`http://localhost:5678`).

---

## Em Quais Projetos Usar

### ✅ Projetos ideais

**1. APIs e backends Node.js / Python / Go**
- Ideal para limpar rotas, remover logs de debug, padronizar tratamento de erros
- O deploy automático funciona diretamente com Render, Railway, Fly.io

**2. Microsserviços**
- Cada serviço tem seu próprio trigger — o pipeline é stateless e pode processar vários arquivos em paralelo
- Configure um `RENDER_DEPLOY_HOOK_URL` por serviço

**3. Projetos de equipe com padrões de código**
- Substitui parte do code review manual para itens mecânicos (logs, TODOs)
- Adicione regras de qualidade customizadas por projeto no nó n8n

**4. Freelancers e projetos de cliente**
- Acelera a entrega com refatoração automática antes de cada commit
- Reduz retrabalho pós-entrega causado por código sujo

**5. Projetos de aprendizado e MVPs**
- Permite iterar rapidamente: edita, refatora com IA, faz deploy — tudo em segundos
- Custo zero com Groq (gratuito) + Render (free tier)

---

### ⚠️ Projetos que precisam de adaptação

**Monorepos** — configure `Root Directory` no Render e ajuste o caminho relativo no script `trigger-ai.sh`.

**Frontend React/Vue/Angular** — o pipeline funciona, mas o deploy precisa apontar para Vercel ou Netlify em vez do Render. Troque o nó HTTP Request do Render pela URL correspondente.

**Projetos com TypeScript** — adicione uma regra de qualidade para checar se a IA manteve a tipagem. Edite o nó "Qualidade" no n8n.

**Banco de dados / migrations** — não use `--deploy` para arquivos de migration sem revisão humana. Recomendado: pipeline só refatora, o deploy é manual.

---

## Trocar a IA

O nó **"Groq API"** no n8n usa a API da Groq (compatível com OpenAI). Para trocar:

### Anthropic (Claude)
```
URL: https://api.anthropic.com/v1/messages
Header: x-api-key: sk-ant-...
Body: { "model": "claude-opus-4-8", "messages": [...] }
```

### OpenAI (GPT-4o)
```
URL: https://api.openai.com/v1/chat/completions
Header: Authorization: Bearer sk-...
Body: { "model": "gpt-4o", "messages": [...] }
(mesmo formato atual — só troca URL e chave)
```

### Outras APIs compatíveis com OpenAI
Qualquer provedor compatível (Together AI, Mistral, etc.) funciona trocando só a URL e a chave no nó HTTP Request do n8n.

---

## Operação

### Iniciar o sistema

```bash
cd "Integração Fullstack/n8n"
docker compose --env-file .env up -d
```

### Parar

```bash
docker compose down
```

### Ver logs do n8n

```bash
docker logs -f n8n_pipeline
```

### Painel do n8n

Acesse `http://localhost:5678` com as credenciais do `.env`.

---

## Segurança

- O webhook do n8n usa autenticação por header (`X-Auth-Token`) — nunca exponha o n8n sem autenticação
- As chaves de API ficam apenas no `n8n/.env` e no container Docker — nunca sobem para o git
- O `RENDER_DEPLOY_HOOK_URL` deve ser tratado como senha — regenere se vazado
- Para produção, coloque o n8n atrás de um reverse proxy (Nginx/Caddy) com HTTPS

---

## Troubleshooting

| Problema | Solução |
|---|---|
| `webhook not registered` | Reative o workflow em `http://localhost:5678` |
| `Error in workflow` | Veja o log em n8n → Executions |
| Container n8n offline | `docker compose --env-file .env up -d` |
| Chave Groq inválida | Gere uma nova em `console.groq.com` |
| Deploy Render não inicia | Verifique se o Deploy Hook URL está correto em `n8n/.env` |
| Qualidade reprovada | Veja `qualityIssues` na resposta — o campo indica o problema exato |
