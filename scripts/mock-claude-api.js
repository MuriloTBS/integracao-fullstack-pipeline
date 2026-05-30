#!/usr/bin/env node
// Servidor mock que simula a Anthropic API para testes locais
const http = require('http');

const PORT = 3099;

const server = http.createServer((req, res) => {
  if (req.method !== 'POST' || req.url !== '/v1/messages') {
    res.writeHead(404);
    res.end(JSON.stringify({ error: 'not found' }));
    return;
  }

  let body = '';
  req.on('data', chunk => { body += chunk; });
  req.on('end', () => {
    let parsed;
    try { parsed = JSON.parse(body); } catch { parsed = {}; }

    const userMsg = parsed.messages?.[0]?.content || '';
    const codeMatch = userMsg.match(/```[\s\S]*?```/)?.[0] || '';
    const rawCode = codeMatch.replace(/```\w*\n?/, '').replace(/\n?```$/, '').trim();

    // Simula refatoração: remove console.log, TODO, FIXME, reduz loops verbosos
    let refactored = rawCode
      .replace(/console\.log\([^)]*\);?\n?/g, '')
      .replace(/\/\/\s*TODO[^\n]*/g, '')
      .replace(/\/\/\s*FIXME[^\n]*/g, '')
      .replace(/for\s*\(let\s+(\w+)\s*=\s*0;\s*\1\s*<\s*(\w+)\.length;\s*\1\+\+\)/g,
               'for (const item of $2)')
      .replace(/total\s*=\s*total\s*\+\s*(\w+)\.preco/g, 'total += item.preco')
      .trim();

    if (!refactored || refactored.length < 10) {
      refactored = rawCode || '// Código refatorado pelo mock Claude API';
    }

    const response = {
      id: `msg_mock_${Date.now()}`,
      type: 'message',
      role: 'assistant',
      model: 'claude-opus-4-8-mock',
      content: [{ type: 'text', text: refactored }],
      stop_reason: 'end_turn',
      usage: { input_tokens: Math.ceil(body.length / 4), output_tokens: Math.ceil(refactored.length / 4) }
    };

    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(response));

    const file = userMsg.match(/Arquivo: ([^\n]+)/)?.[1] || '?';
    process.stdout.write(`[mock-claude] ${new Date().toISOString()} | ${file} | in:${response.usage.input_tokens} out:${response.usage.output_tokens}\n`);
  });
});

server.listen(PORT, () => {
  process.stdout.write(`Mock Claude API rodando em http://localhost:${PORT}\n`);
  process.stdout.write(`Endpoint: POST http://localhost:${PORT}/v1/messages\n`);
  process.stdout.write(`Configure no n8n/.env:\n  ANTHROPIC_API_KEY=mock-key-local\n  ANTHROPIC_API_URL=http://host.docker.internal:${PORT}\n`);
});
