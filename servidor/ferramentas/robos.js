// Completa uma sala com robôs para testar sozinho:
//   node ferramentas/robos.js CODIGO [quantos] [url]
import { WebSocket } from 'ws';
const [codigo, quantos = '2', url = 'ws://127.0.0.1:3000/ws'] = process.argv.slice(2);
for (const nome of ['Tia Neide', 'Robson', 'Dona Marlene', 'Juninho', 'Seu Osvaldo', 'Creuza'].slice(0, Number(quantos))) {
  const ws = new WebSocket(url);
  let feito = '';
  const mandar = (m) => setTimeout(() => ws.readyState === 1 && ws.send(JSON.stringify(m)), 1200);
  ws.on('open', () => ws.send(JSON.stringify({ t: 'entrar', codigo, nome })));
  ws.on('error', (e) => console.error(nome, e.message));
  ws.on('message', (d) => {
    const e = JSON.parse(d);
    if (e.t === 'erro') return console.error(nome, e.msg);
    if (e.t !== 'estado') return;
    const vez = e.rodada + e.fase + e.juiz;
    if (feito === vez) return;
    if (e.fase === 'jogando' && e.eu !== e.juiz) { feito = vez; mandar({ t: 'jogar', ids: e.mao.slice(0, e.lacunas).map((c) => c.id) }); }
    if (e.fase === 'passando') { feito = vez; mandar({ t: 'passar', id: e.mao[0].id }); }
    if (e.fase === 'votando') { feito = vez; mandar({ t: 'votar', indice: e.minha === 0 ? 1 : 0 }); }
    if (e.fase === 'julgando' && e.eu === e.juiz) { feito = vez; mandar({ t: 'escolher', indice: 0 }); }
  });
}
