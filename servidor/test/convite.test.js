// Servidor privado: sem o convite não se chega a nada, nem pelo WebSocket.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import { WebSocket } from 'ws';
import { criarServidor } from '../server.js';

const SENHA = 'caixao-de-luxo-7';
async function ligar(t, opcoes) {
  const srv = criarServidor({ pasta: 'nao-existe', ...opcoes });
  await new Promise((r) => srv.listen(0, r));
  t.after(() => srv.encerrar());
  const porta = srv.address().port;
  return { porta, pedir: (rota, headers = {}, method = 'GET') => fetch(`http://127.0.0.1:${porta}${rota}`, { redirect: 'manual', headers, method }) };
}
const abriu = (porta, rota, cookie) => new Promise((r) => {
  const ws = new WebSocket(`ws://127.0.0.1:${porta}${rota}`, { headers: cookie ? { cookie } : {} });
  ws.on('open', () => { ws.terminate(); r(true); });
  ws.on('error', () => r(false));
});

test('convite: sem ele tudo fica fechado, menos a verificação de saúde', async (t) => {
  const { porta, pedir } = await ligar(t, { convite: SENHA });
  for (const rota of ['/', '/index.wasm', '/imagens/ABCD/' + 'a'.repeat(64) + '.jpg', '/tv/ABCD', '/?convite=errada', '/?convite=']) assert.equal((await pedir(rota)).status, 401, rota);
  assert.equal((await pedir('/imagens', {}, 'POST')).status, 401);
  assert.equal((await pedir('/', { cookie: 'convite=' + '0'.repeat(64) })).status, 401);
  for (const rota of ['/ws', '/voz', `/ws?convite=${SENHA}`]) assert.equal(await abriu(porta, rota), false, rota);
  assert.equal((await pedir('/saude')).status, 200);
});

test('convite: o link abre a porta, guarda o resto do endereço e não deixa a senha nele', async (t) => {
  const { porta, pedir } = await ligar(t, { convite: SENHA });
  const r = await pedir(`/?sala=ABCD&convite=${SENHA.toUpperCase()}`, { 'x-forwarded-proto': 'https' });
  assert.equal(r.status, 302);
  assert.equal(r.headers.get('location'), '/?sala=ABCD');
  assert.match(r.headers.get('set-cookie'), /HttpOnly; SameSite=Lax; Secure$/);
  assert.ok(!r.headers.get('set-cookie').includes(SENHA));
  const cookie = r.headers.get('set-cookie').split(';')[0];
  assert.equal((await pedir('/', { cookie })).status, 404); // passou pelo porteiro; a pasta do teste é vazia
  for (const rota of ['/ws', '/voz']) assert.equal(await abriu(porta, rota, cookie), true, rota);
  assert.equal((await pedir(`//mau.com/?convite=${SENHA}`)).headers.get('location'), '/mau.com/');
});

test('convite: a página da senha mantém a sala e não deixa passar HTML', async (t) => {
  const { pedir } = await ligar(t, { convite: SENHA });
  const html = await (await pedir('/?sala=%22%3E%3Cscript%3E')).text();
  assert.ok(html.includes('name="sala"') && !html.includes('<script>'));
});

test('convite: vazio ou curto não liga o servidor; sem a variável, ele é aberto', async (t) => {
  for (const convite of ['', '   ', 'curta']) assert.throws(() => criarServidor({ pasta: 'nao-existe', convite }), /CONVITE/);
  const { porta } = await ligar(t, {});
  assert.equal(await abriu(porta, '/ws'), true);
});

test('arquivos: usa o .br pronto, não o mostra como arquivo, e aceita etiqueta fraca', async (t) => {
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'velorio-'));
  t.after(() => fs.rmSync(pasta, { recursive: true }));
  fs.writeFileSync(path.join(pasta, 'a.js'), 'oi');
  fs.writeFileSync(path.join(pasta, 'a.js.br'), zlib.brotliCompressSync('oi'));
  const { pedir } = await ligar(t, { pasta });
  const r = await pedir('/a.js', { 'accept-encoding': 'gzip, br' });
  assert.equal(r.headers.get('content-encoding'), 'br');
  assert.equal(await r.text(), 'oi');
  assert.equal(await (await pedir('/a.js', { 'accept-encoding': 'identity' })).text(), 'oi');
  assert.equal((await pedir('/a.js.br')).status, 404);
  assert.equal((await pedir('/a.js', { 'if-none-match': 'W/' + r.headers.get('etag') })).status, 304);
});
