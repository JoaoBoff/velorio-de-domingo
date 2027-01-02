import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createHash } from 'node:crypto';
import { WebSocket } from 'ws';
import { Sala, REGRAS, MAO, FIGURAS, MAX_JOGADORES } from '../jogo.js';
import { criarServidor } from '../server.js';
import { Fama } from '../fama.js';
import { BARALHOS } from '../baralhos.js';

const juntos = (campo) => [...BARALHOS[0][campo], ...BARALHOS[0].pesadas[campo]];
const baralho = { perguntas: juntos('perguntas'), respostas: juntos('respostas') }; // o que a sala usa se ninguém mexer
// Sem regra informada, as rodadas são normais: a roleta tem os testes dela.
const montar = (n, regra = null) => {
  const s = new Sala('TEST', BARALHOS);
  s.config.revelar = false; // as respostas uma por vez têm teste próprio
  s.sortearRegra = () => regra;
  for (let i = 0; i < n; i++) s.entrar('J' + i);
  return s;
};
const jogarTodos = (s) => {
  for (const j of [...s.jogadores]) if (s.fase === 'jogando' && j.online && j.id !== s.juiz && !s.jogadas.has(j.id)) s.jogar(j.id, j.mao.slice(0, s.quantas()).map((c) => c.id));
};
const contar = (s) => {
  const naMesa = ['jogando', 'julgando', 'votando'].includes(s.fase) ? [...s.jogadas.values()].flat() : [];
  const ids = [...s.monte, ...s.descarte, ...s.jogadores.flatMap((j) => j.mao), ...naMesa].map((c) => c.id);
  assert.equal(new Set(ids).size, ids.length, 'carta duplicada');
  return ids.length;
};

test('baralhos: sem repetidas, dentro do limite e com cartas para a mesa cheia', () => {
  for (const campo of ['perguntas', 'respostas']) {
    const todas = BARALHOS.flatMap((b) => [...b[campo], ...b.pesadas[campo]]);
    assert.equal(new Set(todas).size, todas.length);
    assert.ok(todas.every((t) => t === t.trim() && t && t.length <= 140));
  }
  for (const b of BARALHOS) {
    assert.ok(b.nome && b.texto);
    assert.ok(b.perguntas.length >= 40 && b.respostas.length >= 100, b.id);
    assert.ok(b.perguntas.length + b.pesadas.perguntas.length >= 60 && b.respostas.length + b.pesadas.respostas.length >= 160, b.id);
    assert.ok([...b.perguntas, ...b.pesadas.perguntas].every((p) => (p.match(/_+/g) ?? []).every((l) => l === '____')), b.id);
  }
});

test('a sala joga só com o baralho e o peso escolhidos, mais as cartas de quem está nela', () => {
  const juntar = (campo, peso) => BARALHOS.flatMap((b) => cartasDe(b, campo, peso));
  const cartasDe = (b, campo, peso) => (peso === 'leve' ? b[campo] : [...b[campo], ...b.pesadas[campo]]);
  for (const peso of ['pesado', 'leve']) for (const id of [...BARALHOS.map((b) => b.id), 'todos']) {
    const s = montar(10);
    assert.equal(s.config.peso, 'pesado');
    s.definirCartas(2, ['Minha pergunta'], ['Minha resposta']);
    s.configurar(1, { baralho: id, peso });
    s.configurar(1, { baralho: 'inventado', peso: 'inventado' });
    assert.throws(() => s.configurar(2, { baralho: 'velorio' }), /Só quem criou/);
    assert.equal(s.estadoPara(2).config.baralho, id);
    s.iniciar(1);
    const b = BARALHOS.find((x) => x.id === id);
    const espera = (campo) => (b ? cartasDe(b, campo, peso) : juntar(campo, peso));
    assert.deepEqual(new Set(s.todasPerguntas), new Set([...espera('perguntas'), 'Minha pergunta']));
    const textos = [...s.monte, ...s.jogadores.flatMap((j) => j.mao)].map((c) => c.texto);
    assert.deepEqual(new Set(textos), new Set([...espera('respostas'), 'Minha resposta']));
  }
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
  const n = s.quantas();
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
    s.jogar(a.id, a.mao.slice(0, s.quantas()).map((c) => c.id));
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

const passarTodos = (s) => { for (const j of [...s.jogadores]) if (s.fase === 'passando') s.passar(j.id, j.mao[0].id); };
const pontos = (s) => s.jogadores.map((j) => j.pontos);

test('roleta: partidas completas com regras sorteadas, sem repetir a anterior nem perder carta', () => {
  const vistas = new Set();
  for (let v = 0; v < 60; v++) {
    const s = montar(3 + (v % 8));
    delete s.sortearRegra;
    s.configurar(1, { meta: 10 });
    s.iniciar(1);
    let anterior = null;
    while (s.fase !== 'fim') {
      assert.notEqual(s.regra, anterior);
      vistas.add(anterior = s.regra);
      passarTodos(s);
      assert.equal(s.fase, 'jogando');
      jogarTodos(s);
      if (s.fase === 'votando') for (const j of [...s.jogadores]) s.votar(j.id, s.ordem.findIndex((a) => a !== j.id));
      if (s.fase === 'julgando') s.escolher(s.juiz, 0);
      assert.equal(contar(s), baralho.respostas.length);
      assert.ok(pontos(s).every((p) => p >= 0));
      if (s.fase === 'resultado') s.proxima();
    }
  }
  assert.equal(vistas.size, REGRAS.length);
});

test('passar: a carta escolhida vai para o próximo da lista; quem caiu fica de fora', () => {
  const s = montar(4, 'passar');
  s.iniciar(1);
  assert.equal(s.fase, 'passando');
  assert.throws(() => s.jogar(1, [s.achar(1).mao[0].id]));
  s.desconectar(3);
  const maoDo3 = [...s.achar(3).mao];
  const escolhidas = [1, 2, 4].map((id) => s.achar(id).mao[0]);
  assert.throws(() => s.passar(1, escolhidas[1].id), /não está na tua mão/);
  [1, 2, 4].forEach((id, i) => s.passar(id, escolhidas[i].id));
  assert.equal(s.fase, 'jogando');
  for (const [id, i] of [[2, 0], [4, 1], [1, 2]]) assert.ok(s.achar(id).mao.includes(escolhidas[i]));
  assert.deepEqual(s.achar(3).mao, maoDo3);
  assert.ok(s.jogadores.every((j) => j.mao.length === MAO));
});

test('mesa: todos jogam e votam, ninguém em si, empate pontua todos, e a vez de juiz não se perde', () => {
  const s = montar(4, 'mesa');
  s.iniciar(1);
  const vez = s.indiceJuiz;
  assert.equal(s.juiz, null);
  jogarTodos(s);
  assert.equal(s.fase, 'votando');
  assert.throws(() => s.votar(1, s.ordem.indexOf(1)), /em ti/);
  const e = s.estadoPara(1);
  assert.equal(e.minha, s.ordem.indexOf(1));
  assert.ok(e.jogadas.every((j) => !('autor' in j) && !('votos' in j)));
  for (const [quem, em] of [[1, 2], [2, 1], [3, 1], [4, 2]]) s.votar(quem, s.ordem.indexOf(em));
  assert.deepEqual(pontos(s), [1, 1, 0, 0]);
  assert.equal(s.estadoPara(1).jogadas.reduce((t, j) => t + j.votos, 0), 4);
  s.sortearRegra = () => null;
  s.proxima();
  assert.equal(s.indiceJuiz, (vez + 1) % 4);
});

test('mesa: sair no meio da votação não trava nem deixa voto perdido', () => {
  const s = montar(4, 'mesa');
  s.iniciar(1);
  jogarTodos(s);
  s.votar(1, s.ordem.indexOf(2));
  s.sair(2);
  assert.equal(s.votos.size, 0);
  s.votar(1, s.ordem.indexOf(3));
  s.votar(3, s.ordem.indexOf(4));
  s.desconectar(4);
  assert.equal(s.fase, 'resultado');
  assert.deepEqual(pontos(s), [0, 1, 1]);
});

test('sair ou deixar o tempo acabar na hora de passar carta não trava', () => {
  const s = montar(4, 'passar');
  s.iniciar(1);
  const outros = s.jogadores.filter((j) => j.id !== s.juiz).map((j) => j.id);
  s.passar(outros[0], s.achar(outros[0]).mao[0].id);
  s.sair(outros[1]);
  s.esgotar();
  assert.equal(s.fase, 'jogando');
  assert.equal(contar(s), baralho.respostas.length);
  s.sair(s.juiz);
  assert.equal(s.fase, 'passando');
});

test('tempo esgotado: o jogo escolhe por quem não agiu e a partida chega ao fim em qualquer regra', () => {
  const vistas = new Set();
  for (let v = 0; v < 60; v++) {
    const s = montar(3 + (v % 8));
    delete s.sortearRegra;
    s.configurar(1, { meta: 10 });
    s.iniciar(1);
    if (v % 2) s.desconectar(2);
    while (s.fase !== 'fim') {
      vistas.add(s.regra);
      const { fase } = s;
      s.esgotar();
      assert.notEqual(s.fase, fase);
      assert.equal(contar(s), baralho.respostas.length);
      if (s.fase === 'resultado') s.proxima();
    }
  }
  assert.equal(vistas.size, REGRAS.length);
});

test('tempo esgotado: respeita quem já jogou e só mexe em quem falta', () => {
  const s = montar(4);
  s.iniciar(1);
  const a = s.jogadores.find((j) => j.id !== s.juiz);
  const minhas = a.mao.slice(0, s.quantas());
  const { prazo } = s;
  s.jogar(a.id, minhas.map((c) => c.id));
  assert.equal(s.prazo, prazo, 'jogar não dá tempo extra aos outros');
  s.esgotar();
  assert.equal(s.fase, 'julgando');
  assert.deepEqual(s.jogadas.get(a.id), minhas);
  assert.equal(s.jogadas.size, 3);
  assert.equal(s.automatica, false);
  s.esgotar();
  assert.equal(s.fase, 'resultado');
  assert.equal(s.automatica, true);
  s.proxima();
  assert.equal(s.automatica, false);
});

test('tempo esgotado: só o juiz na mesa espera alguém voltar, com o tempo inteiro', () => {
  const s = montar(3);
  s.iniciar(1);
  const outros = s.jogadores.filter((j) => j.id !== s.juiz);
  for (const j of outros) s.desconectar(j.id);
  s.prazo = 0;
  s.esgotar();
  assert.equal(s.fase, 'jogando');
  assert.ok(s.prazo > Date.now());
  s.prazo = 0;
  s.voltar(outros[0].token);
  assert.ok(s.prazo > Date.now());
});

test('regras de pontos', () => {
  // Pontos antes, regra, índice do vencedor, pontos depois. O juiz é sempre o último.
  for (const [antes, regra, vence, depois] of [
    [[0, 0, 0, 0], 'dobro', 0, [2, 0, 0, 0]],
    [[1, 3, 0, 0], 'assalto', 0, [3, 2, 0, 0]],
    [[0, 0, 0, 0], 'assalto', 0, [1, 0, 0, 0]],
    [[0, 0, 0, 0], 'vizinho', 1, [0, 0, 1, 0]],
    [[0, 0, 0, 0], 'vizinho', 2, [0, 0, 0, 1]],
    [[1, 0, 2, 1], 'virada', 1, [1, 3, 2, 1]],
    [[1, 0, 2, 1], 'virada', 0, [2, 0, 2, 1]],
    [[1, 1, 1, 1], 'virada', 0, [2, 1, 1, 1]],
    [[0, 0, 0, 0], 'propina', 0, [1, 0, 0, 1]],
  ]) {
    const s = montar(4, regra);
    s.iniciar(1);
    s.indiceJuiz = 3;
    s.juiz = 4;
    s.jogadores.forEach((j, i) => { j.pontos = antes[i]; });
    jogarTodos(s);
    s.escolher(4, s.ordem.indexOf(vence + 1));
    assert.deepEqual(pontos(s), depois, regra);
    assert.deepEqual(s.estadoPara(1).jogadores.map((j) => j.ganhou), depois.map((p, i) => p - antes[i]));
  }
});

test('regras de cartas: mãos trocadas, mão nova, às cegas, carta a mais, sem segredo e sorteio', () => {
  const s = montar(4);
  s.iniciar(1);
  const rodada = (regra) => { s.sortearRegra = () => regra; s.novaRodada(); };
  const ids = (j) => j.mao.map((c) => c.id).sort();
  const antes = s.jogadores.map(ids);
  rodada('maos');
  assert.deepEqual(s.jogadores.map(ids), [antes[3], antes[0], antes[1], antes[2]]);
  rodada('nova');
  assert.ok(s.jogadores.every((j) => j.mao.length === MAO));
  assert.equal(s.descarte.length, 4 * MAO);
  rodada('cegas');
  assert.ok(s.estadoPara(1).mao.every((c) => c.oculta && c.texto === '' && !c.imagem));
  rodada('extra');
  jogarTodos(s);
  assert.ok(s.estadoPara(1).jogadas.every((j) => j.cartas.length === s.quantas() && j.cartas.length >= 2));
  rodada('aberta');
  jogarTodos(s);
  assert.ok(s.estadoPara(s.juiz).jogadas.every((j) => j.autor && !('venceu' in j)));
  rodada('sorteio');
  jogarTodos(s);
  assert.equal(s.fase, 'resultado');
  assert.equal(s.ordem.length, 4);
  assert.equal(pontos(s).reduce((a, b) => a + b), 1);
});

test('pela rede: criar, entrar, jogar até o fim e reconectar', { timeout: 20_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, pausaResultado: 20, tolerancia: 200, pasta: 'nao-existe' });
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
      if (e.fase === 'passando') { b.feito = euFiz; b.ws.send(JSON.stringify({ t: 'passar', id: e.mao[0].id })); }
      if (e.fase === 'votando') { b.feito = euFiz; b.ws.send(JSON.stringify({ t: 'votar', indice: e.minha === 0 ? 1 : 0 })); }
      if (e.fase === 'julgando' && e.eu === e.juiz) { b.feito = euFiz; b.ws.send(JSON.stringify({ t: 'escolher', indice: 0 })); }
    };
  });
  a.ws.send(JSON.stringify({ t: 'config', meta: 3 }));
  a.ws.send(JSON.stringify({ t: 'iniciar' }));
  const e = await fim;
  assert.ok(e.jogadores.some((j) => j.pontos >= 3));
  srv.encerrar();
});

test('pela rede: ninguém joga e o relógio leva a partida até o fim', { timeout: 20_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, pausaResultado: 5, tempoJogada: 10, tempoRoleta: 0, folga: 0, pasta: 'nao-existe' });
  await new Promise((r) => srv.listen(0, r));
  const url = `ws://127.0.0.1:${srv.address().port}/ws`;
  const abrir = (abertura, reagir) => {
    const ws = new WebSocket(url);
    ws.on('open', () => ws.send(JSON.stringify(abertura)));
    ws.on('message', (d) => reagir(JSON.parse(d), ws));
  };
  await new Promise((fim) => abrir({ t: 'criar', nome: 'Ana' }, (m, ws) => {
    if (m.t === 'entrou') for (const nome of ['Beto', 'Caio']) abrir({ t: 'entrar', codigo: m.codigo, nome }, () => {});
    if (m.fase === 'lobby' && m.jogadores.length === 3) ws.send(JSON.stringify({ t: 'iniciar' }));
    if (m.fase === 'fim') fim();
  }));
  srv.encerrar();
});

test('pela rede: enviar e baixar imagem', async () => {
  const srv = criarServidor({ tempoRevelar: 5, pasta: 'nao-existe' });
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

// Uma rodada disputada por três cartas, em que a primeira ganha ou perde.
const rodada = (f, carta, venceu, disputada = true) =>
  f.registrar([{ cartas: [{ texto: carta }], venceu }, { cartas: [{ texto: 'x' + Math.random() }], venceu: !venceu }, { cartas: [{ texto: 'y' + Math.random() }], venceu: false }], disputada);

test('fama: resposta que sempre vence vira lendária e desce se começar a perder', () => {
  const f = new Fama();
  const niveis = [1, 2, 3].map(() => { rodada(f, 'A', true); return f.nivelResposta({ texto: 'A' }); });
  assert.deepEqual(niveis, [0, 1, 3]);
  rodada(f, 'A', false);
  assert.equal(f.nivelResposta({ texto: 'A' }), 2);
  for (let i = 0; i < 6; i++) rodada(f, 'A', false);
  assert.equal(f.nivelResposta({ texto: 'A' }), 0);
  assert.equal(f.nivelResposta({ texto: 'A', imagem: 'a'.repeat(64) }), 0, 'com imagem é outra carta');
});

test('fama: ganhar na média da sorte, no sorteio ou sem adversário não dá nível', () => {
  const f = new Fama();
  for (let i = 0; i < 30; i++) rodada(f, 'A', i % 3 === 0);
  assert.equal(f.nivelResposta({ texto: 'A' }), 0);
  for (let i = 0; i < 5; i++) {
    rodada(f, 'B', true, false);
    f.registrar([{ cartas: [{ texto: 'C' }], venceu: true }], true);
  }
  assert.equal(f.nivelResposta({ texto: 'B' }) + f.nivelResposta({ texto: 'C' }), 0);
});

test('fama: a sala registra as rodadas e manda o nível para cada um', () => {
  const s = montar(4);
  s.iniciar(1);
  jogarTodos(s);
  const [carta] = s.jogadas.get(s.ordem[0]);
  for (let i = 0; i < 2; i++) rodada(s.fama, carta.texto, true);
  assert.equal(s.estadoPara(1).jogadas[0].cartas[0].nivel, 1);
  s.escolher(s.juiz, 0);
  const e = s.estadoPara(1);
  assert.equal(e.jogadas[0].cartas[0].nivel, 3);
  assert.deepEqual(e.subiram.map((c) => [c.texto, c.nivel]), [[carta.texto, 3]]);
  s.proxima();
  assert.deepEqual(s.estadoPara(1).subiram, []);
  const parada = montar(3);
  parada.iniciar(1);
  jogarTodos(parada);
  parada.automatica = true;
  parada.escolher(parada.juiz, 0);
  assert.equal(parada.fama.registros.size, 0, 'escolha do relógio não conta');
  const cega = montar(3, 'cegas');
  cega.iniciar(1);
  assert.ok(cega.estadoPara(1).mao.every((c) => c.nivel === undefined), 'às cegas não entrega o nível');
});

test('fama: fica no arquivo, sem o texto das cartas, e aguenta arquivo estragado', () => {
  const arquivo = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'fama-')), 'dados', 'fama.json');
  const f = new Fama(arquivo);
  for (let i = 0; i < 3; i++) rodada(f, 'segredo', true);
  f.gravar();
  assert.ok(!fs.readFileSync(arquivo, 'utf8').includes('segredo'));
  assert.equal(new Fama(arquivo).nivelResposta({ texto: 'segredo' }), 3);
  fs.writeFileSync(arquivo, '{"pantiga":[3,2],"rnova":[3,3,1]}');
  assert.deepEqual([...new Fama(arquivo).registros.keys()], ['rnova'], 'pergunta não tem mais nível');
  fs.writeFileSync(arquivo, '{"r');
  assert.equal(new Fama(arquivo).registros.size, 0);
  assert.ok(fs.existsSync(arquivo + '.estragado'));
});

test('tempo: a sala escolhe, e julgar com a mesa cheia dá mais tempo', () => {
  const s = montar(10);
  s.configurar(1, { tempo: 30 });
  s.configurar(1, { tempo: 7 });
  assert.equal(s.config.tempo, 30);
  s.iniciar(1);
  assert.equal(s.duracao, 30_000);
  jogarTodos(s);
  assert.equal(s.ordem.length, 9);
  assert.equal(s.estadoPara(1).duracao, 45_000);
  const p = montar(4);
  p.iniciar(1);
  jogarTodos(p);
  assert.equal(p.duracao, 20_000, 'com poucas respostas, o tempo é o mesmo');
});

test('roleta: só saem as regras escolhidas; com uma ela repete, sem nenhuma a rodada é normal', () => {
  for (const roleta of [['dobro', 'virada'], ['propina'], []]) {
    const s = montar(3);
    delete s.sortearRegra;
    assert.throws(() => s.configurar(2, { roleta }));
    s.configurar(1, { meta: 10, roleta: [...roleta, 'inventada'] });
    assert.deepEqual(s.config.roleta.toSorted(), roleta.toSorted());
    s.iniciar(1);
    while (s.fase !== 'fim') {
      assert.ok(roleta.length ? roleta.includes(s.regra) : s.regra === null);
      if (!roleta.length) assert.ok(s.prazo <= Date.now() + 20_000, 'sem roleta não há tempo de giro');
      jogarTodos(s);
      s.escolher(s.juiz, 0);
      if (s.fase === 'resultado') s.proxima();
    }
  }
});

test('robôs: completam a mesa, dão lugar a gente, nunca viram donos e não dão fama', () => {
  const s = montar(1);
  assert.throws(() => s.iniciar(1), /pelo menos 3/);
  for (let i = 0; i < 9; i++) s.porRobo(1);
  assert.throws(() => s.porRobo(1), /cheia/);
  assert.equal(new Set(s.jogadores.map((j) => j.nome)).size, 10);
  s.entrar('Ana');
  assert.equal(s.jogadores.length, 10);
  assert.equal(s.jogadores.filter((j) => j.robo).length, 8);
  assert.throws(() => s.porRobo(s.jogadores.at(-1).id), /criou/);
  for (let i = 0; i < 6; i++) s.tirarRobo(1);
  s.sair(1);
  assert.equal(s.achar(s.dono).nome, 'Ana');
  s.iniciar(s.dono);
  let julgou = false;
  while (s.fase !== 'fim' && !julgou) {
    for (let r; (r = s.roboDaVez());) { julgou ||= s.fase === 'julgando'; s.escolherPor(r); }
    const ana = s.achar(s.dono);
    if (s.falta(ana)) s.escolherPor(ana);
    if (julgou) assert.equal(s.automatica, true);
    if (s.fase === 'resultado') s.proxima();
  }
  assert.ok(julgou);
  s.sair(s.dono);
  assert.equal(s.dono, null);
  assert.equal(s.entrar('Beto').id, s.dono);
});

test('pela rede: uma pessoa e dois robôs jogam até o fim', { timeout: 20_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, pausaResultado: 5, tempoRoleta: 0, pausaRobo: 1, pasta: 'nao-existe' });
  await new Promise((r) => srv.listen(0, r));
  const ws = new WebSocket(`ws://127.0.0.1:${srv.address().port}/ws`);
  const mandar = (m) => ws.send(JSON.stringify(m));
  ws.on('open', () => mandar({ t: 'criar', nome: 'Ana' }));
  await new Promise((fim, erro) => {
    let feito = '';
    ws.on('message', (d) => {
      const e = JSON.parse(d);
      if (e.t === 'erro') return erro(new Error(e.msg));
      if (e.t !== 'estado') return;
      if (e.fase === 'fim') return fim();
      const vez = `${e.rodada} ${e.fase} ${e.jogadores.length}`;
      if (vez === feito) return;
      feito = vez;
      if (e.fase === 'lobby') { if (e.jogadores.length < 3) mandar({ t: 'robo' }); else { mandar({ t: 'config', meta: 3 }); mandar({ t: 'iniciar' }); } }
      if (e.fase === 'jogando' && e.eu !== e.juiz) mandar({ t: 'jogar', ids: e.mao.slice(0, e.lacunas).map((c) => c.id) });
      if (e.fase === 'passando') mandar({ t: 'passar', id: e.mao[0].id });
      if (e.fase === 'votando') mandar({ t: 'votar', indice: e.minha === 0 ? 1 : 0 });
      if (e.fase === 'julgando' && e.eu === e.juiz) mandar({ t: 'escolher', indice: 0 });
    });
  });
  ws.close();
  srv.encerrar();
});

test('bonecos: cada um com o seu, e a troca só vale antes de começar', () => {
  const s = new Sala('TEST', BARALHOS);
  s.config.revelar = false; // as respostas uma por vez têm teste próprio
  s.entrar('Ana', 5);
  s.entrar('Beto', 5);
  s.entrar('Caio', 'inválida');
  const figuras = () => s.jogadores.map((j) => j.figura);
  assert.deepEqual(figuras().slice(0, 2), [5, 6]);
  assert.throws(() => s.trocarFigura(1, 6), /Beto já está/);
  for (const ruim of [undefined, -1, FIGURAS, 1.5, '3']) assert.throws(() => s.trocarFigura(1, ruim));
  assert.equal(figuras()[0], 5);
  while (s.jogadores.length < MAX_JOGADORES) s.porRobo(1);
  const robo = s.jogadores.find((j) => j.robo);
  const queria = robo.figura;
  s.trocarFigura(1, queria);
  assert.equal(figuras()[0], queria);
  assert.equal(robo.figura, 5, 'o robô cede o boneco e fica com o outro');
  assert.equal(new Set(figuras()).size, MAX_JOGADORES);
  assert.ok(figuras().every((f) => Number.isInteger(f) && f >= 0 && f < FIGURAS));
  s.iniciar(1);
  assert.throws(() => s.trocarFigura(1, robo.figura));
});

test('cada boneco tem o seu arquivo para o navegador baixar', async () => {
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'bonecos-'));
  fs.cpSync(new URL('../public/bonecos', import.meta.url), path.join(pasta, 'bonecos'), { recursive: true });
  const nomes = fs.readdirSync(path.join(pasta, 'bonecos'));
  assert.equal(nomes.length, FIGURAS + 20, 'os bonecos, mais a roleta, a roda, o pódio e as peças dos cenários');
  const srv = criarServidor({ tempoRevelar: 5, pasta });
  await new Promise((ok) => srv.listen(0, ok));
  try {
    const r = await fetch(`http://127.0.0.1:${srv.address().port}/bonecos/${nomes[0]}`);
    assert.equal(r.status, 200);
    assert.deepEqual(Buffer.from(await r.arrayBuffer()), fs.readFileSync(path.join(pasta, 'bonecos', nomes[0])));
  } finally {
    srv.close();
    fs.rmSync(pasta, { recursive: true });
  }
});

test('pódio: no fim vão as três melhores respostas da noite, e antes disso nenhuma', () => {
  const s = montar(4);
  s.configurar(1, { meta: 5, roleta: [] });
  s.iniciar(1);
  let rodadas = 0;
  while (s.fase !== 'fim') {
    jogarTodos(s);
    assert.deepEqual(s.estadoPara(1).melhores, []);
    if (++rodadas === 2) for (let i = 0; i < 3; i++) rodada(s.fama, s.jogadas.get(s.ordem[0])[0].texto, true);
    s.automatica = rodadas === 1;
    s.escolher(s.juiz, 0);
    if (s.fase !== 'fim') s.proxima();
  }
  assert.ok(rodadas >= 5);
  const { melhores } = s.estadoPara(1);
  assert.equal(melhores.length, 3);
  assert.equal(melhores[0].cartas[0].nivel, 3, 'a lendária vem primeiro');
  assert.equal(melhores[1].pergunta, s.pergunta, 'depois, a mais recente');
  assert.ok(melhores.every((m) => m.autor && m.cartas.length));
  s.denovo(1);
  assert.deepEqual(s.noite, []);
});

test('cenário: quem criou a sala escolhe, e só entre os que existem', () => {
  const s = montar(3);
  s.configurar(1, { cenario: 'capela' });
  s.configurar(1, { cenario: 'praia' });
  assert.equal(s.estadoPara(2).config.cenario, 'capela');
  assert.throws(() => s.configurar(2, { cenario: 'boteco' }));
  s.iniciar(1);
  assert.throws(() => s.configurar(1, { cenario: 'boteco' }));
});

test('as respostas aparecem uma por vez, e só quem julga passa para a próxima', () => {
  const s = montar(4);
  s.config.revelar = true;
  s.sortearRegra = () => null;
  s.iniciar(1);
  for (const j of s.jogadores) if (j.id !== s.juiz) s.jogar(j.id, j.mao.slice(0, s.quantas()).map((c) => c.id));
  assert.equal(s.fase, 'revelando');
  const visto = () => s.estadoPara(s.juiz);
  assert.equal(visto().jogadas.length, 1);
  assert.equal(visto().respostas, 3);
  assert.ok(!('autor' in visto().jogadas[0]));
  assert.ok(visto().resta >= 2_000);
  assert.throws(() => s.escolher(s.juiz, 0), /hora de escolher/);
  const outro = s.jogadores.find((j) => j.id !== s.juiz).id;
  assert.throws(() => s.mostrarProxima(outro), /juiz/);
  assert.equal(s.roboDaVez(), undefined);
  s.mostrarProxima(s.juiz);
  assert.equal(visto().jogadas.length, 2);
  s.esgotar(); // o relógio também passa
  assert.equal(visto().jogadas.length, 3);
  // Quem já apareceu e sai não esconde uma carta nova nem pula outra.
  s.sair(s.ordem[0]);
  assert.equal(visto().jogadas.length, 2);
  assert.equal(s.fase, 'revelando');
  s.mostrarProxima(s.juiz);
  assert.equal(s.fase, 'julgando');
  assert.equal(visto().jogadas.length, 2);
  s.escolher(s.juiz, 1);
  assert.equal(s.fase, 'resultado');
});

test('sem juiz, quem criou a sala passa as respostas; "Deus decide" só sorteia no fim', () => {
  const s = montar(3);
  s.config.revelar = true;
  s.sortearRegra = () => 'sorteio';
  s.iniciar(1);
  for (const j of s.jogadores) s.jogar(j.id, j.mao.slice(0, s.quantas()).map((c) => c.id));
  assert.equal(s.fase, 'revelando');
  s.mostrarProxima(1); s.mostrarProxima(1);
  assert.equal(s.vencedores.length, 0);
  s.mostrarProxima(1);
  assert.equal(s.vencedores.length, 1);
});

test('o sino do juiz tira tempo de quem falta, com limite', () => {
  const s = montar(4);
  s.sortearRegra = () => null;
  s.iniciar(1);
  const [a, b, c] = s.jogadores.filter((j) => j.id !== s.juiz);
  assert.throws(() => s.tocarSino(a.id), /juiz/);
  s.jogar(a.id, a.mao.slice(0, s.quantas()).map((x) => x.id));
  const antes = s.prazo;
  assert.deepEqual(s.tocarSino(s.juiz).sort(), [b.id, c.id].sort());
  assert.ok(s.prazo <= antes - 1_000);
  assert.deepEqual(s.tocarSino(s.juiz), []); // depressa demais
  for (let i = 0; i < 9; i++) { s.bateu = 0; s.tocarSino(s.juiz); }
  assert.equal(s.estadoPara(1).sinos, 0);
  assert.ok(s.prazo >= antes - 5_000);
  s.batidas = 0; s.bateu = 0; s.prazo = Date.now() + 3_000;
  const curto = s.prazo;
  s.tocarSino(s.juiz);
  assert.equal(s.prazo, curto); // perto do fim ele faz barulho, mas não tira mais nada
});

test('partida rápida: acaba no número de rodadas, e vence quem tem mais pontos', () => {
  const s = montar(3);
  s.configurar(1, { rodadas: 5, meta: 3 });
  s.configurar(1, { rodadas: 4 });
  s.iniciar(1);
  jogarTodos(s);
  s.anular(); // a rodada anulada não conta
  for (let i = 1; i <= 5; i++) {
    assert.equal(s.estadoPara(1).feitas, i - 1);
    jogarTodos(s);
    for (const j of s.jogadores) j.pontos = { [s.ordem[0]]: 8, [s.ordem[1]]: 9 }[j.id] ?? 2; // os pontos não acabam a partida
    s.premiar([s.ordem[0]]);
    assert.equal(s.fase, i === 5 ? 'fim' : 'resultado');
    if (i < 5) s.proxima();
  }
  assert.deepEqual(s.estadoPara(2).campeoes, [...s.ordem].sort());
  assert.equal(s.estadoPara().campeoes.length, 2);
  s.denovo(1);
  assert.equal(s.feitas, 0);
  assert.equal(s.config.rodadas, 5);
});

test('trocar a mão: uma vez por partida, só antes de jogar, sem perder carta', () => {
  const s = montar(3);
  s.configurar(1, { roleta: [] });
  s.iniciar(1);
  const total = contar(s);
  const j = s.jogadores.find((x) => x.id !== s.juiz);
  const antes = j.mao.map((c) => c.id);
  assert.throws(() => s.trocarMao(s.juiz, [s.achar(s.juiz).mao[0].id]));
  assert.throws(() => s.trocarMao(j.id, []));
  assert.throws(() => s.trocarMao(j.id, [antes[0], antes[0]]));
  assert.throws(() => s.trocarMao(j.id, [999_999]));
  assert.equal(s.estadoPara(j.id).trocou, false);
  s.trocarMao(j.id, antes.slice(0, 4));
  assert.equal(j.mao.length, MAO);
  assert.ok(antes.slice(0, 4).every((id) => !j.mao.some((c) => c.id === id)));
  assert.ok(antes.slice(4).every((id) => j.mao.some((c) => c.id === id)));
  assert.equal(contar(s), total);
  assert.equal(s.estadoPara(j.id).trocou, true);
  assert.throws(() => s.trocarMao(j.id, [j.mao[0].id]), /já trocou/);
  // Com o monte vazio, as que saíram voltam, e a mão continua cheia.
  const outro = s.jogadores.find((x) => x.id !== s.juiz && x !== j);
  s.monte = []; s.descarte = [];
  s.trocarMao(outro.id, outro.mao.map((c) => c.id));
  assert.equal(outro.mao.length, MAO);
  jogarTodos(s);
  s.premiar([j.id]);
  s.fase = 'fim';
  s.denovo(1);
  assert.equal(j.trocou, false);
});

test('vencer uma lendária dos outros vale 1 ponto a mais', () => {
  for (const [regra, automatica, ganho] of [[null, false, 2], [null, true, 1], ['sorteio', false, 1]]) {
    const s = montar(4, regra);
    s.iniciar(1);
    const [a, b] = s.jogadores.filter((j) => j.id !== s.juiz);
    const lenda = b.mao[0];
    s.fama.nivelResposta = ({ texto }) => (texto === lenda.texto ? 3 : 0);
    jogarTodos(s);
    if (s.fase !== 'julgando') s.fase = 'julgando';
    const antes = a.pontos;
    s.automatica = automatica;
    s.jogadas.set(b.id, [lenda]);
    if (regra !== 'sorteio') s.premiar([a.id]); else { s.ganhos.clear(); a.pontos = antes; s.premiar([a.id]); }
    assert.equal(a.pontos - antes, ganho);
    assert.equal(s.estadoPara(a.id).derrubadas.length, ganho - 1);
  }
  // A lendária que vence não derruba ninguém.
  const s = montar(4);
  s.iniciar(1);
  const b = s.jogadores.find((j) => j.id !== s.juiz);
  const lenda = b.mao[0];
  s.fama.nivelResposta = ({ texto }) => (texto === lenda.texto ? 3 : 0);
  s.jogadas.set(b.id, [lenda]);
  s.premiar([b.id]);
  assert.equal(b.pontos, 1);
});

test('pela rede: guardar um baralho com código, abrir em outro aparelho e atualizar só com a chave', async () => {
  const pasta = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'guardados-')), 'baralhos');
  const foto = Buffer.concat([Buffer.from([0xff, 0xd8, 0xff, 0xc0, 0, 11, 8, 2, 0, 2, 0, 1, 1, 0x11, 0]), Buffer.from('foto')]);
  const hash = createHash('sha256').update(foto).digest('hex');
  let srv;
  const ligar = async () => { srv = criarServidor({ pasta: 'nao-existe', pastaGuardados: pasta }); await new Promise((ok) => srv.listen(0, ok)); return srv.address().port; };
  const pedir = async (porta, msg) => {
    const ws = new WebSocket(`ws://127.0.0.1:${porta}/ws`);
    await new Promise((ok) => ws.on('open', ok));
    const r = new Promise((ok) => ws.on('message', (d) => ok(JSON.parse(d))));
    ws.send(JSON.stringify(msg));
    const m = await r;
    ws.close();
    return m;
  };
  try {
    let porta = await ligar();
    const cartas = { perguntas: ['O que é __?'], respostas: [{ texto: 'Um pudim', imagem: hash }, 'Um vaso'] };
    const g = await pedir(porta, { t: 'guardar', ...cartas });
    assert.match(g.codigo, /^[A-Z]{8}$/);
    assert.deepEqual(g.faltam, [hash]);
    const mandar = (chave, corpo = foto) => fetch(`http://127.0.0.1:${porta}/guardados/${g.codigo}`, { method: 'POST', headers: { 'x-chave': chave }, body: corpo }).then((r) => r.status);
    assert.equal(await mandar('errada'), 409);
    assert.equal(await mandar(g.chave, Buffer.from('nada')), 415);
    assert.equal(await mandar(g.chave), 204);
    srv.encerrar();
    porta = await ligar(); // continua lá depois de reiniciar o servidor
    const b = await pedir(porta, { t: 'abrir', codigo: `${g.codigo.slice(0, 4).toLowerCase()}-${g.codigo.slice(4)}` });
    assert.deepEqual(b, { t: 'baralho', codigo: g.codigo, perguntas: ['O que é ____?'], respostas: [{ texto: 'Um pudim', imagem: hash }, { texto: 'Um vaso' }] });
    const baixar = (codigo) => fetch(`http://127.0.0.1:${porta}/guardados/${codigo}/${hash}.jpg`);
    assert.deepEqual(Buffer.from(await (await baixar(g.codigo)).arrayBuffer()), foto);
    assert.equal((await baixar('ABCDEFGH')).status, 404);
    const meu = await pedir(porta, { t: 'guardar', perguntas: ['Nova?'], respostas: [], codigo: g.codigo, chave: g.chave });
    assert.equal(meu.codigo, g.codigo);
    const alheio = await pedir(porta, { t: 'guardar', perguntas: ['Invasão?'], respostas: [], codigo: g.codigo, chave: 'outra' });
    assert.notEqual(alheio.codigo, g.codigo);
    assert.deepEqual((await pedir(porta, { t: 'abrir', codigo: g.codigo })).perguntas, ['Nova?']);
    for (const codigo of ['../../fama', 'ZZZZZZZZ', '', null]) assert.equal((await pedir(porta, { t: 'abrir', codigo })).t, 'erro');
    assert.equal((await pedir(porta, { t: 'guardar', perguntas: [], respostas: [] })).t, 'erro');
  } finally {
    srv.encerrar();
    fs.rmSync(path.dirname(pasta), { recursive: true });
  }
});
