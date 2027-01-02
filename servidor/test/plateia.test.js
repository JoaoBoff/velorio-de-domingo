import test from 'node:test';
import assert from 'node:assert/strict';
import http from 'node:http';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { WebSocket, WebSocketServer } from 'ws';
import { Sala } from '../jogo.js';
import { Plateia, maisVotado, entender, LUGARES } from '../plateia.js';
import { Twitch, limparCanal, lerLinha } from '../twitch.js';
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

test('chat: letra vota na regra, número na resposta, e conversa normal não faz nada', () => {
  assert.deepEqual(entender(' B '), { oque: 'regra', n: 1 });
  assert.deepEqual(entender('!a'), { oque: 'regra', n: 0 });
  assert.deepEqual(entender('a \u{e0000}'), { oque: 'regra', n: 0 }); // o 7TV põe isso para repetir mensagem
  assert.deepEqual(entender('3'), { oque: 'favorita', n: 2 });
  assert.deepEqual(entender('10'), { oque: 'favorita', n: 9 });
  assert.deepEqual(entender('!jogar 4821'), { oque: 'jogar', senha: '4821' });
  assert.deepEqual(entender('!JOGAR'), { oque: 'jogar', senha: null });
  for (const [t, tipo] of [['!tomate', 'tomate'], ['🍅🍅', 'tomate'], ['kkkkkkk', 'riso'], ['KEKW', 'riso'], ['buuuu', 'vaia'], ['👏👏👏', 'aplauso'], ['🌹', 'flor']]) assert.deepEqual(entender(t), { oque: 'reagir', tipo }, t);
  for (const t of ['', 'd', '0', '11', 'a carta 3', 'kk', 'tomate', '!comandos', 'x'.repeat(500), null]) assert.equal(entender(t), null, t);
});

test('o nome do canal pode vir com @, com o endereço, e nunca com outra coisa dentro', () => {
  for (const t of ['Gaules', '@gaules', 'https://www.twitch.tv/gaules?x=1', 'twitch.tv/gaules/']) assert.equal(limparCanal(t), 'gaules', t);
  for (const t of ['', 'ab', 'a b c d', 'gaules\r\nJOIN #outro', 'ação', null]) assert.equal(limparCanal(t), null, t);
  const l = lerLinha('@display-name=Ana;user-id=7 :ana!ana@ana.tmi.twitch.tv PRIVMSG #canal :oi: tudo bem?');
  assert.deepEqual([l.de, l.comando, l.texto, l.tags['user-id']], ['ana', 'PRIVMSG', 'oi: tudo bem?', '7']);
  assert.deepEqual([lerLinha('PING :tmi.twitch.tv').comando, lerLinha('PING :tmi.twitch.tv').texto], ['PING', 'tmi.twitch.tv']);
});

test('plateia: cada um tem o seu lugar, e quem sumiu dá a vez', () => {
  const p = new Plateia();
  p.ligar('canal');
  const a = p.chegar('10', 'Ana', 0);
  assert.equal(p.chegar('10', 'Ana', 5), a);
  assert.equal(new Plateia().chegar('10', 'outra').vulto, a.vulto, 'o boneco é sempre o mesmo');
  for (let i = 1; i < LUGARES; i++) p.chegar(`x${i}`, 'X', 1_000);
  assert.equal(p.chegar('cheio', 'Y', 2_000).lugar, null);
  assert.equal(p.chegar('tarde', 'Z', 21 * 60_000).lugar, 0);
  assert.equal(a.lugar, null);
  assert.equal(p.total, LUGARES + 2);
  p.assistindo = 900;
  assert.equal(p.total, 900);
  p.desligar();
  assert.deepEqual([p.total, p.sentadas.size, p.canal], [0, 0, null]);
});

test('plateia: a favorita ganha 1 ponto além do que o juiz escolheu, e o voto é secreto até lá', () => {
  const s = montar(4);
  s.plateia.ligar('canal');
  for (const n of ['a', 'b', 'c']) s.plateia.chegar(n, n);
  s.iniciar(1);
  assert.equal(s.votarFavorita('a', 0), false);
  jogarTodos(s);
  const [um, dois] = s.ordem;
  s.votarFavorita('a', 0);
  s.votarFavorita('a', 1); // trocou de ideia
  s.votarFavorita('b', 1);
  s.votarFavorita('c', 0);
  assert.equal(s.votarFavorita('c', 9), false);
  for (const e of [s.estadoPara(s.juiz), s.estadoPara()]) assert.ok(e.jogadas.every((j) => !('favorita' in j) && !('autor' in j)));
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

test('plateia: a regra votada durante a rodada é a da próxima, somando o chat e a enquete', () => {
  const s = montar(3);
  s.iniciar(1);
  assert.equal(s.plateia.urna, null, 'sem a Twitch ligada não há votação');
  s.plateia.ligar('canal');
  jogarTodos(s);
  s.escolher(s.juiz, 0);
  s.proxima(1);
  const { urna } = s.estadoPara();
  assert.equal(new Set(urna.map((r) => r.id)).size, 3);
  assert.ok(urna.every((r) => r.nome && r.texto));
  for (const n of ['a', 'b', 'c']) s.plateia.chegar(n, n);
  assert.equal(s.plateia.votarRegra('a', 0), true);
  s.plateia.votarRegra('a', 2);
  s.plateia.votarRegra('b', 1);
  s.plateia.votarRegra('c', 1);
  assert.equal(s.plateia.votarRegra('a', 7), false);
  s.plateia.urna.enquete = [0, 0, 5];
  assert.deepEqual(s.plateia.contarUrna(), [0, 2, 6]);
  jogarTodos(s);
  if (s.fase === 'julgando') s.escolher(s.juiz, 0);
  s.proxima(1);
  assert.equal(s.regra, urna[2].id);
  assert.equal(s.estadoPara(1).regraDaPlateia, true);
  assert.notDeepEqual(s.plateia.urna.opcoes, null);
});

test('plateia: cada pessoa reage uma vez de cada vez, e só com o que existe', () => {
  const p = new Plateia();
  p.chegar('a', 'a');
  assert.equal(p.reagir('a', 'pedra'), false);
  assert.equal(p.reagir('a', 'tomate', 10_000), true);
  assert.equal(p.reagir('a', 'flor', 10_500), false);
  assert.equal(p.reagir('a', 'flor', 20_000), true);
});

test('a tela de palco não mostra quem jogou cada carta nem com a regra "Sem segredo"', () => {
  const s = montar(4, 'aberta');
  s.iniciar(1);
  jogarTodos(s);
  assert.equal(s.fase, 'julgando');
  assert.ok(s.estadoPara(s.juiz).jogadas.every((j) => j.autor));
  assert.ok(s.estadoPara().jogadas.every((j) => !('autor' in j)));
});

// --- Pela rede, com uma Twitch de mentira ---

// Uma conexão em que cada espera começa onde a anterior parou.
async function cliente(porta, primeira) {
  const ws = new WebSocket(`ws://127.0.0.1:${porta}/ws`);
  const msgs = [];
  ws.on('message', (d) => msgs.push(JSON.parse(d)));
  await new Promise((r) => ws.on('open', r));
  const mandar = (m) => ws.send(JSON.stringify(m));
  mandar(primeira);
  const esperar = async (f) => { for (;;) { const i = msgs.findIndex(f); if (i >= 0) return msgs.splice(0, i + 1).at(-1); await new Promise((r) => setTimeout(r, 5)); } };
  return { ws, mandar, esperar };
}

async function falsaTwitch() {
  const f = { pedidos: [], acesso: 'a1', renova: 'r1', autorizou: false, afiliado: true, irc: null, sessoes: [] };
  const srv = http.createServer(async (req, res) => {
    let corpo = '';
    for await (const p of req) corpo += p;
    const url = new URL(req.url, 'http://x');
    const rota = `${req.method} ${url.pathname}`;
    const dados = req.headers['content-type']?.includes('json') ? JSON.parse(corpo) : Object.fromEntries(new URLSearchParams(corpo));
    f.pedidos.push([rota, dados]);
    const r = (status, o) => res.writeHead(status, { 'content-type': 'application/json' }).end(JSON.stringify(o));
    if (rota === 'POST /oauth2/device') return r(200, { device_code: 'dc', expires_in: 60, interval: 0.02, user_code: 'ABCD', verification_uri: 'https://www.twitch.tv/activate' });
    if (rota === 'POST /oauth2/token') {
      if (dados.grant_type === 'refresh_token') {
        if (dados.refresh_token !== f.renova) return r(400, { status: 400, message: 'Invalid refresh token' });
        Object.assign(f, { acesso: f.acesso + 'x', renova: f.renova + 'x' });
      } else if (!f.autorizou) return r(400, { status: 400, message: 'authorization_pending' });
      return r(200, { access_token: f.acesso, refresh_token: f.renova, expires_in: 14400 });
    }
    if (rota === 'POST /oauth2/revoke') return r(200, {});
    if (req.headers.authorization !== `Bearer ${f.acesso}` || req.headers['client-id'] !== 'jogo') return r(401, { status: 401 });
    if (rota === 'GET /helix/users') return r(200, { data: [{ id: '77', login: 'dona_da_live', display_name: 'Dona_da_Live' }] });
    if (rota === 'GET /helix/streams') return r(200, { data: [{ viewer_count: 321 }] });
    if (rota === 'POST /helix/polls') return f.afiliado ? r(200, { data: [{ id: 'enq' }] }) : r(403, {});
    return r(200, { data: [{}] });
  });
  const irc = new WebSocketServer({ noServer: true }), es = new WebSocketServer({ noServer: true });
  srv.on('upgrade', (req, s, c) => { const w = req.url === '/irc' ? irc : es; w.handleUpgrade(req, s, c, (ws) => w.emit('connection', ws)); });
  irc.on('connection', (ws) => ws.on('message', (d) => {
    const canal = String(d).match(/^JOIN #(\w+)/)?.[1];
    if (canal && canal !== 'vazio') { f.irc = ws; ws.send(`@room-id=1;slow=0 :tmi.twitch.tv ROOMSTATE #${canal}\r\n`); }
  }));
  es.on('connection', (ws) => { f.sessoes.push(ws); ws.send(JSON.stringify({ metadata: { message_type: 'session_welcome' }, payload: { session: { id: `s${f.sessoes.length}`, keepalive_timeout_seconds: 10 } } })); });
  await new Promise((r) => srv.listen(0, r));
  const b = `127.0.0.1:${srv.address().port}`;
  f.enderecos = { irc: `ws://${b}/irc`, eventsub: `ws://${b}/es`, id: `http://${b}/oauth2`, api: `http://${b}/helix` };
  f.falar = (id, nome, texto) => f.irc.send(`@display-name=${nome};user-id=${id} :${nome.toLowerCase()}!x@y PRIVMSG #canal :${texto}\r\n`);
  f.evento = (type, event) => f.sessoes.at(-1).send(JSON.stringify({ metadata: { message_type: 'notification' }, payload: { subscription: { type }, event } }));
  f.fechar = () => { for (const w of [irc, es]) { for (const c of w.clients) c.terminate(); w.close(); } srv.closeAllConnections(); srv.close(); };
  f.ate = async (c) => { while (!c()) await new Promise((r) => setTimeout(r, 5)); };
  return f;
}

async function ligar(f, opcoes = {}) {
  const srv = criarServidor({ tempoRevelar: 5, pausaRobo: 1, tempoRoleta: 0, pausaResultado: 20, pasta: 'nao-existe', twitch: new Twitch({ id: 'jogo', enderecos: f.enderecos }), ...opcoes });
  await new Promise((r) => srv.listen(0, r));
  return { srv, porta: srv.address().port, fim: () => { srv.encerrar(); f.fechar(); } };
}

test('só com o nome do canal: o chat senta na arquibancada, vota, joga tomate e sai quando desliga', { timeout: 10_000 }, async () => {
  const f = await falsaTwitch();
  const { porta, fim } = await ligar(f);
  const ana = await cliente(porta, { t: 'criar', nome: 'Ana' });
  await ana.esperar((m) => m.t === 'entrou');
  ana.mandar({ t: 'twitch', canal: 'twitch.tv/Canal' });
  assert.equal((await ana.esperar((m) => m.t === 'plateia' && m.canal)).canal, 'canal');
  f.falar('5', 'Bia', 'oi gente');
  const { gente, conta } = await ana.esperar((m) => m.t === 'plateia' && m.total === 1);
  assert.deepEqual([gente[0].slice(0, 2), conta], [[0, 'Bia'], false]);
  f.falar('5', 'Bia', '!tomate');
  assert.deepEqual((await ana.esperar((m) => m.t === 'reacoes')).lista, [[0, 'tomate', 1]]);
  ana.mandar({ t: 'robo' }); ana.mandar({ t: 'robo' }); ana.mandar({ t: 'iniciar' });
  const e = await ana.esperar((m) => m.t === 'estado' && m.fase !== 'lobby');
  assert.equal(e.urna.length, 3);
  f.falar('5', 'Bia', 'b');
  assert.deepEqual((await ana.esperar((m) => m.t === 'urna' && m.votos[1])).votos, [0, 1, 0]);
  ana.mandar({ t: 'twitch', sair: true });
  assert.equal((await ana.esperar((m) => m.t === 'plateia' && !m.canal)).total, 0);
  fim();
});

test('canal que não existe avisa quem criou a sala, e só essa pessoa liga a Twitch', { timeout: 15_000 }, async () => {
  const f = await falsaTwitch();
  const { porta, fim } = await ligar(f);
  const ana = await cliente(porta, { t: 'criar', nome: 'Ana' });
  const { codigo } = await ana.esperar((m) => m.t === 'entrou');
  const bia = await cliente(porta, { t: 'entrar', nome: 'Bia', codigo });
  bia.mandar({ t: 'twitch', canal: 'canal' });
  assert.match((await bia.esperar((m) => m.t === 'erro')).msg, /criou a sala/);
  ana.mandar({ t: 'twitch', canal: 'vazio' });
  assert.match((await ana.esperar((m) => m.t === 'erro')).msg, /Não achei o canal vazio/);
  fim();
});

test('com a conta: login pelo código, chat, avisos, enquete, login vencido e volta pela chave', { timeout: 10_000 }, async () => {
  const f = await falsaTwitch();
  const pasta = fs.mkdtempSync(path.join(os.tmpdir(), 'twitch-'));
  const { porta, fim } = await ligar(f, { twitch: new Twitch({ id: 'jogo', pasta, enderecos: f.enderecos }) });
  const ana = await cliente(porta, { t: 'criar', nome: 'Ana' });
  assert.equal((await ana.esperar((m) => m.t === 'entrou')).conta, true);
  ana.mandar({ t: 'twitch', entrar: true });
  const passo = await ana.esperar((m) => m.t === 'twitch' && m.codigo);
  assert.deepEqual([passo.codigo, passo.url], ['ABCD', 'https://www.twitch.tv/activate']);
  f.autorizou = true;
  const { chave } = await ana.esperar((m) => m.t === 'twitch' && m.chave);
  const p = await ana.esperar((m) => m.t === 'plateia' && m.canal && m.total === 321);
  assert.deepEqual([p.canal, p.nome, p.conta], ['dona_da_live', 'Dona_da_Live', true]);
  const guardado = fs.readdirSync(pasta);
  assert.equal(guardado.length, 1);
  assert.ok(!guardado[0].includes(chave));

  f.acesso = 'trocou'; // o login venceu no meio: renova sozinho
  ana.mandar({ t: 'twitch', enquete: true });
  ana.mandar({ t: 'robo' }); ana.mandar({ t: 'robo' }); ana.mandar({ t: 'iniciar' });
  await f.ate(() => f.pedidos.some(([r, d]) => r === 'POST /helix/chat/messages' && /próxima regra/.test(d.message)));
  await f.ate(() => f.pedidos.some(([r, d]) => r === 'POST /helix/polls' && d.choices.length === 3));
  await new Promise((r) => setTimeout(r, 30));
  f.evento('channel.chat.message', { chatter_user_id: '9', chatter_user_name: 'Caio', message: { text: 'a' } });
  f.evento('channel.poll.progress', { id: 'enq', choices: [{ votes: 4 }, { votes: 0 }, { votes: 1 }] });
  assert.deepEqual((await ana.esperar((m) => m.t === 'urna' && m.votos[0] === 5)).votos, [5, 0, 1]);

  ana.mandar({ t: 'twitch', sair: true });
  await ana.esperar((m) => m.t === 'plateia' && !m.canal);
  await new Promise((r) => setTimeout(r, 1_500));
  ana.mandar({ t: 'twitch', chave });
  await ana.esperar((m) => m.t === 'plateia' && m.canal === 'dona_da_live');
  ana.mandar({ t: 'twitch', sair: true, chave });
  await f.ate(() => fs.readdirSync(pasta).length === 0 && f.pedidos.some(([r]) => r === 'POST /oauth2/revoke'));
  fim();
});

test('entrar pela live: a senha no chat põe na fila, quem criou a sala chama e a pessoa senta', { timeout: 10_000 }, async () => {
  const f = await falsaTwitch();
  const { porta, fim } = await ligar(f, { tempoSubir: 150 });
  const ana = await cliente(porta, { t: 'criar', nome: 'Ana' });
  await ana.esperar((m) => m.t === 'entrou');
  const cedo = await cliente(porta, { t: 'fila', canal: 'canal' });
  assert.match((await cedo.esperar((m) => m.t === 'erro')).msg, /velório aberto/);
  ana.mandar({ t: 'twitch', canal: 'canal' });
  await ana.esperar((m) => m.t === 'plateia' && m.canal);

  const bia = await cliente(porta, { t: 'fila', canal: '@Canal' });
  const caio = await cliente(porta, { t: 'fila', canal: 'canal' });
  const senhas = [(await bia.esperar((m) => m.senha)).senha, (await caio.esperar((m) => m.senha)).senha];
  f.falar('5', 'Bia', `!jogar ${senhas[0]}`);
  assert.equal((await bia.esperar((m) => m.t === 'fila' && m.posicao)).posicao, 1);
  f.falar('6', 'Caio', `!jogar ${senhas[1]}`);
  assert.equal((await caio.esperar((m) => m.t === 'fila' && m.posicao)).posicao, 2);
  const { fila } = await ana.esperar((m) => m.t === 'plateia' && m.fila.length === 2);
  assert.deepEqual(fila, [['5', 'Bia'], ['6', 'Caio']]);

  ana.mandar({ t: 'chamar', id: '5' });
  const { token, codigo } = await bia.esperar((m) => m.t === 'subiu');
  assert.equal((await caio.esperar((m) => m.posicao === 1)).posicao, 1);
  bia.mandar({ t: 'voltar', codigo, token });
  await bia.esperar((m) => m.t === 'entrou');
  const e = await ana.esperar((m) => m.t === 'estado' && m.jogadores[1]?.online);
  assert.deepEqual([e.jogadores[1].nome, e.jogadores[1].subindo], ['Bia', false]);
  // Quem é chamado e não aparece perde o lugar; quem apareceu fica.
  ana.mandar({ t: 'chamar', id: '6' });
  await ana.esperar((m) => m.t === 'estado' && m.jogadores.length === 3);
  await ana.esperar((m) => m.t === 'estado' && m.jogadores.length === 2 && m.jogadores[1].online);
  fim();
});

test('a tela de palco vê a mesa toda e nenhuma mão', { timeout: 5_000 }, async () => {
  const srv = criarServidor({ tempoRevelar: 5, pasta: 'nao-existe', tempoRoleta: 0 });
  await new Promise((r) => srv.listen(0, r));
  const porta = srv.address().port;
  const ana = await cliente(porta, { t: 'criar', nome: 'Ana' });
  const { codigo } = await ana.esperar((m) => m.t === 'entrou');
  const r = await fetch(`http://127.0.0.1:${porta}/tv/${codigo.toLowerCase()}`, { redirect: 'manual' });
  assert.equal(r.status, 302);
  assert.equal(r.headers.get('location'), `/?palco=${codigo}`);
  const tv = await cliente(porta, { t: 'telao', codigo });
  await tv.esperar((m) => m.t === 'telao');
  tv.mandar({ t: 'iniciar' }); // a tela de palco não manda em nada
  ana.mandar({ t: 'robo' }); ana.mandar({ t: 'robo' }); ana.mandar({ t: 'iniciar' });
  const minha = await ana.esperar((m) => m.t === 'estado' && m.fase !== 'lobby');
  const dela = await tv.esperar((m) => m.t === 'estado' && m.fase !== 'lobby');
  assert.equal(minha.mao.length, 7);
  assert.deepEqual(dela.mao, []);
  assert.equal(dela.eu, 0);
  assert.equal(dela.jogadores.length, 3);
  const nada = await cliente(porta, { t: 'telao', codigo: 'ZZZZ' });
  await nada.esperar((m) => m.t === 'expirou');
  srv.encerrar();
});
