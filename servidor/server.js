import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { createHash, randomInt } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';
import { Sala, ErroDeJogo, limparPerguntas, limparRespostas } from './jogo.js';
import { Guardados } from './guardados.js';
import { Fama } from './fama.js';
import { BARALHOS } from './baralhos.js';
import { LUGARES, entender } from './plateia.js';
import { Twitch, limparCanal } from './twitch.js';
import { criarVoz } from './voz.js';
import { criarPorteiro } from './convite.js';

const AQUI = path.dirname(fileURLToPath(import.meta.url));
const TIPOS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png', '.svg': 'image/svg+xml', '.webp': 'image/webp', '.woff2': 'font/woff2', '.ogg': 'audio/ogg' };
export const COMPRIMIDOS = ['.png', '.scn', '.webp', '.woff2', '.ogg', '.br']; // não ganham nada com outra compressão
const LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
const MAX_SALAS = 300;
const MAX_IMAGEM = 150 * 1024;
const MAX_LADO = 1024;
const MAX_TELOES = 4; // telas de palco abertas por sala
const MAX_MEMORIA_IMAGENS = 256 * 1024 * 1024;

// Lê largura e altura do cabeçalho do JPEG. Devolve null se não for um JPEG.
function medirJpeg(b) {
  if (b.length < 4 || b[0] !== 0xff || b[1] !== 0xd8) return null;
  for (let i = 2; i + 9 <= b.length && b[i] === 0xff;) {
    const m = b[i + 1];
    if (m >= 0xc0 && m <= 0xcf && ![0xc4, 0xc8, 0xcc].includes(m)) return { altura: b.readUInt16BE(i + 5), largura: b.readUInt16BE(i + 7) };
    i += 2 + b.readUInt16BE(i + 2);
  }
  return null;
}

// Os arquivos ficam em memória, já comprimidos: o wasm cai de ~32 MB para menos de 10.
// Na imagem do Docker eles já vêm em .br (comprimir.js); fora dela, o servidor faz o gzip ao ligar.
function carregarArquivos(pasta) {
  const mapa = new Map();
  if (!fs.existsSync(pasta)) return mapa;
  for (const local of fs.readdirSync(pasta, { recursive: true })) {
    const nome = local.split(path.sep).join('/');
    const ext = path.extname(nome);
    if (nome.endsWith('.import') || ext === '.br' || !fs.statSync(path.join(pasta, nome)).isFile()) continue;
    const corpo = fs.readFileSync(path.join(pasta, nome));
    const br = path.join(pasta, nome + '.br');
    const pronto = fs.existsSync(br) ? fs.readFileSync(br) : null;
    mapa.set('/' + nome, {
      corpo,
      br: pronto,
      gzip: pronto || COMPRIMIDOS.includes(ext) ? null : zlib.gzipSync(corpo, { level: 6 }),
      tipo: TIPOS[ext] ?? 'application/octet-stream',
      etag: `"${createHash('sha256').update(corpo).digest('hex').slice(0, 20)}"`,
    });
  }
  return mapa;
}

export function criarServidor({ tolerancia = 30_000, pausaResultado = 12_000, vidaSalaVazia = 300_000, tempoJogada, tempoRoleta, tempoRevelar, pausaRobo, folga = 1_000, tempoSubir = 120_000, twitch = new Twitch(), pasta = path.join(AQUI, 'public'), arquivoFama = null, pastaGuardados = null, convite } = {}) {
  const porteiro = criarPorteiro(convite);
  const guardados = new Guardados(pastaGuardados);
  const fama = new Fama(arquivoFama);
  const arquivos = carregarArquivos(pasta);
  const salas = new Map();

  const memoriaImagens = () => {
    let total = 0;
    for (const s of salas.values()) for (const b of s.imagens.values()) total += b.length;
    return total;
  };

  // O cliente manda o JPEG já reduzido; o nome da imagem é o hash do conteúdo.
  // `dono` confere quem manda, antes e depois de o corpo chegar, e devolve como guardar (ou null).
  function receberImagem(req, res, dono) {
    const responder = (status, msg) => { if (!res.headersSent) res.writeHead(status, { 'content-type': 'text/plain; charset=utf-8' }).end(msg); };
    if (!dono()) { req.resume(); return responder(403, 'Essa imagem não pode entrar.'); }
    const partes = [];
    let tamanho = 0;
    req.on('error', () => {});
    req.on('data', (d) => {
      tamanho += d.length;
      if (tamanho <= MAX_IMAGEM) partes.push(d);
      else { responder(413, 'Imagem grande demais.'); req.destroy(); }
    });
    req.on('end', () => {
      const corpo = Buffer.concat(partes);
      const m = medirJpeg(corpo);
      if (!m || !m.largura || !m.altura || m.largura > MAX_LADO || m.altura > MAX_LADO) return responder(415, 'Isso não é uma imagem que eu aceito.');
      try {
        const guardar = dono();
        if (!guardar) return responder(403, 'Essa imagem não pode entrar.');
        guardar(corpo);
        responder(204);
      } catch (e) {
        if (!(e instanceof ErroDeJogo)) console.error(e);
        responder(e instanceof ErroDeJogo ? 409 : 500, e instanceof ErroDeJogo ? e.message : 'Deu ruim no servidor.');
      }
    });
  }

  const imagemDaSala = (req) => () => {
    const sala = salas.get(req.headers['x-sala']);
    const jogador = sala?.jogadores.find((j) => j.token === req.headers['x-token']);
    return jogador && ((corpo) => {
      if (memoriaImagens() + corpo.length > MAX_MEMORIA_IMAGENS) throw new ErroDeJogo('O servidor está cheio de imagens.');
      sala.guardarImagem(jogador.id, createHash('sha256').update(corpo).digest('hex'), corpo);
    });
  };

  const servidor = http.createServer((req, res) => {
    const rota = req.url.split('?')[0];
    if (rota === '/saude') return res.writeHead(200, { 'content-type': 'text/plain' }).end('ok');
    if (porteiro?.barrar(req, res)) return;
    if (rota === '/imagens' && req.method === 'POST') return receberImagem(req, res, imagemDaSala(req));
    const [, baralho, foto] = rota.match(/^\/guardados\/([A-Z]{8})(?:\/([0-9a-f]{64})\.jpg)?$/) ?? [];
    if (baralho && !foto && req.method === 'POST') return receberImagem(req, res, () => (corpo) => guardados.guardarImagem(baralho, req.headers['x-chave'], corpo));
    const [, codigo, hash] = rota.match(/^\/imagens\/([A-Z]{4})\/([0-9a-f]{64})\.jpg$/) ?? [];
    const imagem = foto ? guardados.imagem(baralho, foto) : salas.get(codigo)?.imagens.get(hash);
    if (imagem && req.method === 'GET') {
      return res.writeHead(200, { 'content-type': 'image/jpeg', 'content-length': imagem.length, 'cache-control': 'private, max-age=86400, immutable', 'x-content-type-options': 'nosniff' }).end(imagem);
    }
    // Endereço curto da tela de palco, para digitar na TV.
    const [, tv] = rota.match(/^\/tv\/([A-Za-z]{4})\/?$/) ?? [];
    if (tv) return res.writeHead(302, { location: `/?palco=${tv.toUpperCase()}` }).end();
    const a = arquivos.get(rota === '/' ? '/index.html' : rota);
    if (!a || !['GET', 'HEAD'].includes(req.method)) return res.writeHead(404, { 'content-type': 'text/plain; charset=utf-8' }).end('Não achei.');
    const cab = { 'content-type': a.tipo, etag: a.etag, 'cache-control': 'private, no-cache', vary: 'accept-encoding', 'x-content-type-options': 'nosniff' };
    // Quem fica na frente do servidor pode marcar a etiqueta como fraca (W/).
    if (req.headers['if-none-match']?.replace(/^W\//, '') === a.etag) return res.writeHead(304, cab).end();
    let corpo = a.corpo;
    const aceita = req.headers['accept-encoding'] ?? '';
    if (a.br && /\bbr\b/.test(aceita)) { corpo = a.br; cab['content-encoding'] = 'br'; }
    else if (a.gzip && /\bgzip\b/.test(aceita)) { corpo = a.gzip; cab['content-encoding'] = 'gzip'; }
    cab['content-length'] = corpo.length;
    res.writeHead(200, cab).end(req.method === 'HEAD' ? undefined : corpo);
  });

  const wss = new WebSocketServer({ noServer: true, maxPayload: 512 * 1024 });
  const voz = criarVoz({
    achar: (codigo, token) => {
      const sala = salas.get(codigo);
      const j = sala?.jogadores.find((x) => x.token === token);
      return j ? { sala, id: j.id } : null;
    },
    mudou: (sala) => contarVozes(sala),
  });
  servidor.on('upgrade', (req, socket, cabeca) => {
    const qual = { '/ws': wss, '/voz': voz }[req.url.split('?')[0]];
    if (!qual || (porteiro && !porteiro.conhece(req))) return socket.destroy();
    qual.handleUpgrade(req, socket, cabeca, (ws) => qual.emit('connection', ws, req));
  });
  const enviar = (ws, msg) => { if (ws.readyState === 1) ws.send(JSON.stringify(msg)); };

  function difundir(sala) {
    // Com a tela de palco aberta, o som sai dela e os celulares da mesa ficam quietos.
    const telao = sala.teloes.size > 0;
    for (const [id, ws] of sala.conexoes) if (sala.achar(id)) enviar(ws, { ...sala.estadoPara(id), telao });
    for (const ws of sala.teloes) enviar(ws, sala.estadoPara());
    avisarLive(sala);
    clearTimeout(sala.relogio);
    if (sala.fase !== 'resultado') sala.fimDaPausa = 0;
    if (sala.fase === 'resultado') {
      sala.fimDaPausa ||= Date.now() + pausaResultado;
      sala.relogio = setTimeout(() => { sala.proxima(); difundir(sala); }, Math.max(0, sala.fimDaPausa - Date.now())).unref();
    } else if (sala.emRodada() && sala.conexoes.size) {
      // A folga deixa chegar a jogada que o cliente manda quando o relógio dele zera.
      sala.relogio = setTimeout(() => { sala.esgotar(); difundir(sala); }, Math.max(0, sala.prazo + (sala.fase === 'revelando' ? 0 : folga) - Date.now())).unref();
    }
    chamarRobo(sala);
    clearTimeout(sala.faxina);
    if (!sala.conexoes.size) sala.faxina = setTimeout(() => { clearTimeout(sala.relogio); clearTimeout(sala.robo); salas.delete(sala.codigo); desligarLive(sala); for (const ws of sala.teloes) { ws.telao = null; enviar(ws, { t: 'expirou' }); } }, vidaSalaVazia).unref();
  }

  // --- Plateia: quem assiste à live na Twitch ---

  const paraMesa = (sala, msg) => { for (const ws of [...sala.conexoes.values(), ...sala.teloes]) enviar(ws, msg); };

  const arquibancada = (sala) => ({
    t: 'plateia', canal: sala.plateia.canal, nome: sala.live?.nome ?? '', conta: !!sala.live?.conta, enquete: !!sala.enquete, total: sala.plateia.total,
    gente: [...sala.plateia.sentadas.values()].map((p) => [p.lugar, p.nome, p.vulto, p.roupa]),
    fila: sala.plateia.fila().slice(0, 50).map((p) => [p.id, p.nome]),
  });
  const urna = (sala) => ({ t: 'urna', votos: sala.plateia.contarUrna(), favoritas: sala.plateia.favoritas.size });

  // Com muita gente chegando, votando e vaiando, a mesa recebe um resumo de cada vez.
  function resumir(sala, oque, espera, fazer) {
    sala.resumos[oque] ??= setTimeout(() => { sala.resumos[oque] = null; if (salas.has(sala.codigo)) fazer(); }, espera).unref();
  }
  const contarGente = (sala) => resumir(sala, 'gente', 400, () => paraMesa(sala, arquibancada(sala)));
  const contarVotos = (sala) => resumir(sala, 'votos', 250, () => paraMesa(sala, urna(sala)));
  const contarVozes = (sala) => resumir(sala, 'vozes', 60, () => paraMesa(sala, vozes(sala)));
  const vozes = (sala) => ({ t: 'vozes', abertas: [...sala.vozes].filter(([, v]) => v.aberto).map(([id]) => id) });

  // Em quem o tomate e a flor caem: quem venceu, quem julga, ou alguém da mesa.
  function alvo(sala) {
    if (sala.vencedores.length) return sala.vencedores[randomInt(sala.vencedores.length)];
    if (['revelando', 'julgando'].includes(sala.fase)) return sala.juiz;
    return sala.jogadores[randomInt(sala.jogadores.length)]?.id ?? null;
  }

  function lerChat(sala, { id, nome, texto }) {
    const antes = sala.plateia.pessoas.size;
    const p = sala.plateia.chegar(id, nome);
    if (sala.plateia.pessoas.size !== antes) contarGente(sala);
    const m = entender(texto);
    if (m?.oque === 'regra' && sala.plateia.votarRegra(id, m.n)) contarVotos(sala);
    else if (m?.oque === 'favorita' && sala.votarFavorita(id, m.n)) contarVotos(sala);
    else if (m?.oque === 'reagir' && sala.plateia.reagir(id, m.tipo)) {
      sala.reacoes.push([p.lugar ?? -1, m.tipo, alvo(sala)]);
      resumir(sala, 'reacoes', 200, () => {
        // A mesa 3D não aguenta 500 tomates: passa uma amostra.
        const lista = sala.reacoes.splice(0);
        while (lista.length > 24) lista.splice(randomInt(lista.length), 1);
        paraMesa(sala, { t: 'reacoes', lista });
      });
    } else if (m?.oque === 'jogar') {
      const ws = sala.senhas.get(m.senha);
      if (!ws) {
        if (Date.now() - (sala.explicou ?? 0) < 20_000) return;
        sala.explicou = Date.now();
        return sala.live.avisar('Para jogar a próxima partida: abre o jogo, aperta "Entrar pela live" e digita aqui o !jogar com o número que aparecer.');
      }
      sala.senhas.delete(m.senha);
      ws.pessoa = p;
      p.ws = ws;
      sala.pedirParaJogar(p);
      contarGente(sala);
      posicoes(sala);
    }
  }

  function posicoes(sala) { sala.plateia.fila().forEach((p, i) => enviar(p.ws, { t: 'fila', canal: sala.live.nome, posicao: i + 1 })); }

  // Uma vez por votação, o chat fica sabendo em que votar. Só com a conta de quem faz a live dá para escrever lá.
  function avisarLive(sala) {
    const { live, plateia } = sala;
    if (!live) return;
    if (plateia.urna && sala.avisada !== plateia.urna) {
      sala.avisada = plateia.urna;
      const nomes = plateia.regrasDaUrna().map((r) => r.nome);
      live.avisar(`Qual vai ser a próxima regra? ${nomes.map((n, i) => `${'ABC'[i]}) ${n}`).join('  ')}  Digita só a letra.`);
      if (sala.enquete) live.abrirEnquete('Qual vai ser a próxima regra?', nomes);
      contarVotos(sala);
    }
    if (['julgando', 'votando'].includes(sala.fase) && sala.ordem.length > 1 && sala.pediu !== sala.rodada) {
      sala.pediu = sala.rodada;
      live.avisar(`Qual resposta é a melhor? Digita o número, de 1 a ${sala.ordem.length}. A favorita de vocês ganha 1 ponto.`);
    }
    if (sala.fase === 'fim') live.fecharEnquete();
  }

  function ligarLive(sala, live) {
    desligarLive(sala);
    sala.live = live;
    live.on('pronto', () => {
      sala.plateia.ligar(live.canal);
      sala.plateia.assistindo = live.assistindo ?? 0;
      if (sala.emRodada() || sala.fase === 'resultado') sala.plateia.abrirUrna(sala.config.roleta, sala.regra);
      contarGente(sala);
      difundir(sala);
    });
    live.on('mensagem', (m) => { if (sala.plateia.canal && m.texto) lerChat(sala, m); });
    live.on('enquete', (votos) => { if (sala.plateia.urna) { sala.plateia.urna.enquete = votos; contarVotos(sala); } });
    live.on('assistindo', (n) => { live.assistindo = n; if (sala.plateia.canal) { sala.plateia.assistindo = n; contarGente(sala); } });
    live.on('caiu', (motivo) => {
      if (sala.live !== live) return;
      desligarLive(sala);
      enviar(sala.conexoes.get(sala.dono) ?? {}, { t: 'erro', msg: motivo });
      difundir(sala);
    });
  }

  function desligarLive(sala) {
    const { live } = sala;
    sala.live = null;
    live?.fechar();
    for (const ws of [...sala.senhas.values(), ...sala.plateia.fila().map((p) => p.ws)]) { sairDaFila(ws); enviar(ws, { t: 'fila', acabou: true }); }
    sala.plateia.desligar();
    contarGente(sala);
  }

  function mudarLive(ws, sala, m) {
    if (ws.id !== sala.dono) throw new ErroDeJogo('Só quem criou a sala liga a Twitch.');
    if (typeof m.enquete === 'boolean') {
      sala.enquete = m.enquete;
      if (!m.enquete) sala.live?.fecharEnquete();
      return contarGente(sala);
    }
    if (m.sair) {
      if (m.chave) twitch.esquecer(m.chave);
      sala.entrando = null;
      desligarLive(sala);
      return difundir(sala);
    }
    if (Date.now() - (ws.ligou ?? 0) < 1_500) throw new ErroDeJogo('Calma. Espera um pouco para tentar de novo.');
    ws.ligou = Date.now();
    if (m.chave) return ligarLive(sala, twitch.ligarConta(m.chave));
    if (!m.entrar) return ligarLive(sala, twitch.ligarCanal(m.canal));
    const vez = sala.entrando = {};
    const dela = () => sala.entrando === vez && salas.has(sala.codigo);
    twitch.entrar((c) => enviar(ws, { t: 'twitch', ...c }), () => !dela()).then((login) => {
      if (!login || !dela()) return;
      enviar(ws, { t: 'twitch', chave: login.chave });
      ligarLive(sala, twitch.ligarConta(login.chave));
    }).catch((e) => {
      if (!(e instanceof ErroDeJogo)) console.error(e.message);
      enviar(ws, { t: 'twitch', erro: e instanceof ErroDeJogo ? e.message : 'A Twitch não respondeu. Tenta de novo.' });
    });
  }

  // Quem assiste abre o jogo, diz o canal e recebe uma senha. Ao digitar a senha no chat, prova que é ele.
  function entrarNaFila(ws, m) {
    sairDaFila(ws);
    const canal = limparCanal(m.canal);
    const sala = [...salas.values()].find((s) => s.plateia.canal && s.plateia.canal === canal);
    if (!sala) throw new ErroDeJogo('Esse canal não está com um velório aberto agora.');
    if (sala.senhas.size >= 2_000) throw new ErroDeJogo('Tem gente demais querendo jogar. Tenta daqui a pouco.');
    let senha;
    do senha = String(randomInt(1_000, 10_000)); while (sala.senhas.has(senha));
    sala.senhas.set(senha, ws);
    Object.assign(ws, { naFila: sala, senha });
    enviar(ws, { t: 'fila', canal: sala.live.nome, senha });
  }

  function sairDaFila(ws) {
    const { naFila: sala, senha, pessoa } = ws;
    if (!sala) return;
    Object.assign(ws, { naFila: null, senha: null, pessoa: null });
    if (sala.senhas.get(senha) === ws) sala.senhas.delete(senha);
    if (pessoa?.ws !== ws) return;
    Object.assign(pessoa, { ws: null, quer: 0 });
    if (salas.has(sala.codigo)) { contarGente(sala); posicoes(sala); }
  }

  // Quem estava na fila abre a mesa com o lugar já garantido.
  function subirAoPalco(sala, dono, quem) {
    const pessoa = sala.plateia.pessoas.get(String(quem));
    const ws = pessoa?.ws;
    const j = sala.chamar(dono, pessoa);
    enviar(ws, { t: 'subiu', codigo: sala.codigo, token: j.token });
    sairDaFila(ws);
    setTimeout(() => {
      if (!j.subindo || !salas.has(sala.codigo) || !sala.achar(j.id)) return;
      sala.sair(j.id);
      difundir(sala);
    }, tempoSubir).unref();
  }

  // --- Tela de palco: a mesa 3D para a TV ou para a live. Só olha. ---

  function abrirTelao(ws, m) {
    const sala = salas.get(String(m.codigo ?? '').trim().toUpperCase());
    if (!sala) return enviar(ws, { t: 'expirou' });
    if (sala.teloes.size >= MAX_TELOES && !sala.teloes.has(ws)) throw new ErroDeJogo('Essa sala já tem telas de palco demais.');
    ws.telao = sala;
    sala.teloes.add(ws);
    enviar(ws, { t: 'telao', codigo: sala.codigo });
    enviar(ws, arquibancada(sala));
    enviar(ws, vozes(sala));
    difundir(sala);
    enviar(ws, urna(sala));
  }

  // Um robô age por vez. Quem mexe na sala no meio da espera não faz o robô recomeçar a contar.
  function chamarRobo(sala) {
    const vez = `${sala.rodada} ${sala.fase}`;
    if (sala.robo && sala.vezDoRobo === vez) return;
    clearTimeout(sala.robo);
    sala.robo = null;
    if (!sala.conexoes.size || !sala.roboDaVez()) return;
    sala.vezDoRobo = vez;
    sala.robo = setTimeout(() => {
      sala.robo = null;
      const j = sala.conexoes.size && sala.roboDaVez();
      if (!j) return;
      sala.escolherPor(j);
      difundir(sala);
    }, pausaRobo ?? sala.pausaDoRobo()).unref();
  }

  function novaSala() {
    if (salas.size >= MAX_SALAS) throw new ErroDeJogo('O servidor está lotado. Tenta daqui a pouco.');
    let codigo;
    do codigo = Array.from({ length: 4 }, () => LETRAS[randomInt(LETRAS.length)]).join(''); while (salas.has(codigo));
    const sala = new Sala(codigo, BARALHOS, fama);
    sala.conexoes = new Map();
    sala.live = null; // a ligação com a Twitch
    sala.senhas = new Map(); // de quem quer jogar e ainda não escreveu no chat -> conexão
    sala.vozes = new Map(); // id de quem está na voz -> { ws, aberto }
    sala.teloes = new Set();
    sala.reacoes = [];
    sala.resumos = {};
    if (tempoJogada !== undefined) sala.tempoJogada = tempoJogada;
    if (tempoRoleta !== undefined) sala.tempoRoleta = tempoRoleta;
    if (tempoRevelar !== undefined) sala.tempoRevelar = tempoRevelar;
    salas.set(codigo, sala);
    return sala;
  }

  function soltar(ws, saiu) {
    const { sala, id } = ws;
    if (!sala) return;
    ws.sala = null;
    if (sala.conexoes.get(id) !== ws) return; // já reconectou por outra aba
    sala.conexoes.delete(id);
    if (saiu) { sala.sair(id); sala.vozes.get(id)?.ws.close(4001, 'saiu'); }
    else {
      sala.desconectar(id);
      setTimeout(() => { if (salas.has(sala.codigo) && !sala.conexoes.has(id)) { sala.desistirDeEsperar(id); difundir(sala); } }, tolerancia).unref();
    }
    difundir(sala);
  }

  function prender(ws, sala, jogador) {
    const antiga = sala.conexoes.get(jogador.id);
    ws.sala = sala;
    ws.id = jogador.id;
    sala.conexoes.set(jogador.id, ws);
    if (antiga && antiga !== ws) { antiga.sala = null; antiga.close(4000, 'aberto em outra aba'); }
    enviar(ws, { t: 'entrou', codigo: sala.codigo, token: jogador.token, conta: !!twitch.id });
    enviar(ws, arquibancada(sala));
    enviar(ws, vozes(sala));
    if (sala.plateia.urna) enviar(ws, urna(sala));
  }

  function tratar(ws, m) {
    if (m.t === 'guardar') {
      if (Date.now() - (ws.guardou ?? 0) < 2_000) throw new ErroDeJogo('Calma. Espera um pouco para guardar de novo.');
      ws.guardou = Date.now();
      return enviar(ws, { t: 'guardado', ...guardados.guardar({ perguntas: limparPerguntas(m.perguntas), respostas: limparRespostas(m.respostas) }, String(m.codigo ?? ''), m.chave) });
    }
    if (m.t === 'abrir') return enviar(ws, { t: 'baralho', ...guardados.abrir(String(m.codigo ?? '').toUpperCase().replace(/[^A-Z]/g, '')) });
    if (ws.telao) return;
    if (m.t === 'telao' && !ws.sala) return abrirTelao(ws, m);
    if (m.t === 'fila' && !ws.sala) return m.sair ? sairDaFila(ws) : entrarNaFila(ws, m);
    if (m.t === 'criar' || m.t === 'entrar' || m.t === 'voltar') {
      if (ws.sala) soltar(ws, true);
      sairDaFila(ws);
      const codigo = String(m.codigo ?? '').trim().toUpperCase();
      let sala, jogador;
      if (m.t === 'criar') {
        sala = novaSala();
        try { jogador = sala.entrar(m.nome, m.figura); } catch (e) { salas.delete(sala.codigo); throw e; }
      } else {
        sala = salas.get(codigo);
        jogador = m.t === 'voltar' ? sala?.voltar(m.token) : sala?.entrar(m.nome, m.figura);
        if (!jogador) {
          if (m.t === 'voltar') return enviar(ws, { t: 'expirou' });
          throw new ErroDeJogo('Não achei essa sala. Confere o código.');
        }
      }
      prender(ws, sala, jogador);
      return difundir(sala);
    }
    const { sala, id } = ws;
    if (!sala) return;
    switch (m.t) {
      case 'cartas': {
        sala.definirCartas(id, m.perguntas, m.respostas);
        const ids = sala.imagensQueFaltam(sala.achar(id));
        if (ids.length) enviar(ws, { t: 'faltam', ids });
        break;
      }
      case 'config':
        sala.configurar(id, m);
        break;
      case 'oficina': {
        sala.porOficina(id, m);
        const ids = sala.imagensQueFaltam(sala.achar(id));
        if (ids.length) enviar(ws, { t: 'faltam', ids });
        break;
      }
      case 'twitch': return mudarLive(ws, sala, m);
      case 'gesto':
        if (sala.fazerGesto(id, m.n)) paraMesa(sala, { t: 'gesto', de: id, n: m.n });
        return;
      case 'apontar': {
        const onde = sala.apontar(id, m);
        if (onde) paraMesa(sala, { t: 'apontar', de: id, ...onde });
        return;
      }
      case 'figura': sala.trocarFigura(id, m.qual); break;
      case 'robo': if (m.tirar) sala.tirarRobo(id); else sala.porRobo(id); break;
      case 'chamar': subirAoPalco(sala, id, m.id); break;
      case 'iniciar': sala.iniciar(id); break;
      case 'jogar': sala.jogar(id, m.ids); break;
      case 'trocar': sala.trocarMao(id, m.ids); break;
      case 'passar': sala.passar(id, m.id); break;
      case 'votar': sala.votar(id, m.indice); break;
      case 'mostrar': sala.mostrarProxima(id); break;
      case 'sino': {
        const para = sala.tocarSino(id);
        if (!para.length) return;
        paraMesa(sala, { t: 'sino', de: id, para });
        break;
      }
      case 'escolher': sala.escolher(id, m.indice); break;
      case 'proxima': sala.proxima(id); break;
      case 'denovo': sala.denovo(id); break;
      case 'sair': return soltar(ws, true);
      default: return;
    }
    difundir(sala);
  }

  wss.on('connection', (ws) => {
    ws.vivo = true;
    ws.fichas = 30;
    ws.on('pong', () => { ws.vivo = true; });
    ws.on('error', () => {});
    ws.on('close', () => { soltar(ws, false); sairDaFila(ws);
      if (ws.telao?.teloes.delete(ws) && salas.has(ws.telao.codigo)) difundir(ws.telao);
    });
    ws.on('message', (dados) => {
      if (--ws.fichas < 0) return ws.close(1008, 'devagar');
      let m;
      try { m = JSON.parse(dados); } catch { return; }
      if (!m || typeof m !== 'object') return;
      try { tratar(ws, m); } catch (e) {
        if (!(e instanceof ErroDeJogo)) console.error(e);
        enviar(ws, { t: 'erro', msg: e instanceof ErroDeJogo ? e.message : 'Deu ruim no servidor.' });
      }
    });
  });

  const fichas = setInterval(() => { for (const ws of wss.clients) ws.fichas = Math.min(30, ws.fichas + 10); }, 1000);
  const batida = setInterval(() => {
    for (const ws of wss.clients) {
      if (!ws.vivo) { ws.terminate(); continue; }
      ws.vivo = false;
      ws.ping();
    }
  }, 25_000);
  servidor.on('close', () => {
    clearInterval(fichas); clearInterval(batida);
    fama.gravar();
    for (const s of salas.values()) { clearTimeout(s.relogio); clearTimeout(s.robo); clearTimeout(s.faxina); s.live?.fechar(); }
  });
  servidor.encerrar = () => { for (const w of [wss, voz]) { for (const ws of w.clients) ws.terminate(); w.close(); } for (const sala of salas.values()) sala.live?.fechar(); servidor.close(); fama.gravar(); };
  return servidor;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const porta = Number(process.env.PORT) || 3000;
  const dados = process.env.DADOS || path.join(AQUI, 'dados');
  const s = criarServidor({ convite: process.env.CONVITE, arquivoFama: path.join(dados, 'fama.json'), pastaGuardados: path.join(dados, 'baralhos'), twitch: new Twitch({ id: process.env.TWITCH_CLIENT_ID, pasta: path.join(dados, 'twitch') }) });
  s.listen(porta, () => console.log(`Velório de Domingo na porta ${porta}`));
  for (const sinal of ['SIGTERM', 'SIGINT']) process.on(sinal, () => { s.encerrar(); setTimeout(() => process.exit(0), 500).unref(); });
}
