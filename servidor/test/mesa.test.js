// Voz, gestos e baralho da oficina da Steam.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { WebSocket } from 'ws';
import { Sala, MAX_OFICINA } from '../jogo.js';
import { criarServidor } from '../server.js';
import { BARALHOS } from '../baralhos.js';

const ate = async (c) => { while (!c()) await new Promise((r) => setTimeout(r, 5)); };
async function conectar(porta, rota, primeira) {
  const ws = new WebSocket(`ws://127.0.0.1:${porta}${rota}`);
  const c = { ws, msgs: [], pacotes: [], fim: null, mandar: (m) => ws.send(JSON.stringify(m)) };
  ws.on('message', (d, binario) => (binario ? c.pacotes.push(d) : c.msgs.push(JSON.parse(d))));
  ws.on('close', (n) => { c.fim = n; });
  c.esperar = async (f) => { await ate(() => c.msgs.some(f)); return c.msgs.find(f); };
  await new Promise((r) => ws.on('open', r));
  c.mandar(primeira);
  return c;
}
async function mesaDe(n) {
  const srv = criarServidor({ pasta: 'nao-existe' });
  await new Promise((r) => srv.listen(0, r));
  const porta = srv.address().port;
  const gente = [];
  for (let i = 0; i < n; i++) {
    const c = await conectar(porta, '/ws', { t: i ? 'entrar' : 'criar', nome: 'J' + i, codigo: gente[0]?.codigo });
    Object.assign(c, await c.esperar((m) => m.t === 'entrou'));
    gente.push(c);
  }
  return { srv, porta, gente };
}

test('voz: o pacote chega aos outros da mesma sala com o número de quem falou, e a mesa sabe quem abriu o microfone', { timeout: 5_000 }, async () => {
  const { srv, porta, gente } = await mesaDe(3);
  const outra = await conectar(porta, '/ws', { t: 'criar', nome: 'Longe' });
  Object.assign(outra, await outra.esperar((m) => m.t === 'entrou'));
  const vozes = [];
  for (const g of [...gente, outra]) { const v = await conectar(porta, '/voz', { codigo: g.codigo, token: g.token }); await v.esperar((m) => m.t === 'pronto'); vozes.push(v); }
  const [a, b, c, longe] = vozes;
  a.ws.send(Buffer.from([1, 2, 3])); // o microfone ainda está fechado
  a.mandar({ aberto: true });
  await gente[2].esperar((m) => m.t === 'vozes' && m.abertas.includes(1));
  a.ws.send(Buffer.from([9, 8]));
  a.ws.send(Buffer.alloc(401)); // grande demais
  await ate(() => b.pacotes.length && c.pacotes.length);
  await new Promise((r) => setTimeout(r, 30));
  assert.deepEqual([b, c].map((v) => v.pacotes.map((p) => [...p])), [[[0, 1, 9, 8]], [[0, 1, 9, 8]]]);
  assert.equal(a.pacotes.length + longe.pacotes.length, 0);
  for (let i = 0; i < 400; i++) a.ws.send(Buffer.from([i & 255]));
  await new Promise((r) => setTimeout(r, 60));
  assert.ok(b.pacotes.length < 120, 'quem manda pacote demais é freado');
  gente[0].mandar({ t: 'sair' });
  await ate(() => a.fim === 4001);
  await ate(() => gente[1].msgs.filter((m) => m.t === 'vozes').at(-1).abertas.length === 0);
  srv.encerrar();
});

test('voz: sem o token da sala ninguém ouve nem fala', { timeout: 5_000 }, async () => {
  const { srv, porta, gente } = await mesaDe(1);
  const x = await conectar(porta, '/voz', { codigo: gente[0].codigo, token: 'inventado' });
  await ate(() => x.fim === 4004);
  const y = await conectar(porta, '/voz', 'lixo');
  await ate(() => y.fim === 4004);
  srv.encerrar();
});

test('gestos: a mesa toda vê, um de cada vez', { timeout: 5_000 }, async () => {
  const { srv, gente: [a, b] } = await mesaDe(2);
  a.mandar({ t: 'gesto', n: 99 });
  a.mandar({ t: 'gesto', n: 2 });
  a.mandar({ t: 'gesto', n: 3 });
  assert.deepEqual(await b.esperar((m) => m.t === 'gesto'), { t: 'gesto', de: 1, n: 2 });
  await new Promise((r) => setTimeout(r, 40));
  assert.equal(b.msgs.filter((m) => m.t === 'gesto').length, 1);
  srv.encerrar();
});

test('apontar: a mesa vê para quem ou para onde, sem excesso e sem lixo', { timeout: 5_000 }, async () => {
  const { srv, gente: [a, b] } = await mesaDe(2);
  a.mandar({ t: 'apontar', para: 99 });
  a.mandar({ t: 'apontar', x: 1e9, y: 0, z: 0 });
  a.mandar({ t: 'apontar', para: 2 });
  a.mandar({ t: 'apontar', x: 1, y: 1, z: 1 });
  a.mandar({ t: 'apontar', fim: true });
  await b.esperar((m) => m.fim);
  a.mandar({ t: 'apontar', x: 1.234, y: 0.5, z: -3 });
  await b.esperar((m) => m.x);
  assert.deepEqual(b.msgs.filter((m) => m.t === 'apontar'), [
    { t: 'apontar', de: 1, para: 2 }, { t: 'apontar', de: 1, fim: true }, { t: 'apontar', de: 1, x: 1.23, y: 0.5, z: -3 }]);
  srv.encerrar();
});

test('oficina: só quem criou a sala põe o baralho, ele entra na partida e a foto é pedida', () => {
  const s = new Sala('TEST', BARALHOS);
  for (const n of ['a', 'b', 'c']) s.entrar(n);
  const foto = createHash('sha256').update('x').digest('hex');
  const baralho = { item: '123', nome: 'Do Zé', perguntas: Array.from({ length: 400 }, (_, i) => `P${i} ____`), respostas: [{ texto: '', imagem: foto }, ...Array.from({ length: 800 }, (_, i) => `R${i}`)] };
  assert.throws(() => s.porOficina(2, baralho), /criou a sala/);
  assert.throws(() => s.porOficina(1, { nome: 'x', perguntas: [], respostas: [] }), /vazio/);
  s.porOficina(1, baralho);
  assert.equal(s.config.baralho, 'oficina');
  assert.equal(s.oficina.perguntas.length, MAX_OFICINA.perguntas);
  assert.equal(s.oficina.comFoto.length, MAX_OFICINA.respostas);
  assert.deepEqual(s.estadoPara(2).baralhos.at(-1).item, '123');
  assert.deepEqual(s.imagensQueFaltam(s.achar(1)), [foto]);
  assert.deepEqual(s.imagensQueFaltam(s.achar(2)), []);
  assert.throws(() => s.iniciar(1), /ainda estão chegando/);
  s.guardarImagem(1, foto, Buffer.from('x'));
  s.iniciar(1);
  assert.match(s.pergunta, /^P\d/);
  const todas = [...s.monte, ...s.jogadores.flatMap((j) => j.mao)];
  assert.equal(todas.length, MAX_OFICINA.respostas);
  assert.ok(todas.some((c) => c.imagem === foto));
  // Trocar por outro tira o anterior da lista.
  s.zerar();
  s.porOficina(1, { item: 'x', nome: 'Outro', perguntas: ['a'], respostas: ['b'] });
  assert.deepEqual(s.opcoes.filter((o) => o.id === 'oficina').map((o) => [o.nome, o.item]), [['Outro', '']]);
  assert.equal(s.imagens.size, 0);
});
