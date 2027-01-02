// Liga uma sala ao chat de um canal da Twitch. Há dois jeitos:
//  - só o nome do canal: lê o chat público sem conta nenhuma, e não escreve nada;
//  - com a conta de quem faz a live ("Entrar com a Twitch"): lê pelo EventSub, avisa no chat o que está em votação
//    e, se o canal for afiliado ou parceiro, abre a enquete da própria Twitch. Precisa de TWITCH_CLIENT_ID.
import fs from 'node:fs';
import path from 'node:path';
import { createHash, randomBytes, randomInt } from 'node:crypto';
import { EventEmitter } from 'node:events';
import { WebSocket } from 'ws';
import { ErroDeJogo } from './jogo.js';

export const ENDERECOS = {
  irc: 'wss://irc-ws.chat.twitch.tv:443',
  eventsub: 'wss://eventsub.wss.twitch.tv/ws',
  id: 'https://id.twitch.tv/oauth2',
  api: 'https://api.twitch.tv/helix',
};
const ESCOPOS = 'user:read:chat user:write:chat channel:manage:polls';
const ESPERA_CANAL = 8_000;
const CONFERIR = 55 * 60_000; // a Twitch pede que o login seja conferido de hora em hora
const CONTAR = 60_000; // de quanto em quanto tempo pergunta quantos estão assistindo

const falha = (msg) => { throw new ErroDeJogo(msg); };
const resumo = (v) => createHash('sha256').update(v).digest('hex');
const pausa = (ms) => new Promise((r) => { setTimeout(r, ms).unref?.(); });

// Aceita "gaules", "@gaules" e "https://www.twitch.tv/gaules".
export function limparCanal(v) {
  const c = String(v ?? '').trim().toLowerCase().replace(/^(https?:\/\/)?(www\.|m\.)?twitch\.tv\//, '').replace(/^[@#]/, '').split(/[/?]/)[0];
  return /^[a-z0-9_]{3,25}$/.test(c) ? c : null;
}

// Uma linha do chat: @tags :fulano!x@y PRIVMSG #canal :texto
export function lerLinha(linha) {
  const m = linha.match(/^(?:@(\S+) )?(?::(\S+) )?([A-Z0-9]+)(?: ([^:].*?))?(?: :(.*))?$/);
  if (!m) return null;
  const tags = Object.fromEntries((m[1] ?? '').split(';').filter(Boolean).map((t) => { const i = t.indexOf('='); return [t.slice(0, i), t.slice(i + 1)]; }));
  return { tags, de: (m[2] ?? '').split('!')[0], comando: m[3], texto: m[5] ?? '' };
}

// Avisa com 'mensagem' { id, nome, texto }, 'pronto' { canal }, 'enquete' [votos], 'assistindo' n e 'caiu' motivo.
class Ligacao extends EventEmitter {
  constructor() { super(); this.fechada = false; this.tentativas = 0; this.relogios = new Set(); }

  depois(ms, fazer) {
    const t = setTimeout(() => { this.relogios.delete(t); if (!this.fechada) fazer(); }, ms);
    t.unref?.();
    this.relogios.add(t);
    return t;
  }

  cada(ms, fazer) { this.depois(ms, async () => { await fazer(); if (!this.fechada) this.cada(ms, fazer); }); }

  // A cada queda espera mais um pouco, até meio minuto.
  denovo() { if (!this.fechada) this.depois(Math.min(30_000, 1_000 * 2 ** this.tentativas++), () => this.conectar()); }

  fechar(motivo) {
    if (this.fechada) return;
    this.fechada = true;
    for (const t of this.relogios) clearTimeout(t);
    this.ws?.terminate();
    if (motivo) this.emit('caiu', motivo);
  }

  avisar() {}
  async abrirEnquete() {}
  async fecharEnquete() {}
}

export class ChatPublico extends Ligacao {
  constructor(canal, enderecos = ENDERECOS) {
    super();
    Object.assign(this, { canal, enderecos, nome: canal, conta: false });
    this.conectar();
    this.depois(ESPERA_CANAL, () => { if (!this.achou) this.fechar(`Não achei o canal ${canal} na Twitch. Confere o nome.`); });
  }

  conectar() {
    const ws = this.ws = new WebSocket(this.enderecos.irc);
    ws.on('open', () => {
      ws.send('CAP REQ :twitch.tv/tags twitch.tv/commands');
      ws.send(`NICK justinfan${randomInt(10_000, 99_999)}`);
      ws.send(`JOIN #${this.canal}`);
    });
    ws.on('message', (d) => { for (const l of String(d).split('\r\n')) if (l) this.ler(lerLinha(l), ws); });
    ws.on('error', () => {});
    ws.on('close', () => { if (ws === this.ws) this.denovo(); });
  }

  ler(l, ws) {
    if (l?.comando === 'PING') ws.send(`PONG :${l.texto}`);
    else if (l?.comando === 'RECONNECT') ws.close();
    else if (l?.comando === 'ROOMSTATE') {
      this.tentativas = 0;
      if (!this.achou) { this.achou = true; this.emit('pronto'); }
    } else if (l?.comando === 'PRIVMSG' && l.tags['user-id']) {
      this.emit('mensagem', { id: l.tags['user-id'], nome: l.tags['display-name'] || l.de, texto: l.texto });
    }
  }
}

export class ContaDaTwitch extends Ligacao {
  constructor(login, cliente) {
    super();
    Object.assign(this, { login, cliente, enderecos: cliente.enderecos, conta: true });
    this.comecar().catch((e) => this.fechar(e instanceof ErroDeJogo ? e.message : 'A Twitch não respondeu. Tenta de novo.'));
  }

  async comecar() {
    const { data: [eu] } = await this.pedir('GET', '/users');
    Object.assign(this, { id: eu.id, canal: eu.login, nome: eu.display_name });
    this.conectar();
    this.cada(CONFERIR, () => this.cliente.conferir(this.login).catch(() => {}));
    const contar = async () => {
      const r = await this.pedir('GET', `/streams?user_id=${this.id}`).catch(() => null);
      if (r && !this.fechada) this.emit('assistindo', r.data[0]?.viewer_count ?? 0);
    };
    contar();
    this.cada(CONTAR, contar);
  }

  // Com o login vencido, renova e tenta mais uma vez.
  async pedir(metodo, caminho, corpo) {
    for (let vez = 0; ; vez++) {
      const r = await fetch(this.enderecos.api + caminho, {
        method: metodo, signal: AbortSignal.timeout(10_000), body: corpo && JSON.stringify(corpo),
        headers: { authorization: `Bearer ${this.login.acesso}`, 'client-id': this.cliente.id, ...(corpo && { 'content-type': 'application/json' }) },
      });
      if (r.status === 401 && !vez) { await this.cliente.renovar(this.login); continue; }
      const texto = await r.text();
      if (!r.ok) throw Object.assign(new Error(`Twitch ${r.status} em ${metodo} ${caminho.split('?')[0]}`), { status: r.status });
      return texto ? JSON.parse(texto) : null;
    }
  }

  // Na troca de servidor, a Twitch manda outro endereço e as inscrições vão junto.
  conectar(endereco = this.enderecos.eventsub, herdada = false) {
    const ws = new WebSocket(endereco);
    const antiga = this.ws;
    this.ws = ws;
    let silencio;
    const vivo = (s) => { clearTimeout(silencio); silencio = setTimeout(() => ws.terminate(), s * 1_000); silencio.unref?.(); };
    vivo(20);
    ws.on('message', async (d) => {
      const { metadata, payload } = JSON.parse(d);
      const tipo = metadata.message_type;
      if (payload.session?.keepalive_timeout_seconds) this.ritmo = payload.session.keepalive_timeout_seconds;
      vivo((this.ritmo ?? 10) + 10);
      if (tipo === 'session_welcome') {
        if (herdada) return antiga?.close();
        try { await this.inscrever(payload.session.id); } catch (e) {
          if (e instanceof ErroDeJogo || e.status === 403) this.fechar('A Twitch não deixou ler o chat. Entra de novo com a tua conta.');
          else ws.close();
        }
      } else if (tipo === 'session_reconnect') this.conectar(payload.session.reconnect_url, true);
      else if (tipo === 'revocation') this.fechar('A Twitch desligou o jogo da tua conta. Entra de novo.');
      else if (tipo === 'notification') this.contar(payload);
    });
    ws.on('error', () => {});
    ws.on('close', () => { clearTimeout(silencio); if (ws === this.ws) this.denovo(); });
  }

  async inscrever(sessao) {
    const nova = (type, condition) => this.pedir('POST', '/eventsub/subscriptions', { type, version: '1', condition, transport: { method: 'websocket', session_id: sessao } });
    await nova('channel.chat.message', { broadcaster_user_id: this.id, user_id: this.id });
    for (const t of ['channel.poll.progress', 'channel.poll.end']) await nova(t, { broadcaster_user_id: this.id }).catch(() => {});
    this.tentativas = 0;
    if (!this.achou) { this.achou = true; this.emit('pronto'); }
  }

  contar({ subscription, event }) {
    if (subscription.type === 'channel.chat.message') this.emit('mensagem', { id: event.chatter_user_id, nome: event.chatter_user_name, texto: event.message.text });
    else if (event.id === this.enquete) this.emit('enquete', event.choices.map((c) => c.votes ?? 0));
  }

  avisar(texto) {
    this.pedir('POST', '/chat/messages', { broadcaster_id: this.id, sender_id: this.id, message: texto.slice(0, 480) }).catch(() => {});
  }

  // Só canal afiliado ou parceiro tem enquete. Nos outros a Twitch recusa, e o voto continua pelo chat.
  async abrirEnquete(titulo, opcoes) {
    if (this.semEnquete) return;
    await this.fecharEnquete();
    try {
      const { data: [e] } = await this.pedir('POST', '/polls', { broadcaster_id: this.id, title: titulo, choices: opcoes.map((t) => ({ title: t.slice(0, 25) })), duration: 300 });
      this.enquete = e.id;
    } catch (e) { if (e.status === 403) this.semEnquete = true; }
  }

  async fecharEnquete() {
    const id = this.enquete;
    this.enquete = null;
    if (id) await this.pedir('PATCH', '/polls', { broadcaster_id: this.id, id, status: 'ARCHIVED' }).catch(() => {});
  }

  fechar(motivo) {
    if (this.fechada) return;
    this.fecharEnquete();
    super.fechar(motivo);
  }
}

// O registro do jogo na Twitch e os logins de quem já entrou.
export class Twitch {
  // Sem pasta, o login vale só enquanto o servidor estiver ligado.
  constructor({ id = '', pasta = null, enderecos = ENDERECOS } = {}) {
    Object.assign(this, { id, pasta, enderecos });
    this.logins = new Map();
  }

  ligarCanal(canal) { return new ChatPublico(limparCanal(canal) ?? falha('Escreve o nome do canal da Twitch.'), this.enderecos); }

  async mandar(caminho, campos) {
    const r = await fetch(this.enderecos.id + caminho, { method: 'POST', body: new URLSearchParams({ client_id: this.id, ...campos }), signal: AbortSignal.timeout(10_000) });
    return { ok: r.ok, ...await r.json().catch(() => ({})) };
  }

  // A pessoa abre o endereço, confere o código e autoriza. `mostrar` recebe os dois; o fim é a conta já ligada.
  async entrar(mostrar, desistiu) {
    if (!this.id) falha('Este servidor ainda não tem o registro na Twitch. Usa o nome do canal.');
    const d = await this.mandar('/device', { scopes: ESCOPOS });
    if (!d.ok) falha('A Twitch não aceitou o registro deste servidor.');
    mostrar({ codigo: d.user_code, url: d.verification_uri });
    for (const fim = Date.now() + d.expires_in * 1_000; Date.now() < fim;) {
      await pausa(d.interval * 1_000);
      if (desistiu()) return null;
      const t = await this.mandar('/token', { scopes: ESCOPOS, device_code: d.device_code, grant_type: 'urn:ietf:params:oauth:grant-type:device_code' }).catch(() => ({ message: 'authorization_pending' }));
      if (t.ok) {
        const login = { chave: randomBytes(18).toString('base64url'), acesso: t.access_token, renova: t.refresh_token };
        this.guardar(login);
        return login;
      }
      if (t.message !== 'authorization_pending') break;
    }
    return falha('O login da Twitch venceu. Tenta de novo.');
  }

  // O aparelho guarda só a chave; quem tem o login da Twitch é o servidor.
  arquivo(chave) { return path.join(this.pasta, `${resumo(chave)}.json`); }

  guardar(login) {
    this.logins.set(login.chave, login);
    if (!this.pasta) return;
    fs.mkdirSync(this.pasta, { recursive: true, mode: 0o700 });
    fs.writeFileSync(this.arquivo(login.chave), JSON.stringify({ acesso: login.acesso, renova: login.renova }), { mode: 0o600 });
  }

  achar(chave) {
    if (typeof chave !== 'string' || !chave) return null;
    if (!this.logins.has(chave) && this.pasta) {
      try { this.logins.set(chave, { chave, ...JSON.parse(fs.readFileSync(this.arquivo(chave), 'utf8')) }); } catch { return null; }
    }
    return this.logins.get(chave) ?? null;
  }

  esquecer(chave) {
    const login = this.achar(chave);
    if (!login) return;
    this.logins.delete(chave);
    if (this.pasta) fs.rmSync(this.arquivo(chave), { force: true });
    this.mandar('/revoke', { token: login.acesso }).catch(() => {});
  }

  // Cada renovação vale uma vez só: dois pedidos juntos usam a mesma.
  renovar(login) {
    login.renovando ??= (async () => {
      try {
        const t = await this.mandar('/token', { grant_type: 'refresh_token', refresh_token: login.renova });
        if (!t.ok) {
          if (t.status >= 500) throw new Error('A Twitch está fora do ar.');
          this.esquecer(login.chave);
          falha('O login da Twitch venceu. Entra de novo.');
        }
        Object.assign(login, { acesso: t.access_token, renova: t.refresh_token });
        this.guardar(login);
      } finally { login.renovando = null; }
    })();
    return login.renovando;
  }

  async conferir(login) {
    const r = await fetch(`${this.enderecos.id}/validate`, { headers: { authorization: `OAuth ${login.acesso}` }, signal: AbortSignal.timeout(10_000) });
    if (r.status === 401) await this.renovar(login);
  }

  ligarConta(chave) { return new ContaDaTwitch(this.achar(chave) ?? falha('Entra de novo com a tua conta da Twitch.'), this); }
}
