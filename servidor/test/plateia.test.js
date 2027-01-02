import test from 'node:test';
import assert from 'node:assert/strict';
import { WebSocket } from 'ws';
import { Sala } from '../jogo.js';
import { Plateia, maisVotado, MAX_PLATEIA } from '../plateia.js';
import { criarServidor } from '../server.js';
import { BARALHOS } from '../baralhos.js';

const montar = (n, regra = null) => {
  const s = new Sala('TEST', BARALHOS);
  s.config.revelar = false; // as respostas uma por vez têm teste próprio
  s.sortearRegra = () => regra;
  for (let i = 0; i < n; i++) s.entrar('J' + i);
  return s;
};
const jogarTodos = (s) => {
  for (const j of [...s.jogadores]) if (s.fase === 'jogando' && j.id !== s.juiz) s.jogar(j.id, j.mao.slice(0, s.quantas()).map((c) => c.id));
};

test('plateia: quem chega senta no menor lugar vago, e volta para o mesmo com o token', () => {
  const p = new Plateia();
  const [a, b, c] = ['Ana', 'Beto', 'Caio'].map((n) => p.entrar(n));
  assert.deepEqual([a.lugar, b.lugar, c.lugar], [0, 1, 2]);
  p.sair(b.id);
  assert.equal(p.entrar('Duda').lugar, 1);
  assert.equal(p.entrar('outro nome', a.token), a);
  assert.throws(() => p.entrar('  '));
  while (p.total < MAX_PLATEIA) p.entrar('X');
  assert.throws(() => p.entrar('Y'), /cheia/);
  assert.equal(p.entrar('', c.token), c);
});

test('plateia: a favorita ganha 1 ponto além do que o juiz escolheu, e o voto é secreto até lá', () => {
  const s = montar(4);
  const gente = ['a', 'b', 'c'].map((n) => s.plateia.entrar(n));
  s.iniciar(1);
  assert.throws(() => s.votarFavorita(gente[0].id, 0));
  jogarTodos(s);
  const [um, dois] = s.ordem;
  s.votarFavorita(gente[0].id, 0);
  s.votarFavorita(gente[0].id, 1); // trocou de ideia
  s.votarFavorita(gente[1].id, 1);
  s.votarFavorita(gente[2].id, 0);
  assert.throws(() => s.votarFavorita(gente[2].id, 9));
  for (const e of [s.estadoPara(s.juiz), s.estadoPlateia()]) assert.ok(e.jogadas.every((j) => !('favorita' in j) && !('autor' in j)));
  s.escolher(s.juiz, 0);
  assert.equal(s.achar(um).pontos, 1);
  assert.equal(s.achar(dois).pontos, 1);
  assert.deepEqual(s.estadoPara(um).jogadas.map((j) => j.favorita), [false, true, false]);
  s.proxima();
  assert.equal(s.favorita, null);
});

test('plateia: sai um sorteio entre os empatados, e sem voto não sai nada', () => {
  assert.equal(maisVotado([]), null);
  assert.equal(maisVotado([3, 5, 5]), 5);
  const vistos = new Set(Array.from({ length: 80 }, () => maisVotado(['x', 'y', 'x', 'y', 'z'])));
  assert.deepEqual(vistos, new Set(['x', 'y']));
});

test('plateia: a regra mais votada é a da próxima rodada, e a mesa espera os votos', () => {
  const s = montar(3);
  s.iniciar(1);
  jogarTodos(s);
  s.escolher(s.juiz, 0);
  assert.equal(s.plateia.urna, null, 'sem ninguém assistindo não há votação');
  s.proxima(1);

  const [a, b] = [s.plateia.entrar('a'), s.plateia.entrar('b')];
  jogarTodos(s);
  s.escolher(s.juiz, 0);
  const { urna } = s.estadoPlateia();
  assert.equal(new Set(urna.map((r) => r.id)).size, 3);
  assert.ok(urna.every((r) => r.nome && r.texto));
  s.plateia.votarRegra(a.id, urna[2].id);
  assert.throws(() => s.plateia.votarRegra(a.id, 'inventada'));
  assert.throws(() => s.proxima(1), /votando/);
  s.plateia.votarRegra(b.id, urna[2].id);
  s.proxima(1);
  assert.equal(s.regra, urna[2].id);
  assert.equal(s.estadoPara(1).regraDaPlateia, true);
});

test('plateia: cada pessoa reage uma vez de cada vez, e só com o que existe', () => {
  const p = new Plateia();
  const a = p.entrar('a');
  assert.equal(p.reagir(a.id, 'pedra'), false);
  assert.equal(p.reagir(a.id, 'tomate'), true);
  assert.equal(p.reagir(a.id, 'flor'), false);
  a.reagiu = 0;
  assert.equal(p.reagir(a.id, 'flor'), true);
});

test('pela rede: assistir, votar, jogar tomate, perder a conexão e ser posto para fora', { timeout: 10_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, toleranciaPlateia: 60, pausaRobo: 1, tempoRoleta: 0 });
  await new Promise((r) => srv.listen(0, r));
  const base = `127.0.0.1:${srv.address().port}`;
  const abrir = async (m, origin) => {
    const ws = new WebSocket(`ws://${base}/ws`, { origin });
    const c = { ws, msgs: [], mandar: (x) => ws.send(JSON.stringify(x)) };
    c.esperar = async (f) => { for (;;) { const m = c.msgs.find(f); if (m) return m; await new Promise((r) => setTimeout(r, 5)); } };
    ws.on('message', (d) => c.msgs.push(JSON.parse(d)));
    await new Promise((r) => ws.on('open', r));
    c.mandar(m);
    return c;
  };
  const ana = await abrir({ t: 'criar', nome: 'Ana' }, 'https://velorio.exemplo');
  const { codigo, plateia } = await ana.esperar((m) => m.t === 'entrou');
  assert.equal(plateia.url, `https://velorio.exemplo/p/${codigo}`);
  assert.ok(plateia.qr.length >= 21 && plateia.qr.every((l) => l.length === plateia.qr.length));

  const pagina = await fetch(`http://${base}/p/${codigo}`);
  assert.match(await pagina.text(), /Plateia do Velório/);
  assert.equal((await fetch(`http://${base}/plateia/comum.webp`)).headers.get('content-type'), 'image/webp');

  let bia = await abrir({ t: 'assistir', codigo: codigo.toLowerCase(), nome: 'Bia' });
  const { token, lugar } = await bia.esperar((m) => m.t === 'sentou');
  const palco = await bia.esperar((m) => m.t === 'palco');
  assert.ok(!('mao' in palco));
  assert.deepEqual((await ana.esperar((m) => m.t === 'plateia' && m.total === 1)).gente[0].slice(0, 2), [lugar, 'Bia']);
  bia.mandar({ t: 'iniciar' }); // a plateia não manda na mesa
  bia.mandar({ t: 'reagir', tipo: 'tomate' });
  assert.deepEqual((await ana.esperar((m) => m.t === 'reacoes')).lista, [[lugar, 'tomate', 1]]);

  bia.ws.close();
  await new Promise((r) => setTimeout(r, 20));
  bia = await abrir({ t: 'assistir', codigo, token });
  assert.equal((await bia.esperar((m) => m.t === 'sentou')).nome, 'Bia');

  ana.mandar({ t: 'robo' }); ana.mandar({ t: 'robo' }); ana.mandar({ t: 'iniciar' });
  const e = await ana.esperar((m) => m.t === 'estado' && m.fase !== 'lobby');
  assert.equal(e.fase === 'jogando' || e.fase === 'passando' || e.fase === 'votando' || e.fase === 'julgando', true);
  ana.ws.close();
  bia.ws.close();
  srv.encerrar();

  const outro = criarServidor({ tempoRevelar: 5, pasta: 'nao-existe' });
  await new Promise((r) => outro.listen(0, r));
  const ws = new WebSocket(`ws://127.0.0.1:${outro.address().port}/ws`);
  await new Promise((r) => ws.on('open', r));
  const acabou = new Promise((r) => ws.on('message', (d) => r(JSON.parse(d))));
  ws.send(JSON.stringify({ t: 'assistir', codigo: 'ZZZZ', nome: 'Bia' }));
  assert.equal((await acabou).t, 'acabou');
  outro.encerrar();
});

test('pela rede: fechar a plateia manda todo mundo embora e ninguém mais entra', { timeout: 5_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, pasta: 'nao-existe' });
  await new Promise((r) => srv.listen(0, r));
  const abrir = () => new Promise((ok) => { const ws = new WebSocket(`ws://127.0.0.1:${srv.address().port}/ws`); ws.on('open', () => ok(ws)); });
  const receber = (ws, t) => new Promise((ok) => ws.on('message', (d) => { const m = JSON.parse(d); if (m.t === t) ok(m); }));
  const ana = await abrir();
  const entrou = receber(ana, 'entrou');
  ana.send(JSON.stringify({ t: 'criar', nome: 'Ana' }));
  const { codigo } = await entrou;
  const bia = await abrir();
  const sentou = receber(bia, 'sentou'), fora = receber(bia, 'acabou');
  bia.send(JSON.stringify({ t: 'assistir', codigo, nome: 'Bia' }));
  await sentou;
  ana.send(JSON.stringify({ t: 'config', plateia: false }));
  await fora;
  const caio = await abrir();
  const erro = receber(caio, 'erro');
  caio.send(JSON.stringify({ t: 'assistir', codigo, nome: 'Caio' }));
  assert.match((await erro).msg, /fechada/);
  srv.encerrar();
});

// Uma conexão em que cada espera começa onde a anterior parou.
async function cliente(porta, primeira) {
  const ws = new WebSocket(`ws://127.0.0.1:${porta}/ws`);
  const msgs = [];
  ws.on('message', (d) => msgs.push(JSON.parse(d)));
  await new Promise((r) => ws.on('open', r));
  const mandar = (m) => ws.send(JSON.stringify(m));
  mandar(primeira);
  const esperar = async (f) => { for (;;) { const i = msgs.findIndex(f); if (i >= 0) return msgs.splice(0, i + 1).at(-1); await new Promise((r) => setTimeout(r, 5)); } };
  return { mandar, esperar };
}

test('a tela de palco vê a mesa toda e nenhuma mão', { timeout: 5_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, pasta: 'nao-existe', tempoRoleta: 0 });
  await new Promise((r) => srv.listen(0, r));
  const porta = srv.address().port;
  const abrir = (m) => cliente(porta, m);
  const ana = await abrir({ t: 'criar', nome: 'Ana' });
  const { codigo } = await ana.esperar((m) => m.t === 'entrou');
  const r = await fetch(`http://127.0.0.1:${porta}/tv/${codigo.toLowerCase()}`, { redirect: 'manual' });
  assert.equal(r.status, 302);
  assert.equal(r.headers.get('location'), `/?palco=${codigo}`);

  const tv = await abrir({ t: 'telao', codigo });
  assert.match((await tv.esperar((m) => m.t === 'telao')).plateia.url, new RegExp(`/p/${codigo}$`));
  tv.mandar({ t: 'iniciar' }); // a tela de palco não manda em nada
  ana.mandar({ t: 'robo' }); ana.mandar({ t: 'robo' }); ana.mandar({ t: 'iniciar' });
  const minha = await ana.esperar((m) => m.t === 'estado' && m.fase !== 'lobby');
  const dela = await tv.esperar((m) => m.t === 'estado' && m.fase !== 'lobby');
  assert.equal(minha.mao.length, 7);
  assert.deepEqual(dela.mao, []);
  assert.equal(dela.eu, 0);
  assert.equal(dela.jogadores.length, 3);
  const nada = await abrir({ t: 'telao', codigo: 'ZZZZ' });
  await nada.esperar((m) => m.t === 'expirou');
  srv.encerrar();
});

test('a tela de palco não mostra quem jogou cada carta nem com a regra "Sem segredo"', () => {
  const s = montar(4, 'aberta');
  s.iniciar(1);
  jogarTodos(s);
  assert.equal(s.fase, 'julgando');
  assert.ok(s.estadoPara(s.juiz).jogadas.every((j) => j.autor));
  assert.ok(s.estadoPara().jogadas.every((j) => !('autor' in j)));
});

test('subir ao palco: quem levantou a mão é chamado e senta na mesa', { timeout: 5_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, pasta: 'nao-existe', tempoSubir: 150 });
  await new Promise((r) => srv.listen(0, r));
  const abrir = (m) => cliente(srv.address().port, m);
  const ana = await abrir({ t: 'criar', nome: 'Ana' });
  const { codigo } = await ana.esperar((m) => m.t === 'entrou');
  const bia = await abrir({ t: 'assistir', codigo, nome: 'Bia' });
  const caio = await abrir({ t: 'assistir', codigo, nome: 'Caio' });
  await bia.esperar((m) => m.t === 'sentou'); await caio.esperar((m) => m.t === 'sentou');
  ana.mandar({ t: 'chamar', id: 1 }); // ainda sem a mão levantada
  assert.match((await ana.esperar((m) => m.t === 'erro')).msg, /fila/);

  bia.mandar({ t: 'quero', sim: true });
  await ana.esperar((m) => m.t === 'plateia' && m.maos.length === 1);
  caio.mandar({ t: 'quero', sim: true });
  const { maos } = await ana.esperar((m) => m.t === 'plateia' && m.maos.length === 2);
  assert.deepEqual(maos.map((x) => x[1]), ['Bia', 'Caio']);

  ana.mandar({ t: 'chamar', id: maos[0][0] });
  const { token } = await bia.esperar((m) => m.t === 'subiu');
  const e = await ana.esperar((m) => m.t === 'estado' && m.jogadores.length === 2);
  assert.deepEqual([e.jogadores[1].nome, e.jogadores[1].subindo, e.jogadores[1].online], ['Bia', true, false]);
  const jogo = await abrir({ t: 'voltar', codigo, token });
  await jogo.esperar((m) => m.t === 'entrou');
  const f = await ana.esperar((m) => m.t === 'estado' && m.jogadores[1]?.online);
  assert.equal(f.jogadores[1].subindo, false);

  // Quem é chamado e não aparece perde o lugar; quem apareceu fica.
  ana.mandar({ t: 'chamar', id: maos[1][0] });
  await ana.esperar((m) => m.t === 'estado' && m.jogadores.length === 3);
  const g = await ana.esperar((m) => m.t === 'estado' && m.jogadores.length === 2 && m.jogadores[1].online);
  assert.equal(g.jogadores[1].nome, 'Bia');
  srv.encerrar();
});

test('só dá para levantar a mão e chamar fora da partida', () => {
  const s = montar(3);
  const p = s.plateia.entrar('Bia');
  s.pedirParaJogar(p, true);
  assert.throws(() => s.chamar(2, p), /criou a sala/);
  s.iniciar(1);
  assert.equal(p.quer, 0);
  assert.throws(() => s.pedirParaJogar(p, true), /acabar/);
  p.quer = 1;
  assert.throws(() => s.chamar(1, p), /antes de começar/);
});
