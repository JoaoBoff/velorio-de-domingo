import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createHash } from 'node:crypto';
import { WebSocket } from 'ws';
import { Sala, lacunas, MAO } from '../jogo.js';
import { criarServidor } from '../server.js';

const baralho = JSON.parse(fs.readFileSync(new URL('../baralho.json', import.meta.url)));
const montar = (n) => {
  const s = new Sala('TEST', baralho);
  for (let i = 0; i < n; i++) s.entrar('J' + i);
  return s;
};
const jogarTodos = (s) => {
  for (const j of [...s.jogadores]) if (s.fase === 'jogando' && j.online && j.id !== s.juiz && !s.jogadas.has(j.id)) s.jogar(j.id, j.mao.slice(0, lacunas(s.pergunta)).map((c) => c.id));
};
const contar = (s) => {
  const naMesa = ['jogando', 'julgando'].includes(s.fase) ? [...s.jogadas.values()].flat() : [];
  const ids = [...s.monte, ...s.descarte, ...s.jogadores.flatMap((j) => j.mao), ...naMesa].map((c) => c.id);
  assert.equal(new Set(ids).size, ids.length, 'carta duplicada');
  return ids.length;
};

test('baralho: sem repetidas e dentro do limite', () => {
  for (const l of [baralho.perguntas, baralho.respostas]) {
    assert.equal(new Set(l).size, l.length);
    assert.ok(l.every((t) => t.length <= 140));
  }
  assert.ok(baralho.respostas.length >= 100);
});

test('partidas completas de 3 a 10 pessoas, sem perder nem duplicar carta', () => {
  for (let n = 3; n <= 10; n++) {
    const s = montar(n);
    s.configurar(1, { meta: 10 });
    s.iniciar(1);
    const juizes = [];
    while (s.fase !== 'fim') {
      juizes.push(s.juiz);
      jogarTodos(s);
      assert.equal(s.fase, 'julgando');
      s.escolher(s.juiz, 0);
      assert.equal(contar(s), baralho.respostas.length);
      if (s.fase === 'resultado') s.proxima();
    }
    assert.equal(new Set(juizes.slice(0, n)).size, n, 'todo mundo é juiz uma vez por volta');
  }
});

test('estado não vaza mão alheia nem autor antes da escolha', () => {
  const s = montar(4);
  s.iniciar(1);
  jogarTodos(s);
  const e = s.estadoPara(s.juiz);
  assert.ok(e.jogadas.length === 3 && e.jogadas.every((j) => !('autor' in j)));
  assert.ok(!JSON.stringify(e).includes('token'));
  assert.ok(e.jogadores.every((j) => !('mao' in j)));
});

test('regras: juiz não joga, carta alheia não vale, não joga duas vezes', () => {
  const s = montar(3);
  s.iniciar(1);
  const [a, b] = s.jogadores.filter((j) => j.id !== s.juiz);
  const n = lacunas(s.pergunta);
  assert.throws(() => s.jogar(s.juiz, s.achar(s.juiz).mao.slice(0, n).map((c) => c.id)));
  assert.throws(() => s.jogar(a.id, b.mao.slice(0, n).map((c) => c.id)));
  s.jogar(a.id, a.mao.slice(0, n).map((c) => c.id));
  assert.throws(() => s.jogar(a.id, a.mao.slice(0, n).map((c) => c.id)));
  assert.throws(() => s.escolher(s.juiz, 0));
});

test('cartas próprias entram; modo só nossas exige quantidade', () => {
  const s = montar(3);
  s.configurar(1, { baralho: 'nossas' });
  assert.throws(() => s.iniciar(1), /Faltam cartas/);
  s.definirCartas(1, ['Teste __ aqui', 'a', 'b', 'c', 'd'], Array.from({ length: 40 }, (_, i) => 'minha ' + i));
  s.iniciar(1);
  assert.ok(s.jogadores.every((j) => j.mao.length === MAO && j.mao.every((c) => c.texto.startsWith('minha'))));
  assert.ok(s.todasPerguntas.includes('Teste ____ aqui'));
});

test('imagem: só entra no jogo depois de chegar, e some quando ninguém usa', () => {
  const [a, b] = ['a'.repeat(64), 'b'.repeat(64)];
  const s = montar(3);
  s.definirCartas(1, [], ['só texto', { texto: 'com foto', imagem: a }, { texto: '', imagem: b }, { texto: 'inválida', imagem: '../x' }, { texto: '' }, null]);
  assert.deepEqual(s.achar(1).respostas, [{ texto: 'só texto' }, { texto: 'com foto', imagem: a }, { texto: '', imagem: b }, { texto: 'inválida' }]);
  assert.deepEqual(s.imagensQueFaltam(s.achar(1)), [a, b]);
  assert.throws(() => s.guardarImagem(2, a, Buffer.from('x')), /não é de nenhuma carta/);
  assert.throws(() => s.iniciar(1), /ainda estão chegando/);
  s.guardarImagem(1, a, Buffer.from('x'));
  s.prazoImagens = 0;
  s.iniciar(1);
  const todas = [...s.monte, ...s.jogadores.flatMap((j) => j.mao)];
  assert.equal(todas.length, baralho.respostas.length + 3);
  assert.equal(todas.find((c) => c.texto === 'com foto').imagem, a);
  assert.ok(todas.every((c) => c.texto || c.imagem));
  s.sair(1);
  assert.ok(s.imagens.has(a), 'a carta continua no baralho');
  s.fase = 'fim';
  s.denovo(s.dono);
  assert.equal(s.imagens.size, 0);
});

test('juiz sai ou cai: rodada anulada, cartas voltam, jogo segue', () => {
  for (const modo of ['sai', 'cai']) {
    const s = montar(4);
    s.iniciar(1);
    const juiz = s.juiz;
    const a = s.jogadores.find((j) => j.id !== juiz);
    s.jogar(a.id, a.mao.slice(0, lacunas(s.pergunta)).map((c) => c.id));
    if (modo === 'sai') s.sair(juiz); else { s.desconectar(juiz); s.desistirDeEsperar(juiz); }
    assert.equal(s.fase, 'jogando');
    assert.notEqual(s.juiz, juiz);
    assert.equal(s.jogadas.size, 0);
    assert.equal(contar(s), baralho.respostas.length);
    jogarTodos(s);
    assert.equal(s.fase, 'julgando');
  }
});

test('quem cai não trava a rodada', () => {
  const s = montar(4);
  s.iniciar(1);
  const fora = s.jogadores.find((j) => j.id !== s.juiz);
  s.desconectar(fora.id);
  jogarTodos(s);
  assert.equal(s.fase, 'julgando');
});

test('pela rede: criar, entrar, jogar até o fim e reconectar', { timeout: 20_000 }, async () => {
  const srv = criarServidor({ pausaResultado: 20, tolerancia: 200, pasta: 'nao-existe' });
  await new Promise((r) => srv.listen(0, r));
  const url = `ws://127.0.0.1:${srv.address().port}/ws`;
  const bot = (abertura) => new Promise((ok, erro) => {
    const ws = new WebSocket(url);
    const b = { ws, estado: null, msgs: [] };
    ws.on('error', erro);
    ws.on('open', () => ws.send(JSON.stringify(abertura)));
    ws.on('message', (d) => {
      const m = JSON.parse(d);
      b.msgs.push(m);
      if (m.t === 'entrou') { b.token = m.token; b.codigo = m.codigo; }
      if (m.t === 'erro') erro(new Error(m.msg));
      if (m.t === 'estado') { b.estado = m; b.reagir?.(m); ok(b); }
    });
  });
  const a = await bot({ t: 'criar', nome: 'Ana' });
  const outros = [await bot({ t: 'entrar', codigo: a.codigo.toLowerCase(), nome: 'Ana' }), await bot({ t: 'entrar', codigo: a.codigo, nome: 'Beto' })];
  assert.equal(outros[0].estado.jogadores[1].nome, 'Ana 2');

  outros[1].ws.close();
  await new Promise((r) => setTimeout(r, 50));
  assert.equal(a.estado.jogadores[2].online, false);
  outros[1] = await bot({ t: 'voltar', codigo: a.codigo, token: outros[1].token });
  assert.equal(outros[1].estado.eu, 3);

  const fim = new Promise((r) => {
    for (const b of [a, ...outros]) b.reagir = (e) => {
      const euFiz = `${e.rodada}${e.fase}`;
      if (e.fase === 'fim') return r(e);
      if (b.feito === euFiz) return;
      if (e.fase === 'jogando' && e.eu !== e.juiz) { b.feito = euFiz; b.ws.send(JSON.stringify({ t: 'jogar', ids: e.mao.slice(0, e.lacunas).map((c) => c.id) })); }
      if (e.fase === 'julgando' && e.eu === e.juiz) { b.feito = euFiz; b.ws.send(JSON.stringify({ t: 'escolher', indice: 0 })); }
    };
  });
  a.ws.send(JSON.stringify({ t: 'config', meta: 3 }));
  a.ws.send(JSON.stringify({ t: 'iniciar' }));
  const e = await fim;
  assert.ok(e.jogadores.some((j) => j.pontos === 3));
  srv.encerrar();
});

test('pela rede: enviar e baixar imagem', async () => {
  const srv = criarServidor({ pasta: 'nao-existe' });
  await new Promise((r) => srv.listen(0, r));
  const base = `127.0.0.1:${srv.address().port}`;
  const ws = new WebSocket(`ws://${base}/ws`);
  const receber = (t) => new Promise((ok) => ws.on('message', (d) => { const m = JSON.parse(d); if (m.t === t) ok(m); }));
  const entrou = receber('entrou');
  await new Promise((r) => ws.on('open', r));
  ws.send(JSON.stringify({ t: 'criar', nome: 'Ana' }));
  const { codigo, token } = await entrou;

  const jpeg = (lado) => Buffer.from([0xff, 0xd8, 0xff, 0xc0, 0, 11, 8, lado >> 8, lado & 255, lado >> 8, lado & 255, 1, 1, 0x11, 0, 0xff, 0xd9]);
  const hash = createHash('sha256').update(jpeg(512)).digest('hex');
  const faltam = receber('faltam');
  ws.send(JSON.stringify({ t: 'cartas', perguntas: [], respostas: [{ texto: '', imagem: hash }] }));
  assert.deepEqual((await faltam).ids, [hash]);

  const mandar = async (body, h = {}) => (await fetch(`http://${base}/imagens`, { method: 'POST', body, headers: { 'x-sala': codigo, 'x-token': token, ...h } }).catch(() => ({ status: 413 }))).status;
  assert.equal(await mandar(jpeg(512), { 'x-token': 'outro' }), 403);
  assert.equal(await mandar(Buffer.from('<svg onload=alert(1)>')), 415);
  assert.equal(await mandar(jpeg(20000)), 415);
  assert.equal(await mandar(jpeg(300)), 409);
  assert.equal(await mandar(Buffer.alloc(400 * 1024)), 413);
  const url = `http://${base}/imagens/${codigo}/${hash}.jpg`;
  assert.equal((await fetch(url)).status, 404);
  assert.equal(await mandar(jpeg(512)), 204);
  const r = await fetch(url);
  assert.equal(r.headers.get('content-type'), 'image/jpeg');
  assert.deepEqual(Buffer.from(await r.arrayBuffer()), jpeg(512));
  srv.encerrar();
});
