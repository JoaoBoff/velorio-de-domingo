// A voz da mesa. Cada aparelho abre uma conexão só para isto, em /voz, e manda pacotes de 20 ms (Opus, um canal,
// 48 kHz). O servidor não ouve nem guarda: só repassa para os outros, com o número de quem falou na frente.
import { WebSocketServer } from 'ws';

const MAX_PACOTE = 400; // bytes; um pacote normal tem uns 80
const POR_SEGUNDO = 55;
const FILA_MAXIMA = 48 * 1024; // quem está com a internet lenta perde pacotes em vez de ouvir atrasado

// `achar(codigo, token)` devolve { sala, id } ou null. `mudou(sala)` é chamado quando alguém abre ou fecha o microfone.
export function criarVoz({ achar, mudou }) {
  const wss = new WebSocketServer({ noServer: true, maxPayload: 1024, perMessageDeflate: false });

  wss.on('connection', (ws) => {
    ws.fichas = POR_SEGUNDO;
    ws.vivo = true;
    ws.on('pong', () => { ws.vivo = true; });
    ws.on('error', () => {});
    const prazo = setTimeout(() => { if (!ws.sala) ws.terminate(); }, 5_000).unref();

    ws.on('message', (dados, binario) => {
      if (binario) {
        const { sala, id } = ws;
        if (!sala?.vozes.get(id)?.aberto || ws !== sala.vozes.get(id).ws || dados.length > MAX_PACOTE || !dados.length || --ws.fichas < 0) return;
        const pacote = Buffer.allocUnsafe(2 + dados.length);
        pacote.writeUInt16BE(id & 0xffff);
        dados.copy(pacote, 2);
        for (const [outro, v] of sala.vozes) if (outro !== id && v.ws.readyState === 1 && v.ws.bufferedAmount < FILA_MAXIMA) v.ws.send(pacote, { binary: true });
        return;
      }
      let m;
      try { m = JSON.parse(dados); } catch { return; }
      if (!ws.sala) {
        const quem = achar(m?.codigo, m?.token);
        if (!quem) return ws.close(4004, 'não achei');
        clearTimeout(prazo);
        ws.sala = quem.sala;
        ws.id = quem.id;
        const antiga = ws.sala.vozes.get(ws.id);
        ws.sala.vozes.set(ws.id, { ws, aberto: false });
        antiga?.ws.close(4000, 'aberto em outro lugar');
        ws.send('{"t":"pronto"}');
      }
      const v = ws.sala.vozes.get(ws.id);
      if (v?.ws !== ws || typeof m?.aberto !== 'boolean' || v.aberto === m.aberto || (ws.trocas = (ws.trocas ?? 0) + 1) > 40) return;
      v.aberto = m.aberto;
      mudou(ws.sala);
    });

    ws.on('close', () => {
      clearTimeout(prazo);
      if (ws.sala?.vozes.get(ws.id)?.ws !== ws) return;
      const { aberto } = ws.sala.vozes.get(ws.id);
      ws.sala.vozes.delete(ws.id);
      if (aberto) mudou(ws.sala);
    });
  });

  const fichas = setInterval(() => { for (const ws of wss.clients) { ws.fichas = Math.min(POR_SEGUNDO * 2, ws.fichas + POR_SEGUNDO); ws.trocas = Math.max(0, (ws.trocas ?? 0) - 2); } }, 1_000).unref();
  const batida = setInterval(() => { for (const ws of wss.clients) { if (!ws.vivo) { ws.terminate(); continue; } ws.vivo = false; ws.ping(); } }, 25_000).unref();
  wss.on('close', () => { clearInterval(fichas); clearInterval(batida); });
  return wss;
}
