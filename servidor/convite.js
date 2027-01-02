// Servidor privado: com a variável CONVITE, só abre o jogo quem tem o link ou a senha.
// O link é qualquer endereço do jogo com ?convite=SENHA. Ele deixa um cookie no aparelho e some do endereço.
import { createHash, timingSafeEqual } from 'node:crypto';

const MINIMO = 10;
const SEIS_MESES = 180 * 24 * 3600;

const hash = (t) => createHash('sha256').update(t).digest();
const limpar = (t) => String(t).trim().toLowerCase();
const escapar = (t) => t.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);

const pagina = (campos, errou) => `<!DOCTYPE html>
<html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="robots" content="noindex"><title>Velório de Domingo</title>
<style>body{margin:0;min-height:100vh;display:grid;place-items:center;background:#1d0f17;color:#f3e3c3;font:18px/1.5 Georgia,serif}form{width:min(20rem,86vw);display:grid;gap:.9rem}h1{margin:0;font-size:1.7rem}p{margin:0}input,button{font:inherit;padding:.7rem .9rem;border-radius:.4rem;border:2px solid #6b3b2a}input{background:#f3e3c3;color:#1d0f17}button{background:#b3261e;color:#fff;cursor:pointer}.erro{color:#ffb4a8}</style></head>
<body><form action="/"><h1>Velório fechado</h1><p>Só entra quem foi convidado. Abre o link que te mandaram ou escreve a senha.</p>
${errou ? '<p class="erro" role="alert">Essa senha não é a certa.</p>' : ''}${campos.map(([n, v]) => `<input type="hidden" name="${escapar(n)}" value="${escapar(v)}">`).join('')}
<input name="convite" aria-label="Senha" autocomplete="off" autocapitalize="off" required autofocus><button>Entrar</button></form></body></html>`;

// Devolve null quando não há CONVITE: o servidor fica aberto, como no PC de quem desenvolve.
export function criarPorteiro(convite) {
  if (convite === undefined || convite === null) return null;
  const senha = limpar(convite);
  // Variável criada e deixada vazia (ou fraca) não pode virar um servidor aberto sem ninguém notar.
  if (senha.length < MINIMO) throw new Error(`CONVITE precisa de pelo menos ${MINIMO} letras. Para um servidor aberto, apaga a variável.`);
  // O cookie não é a senha, e trocar a senha derruba todos os cookies.
  const passe = hash(`passe:${senha}`).toString('hex');
  const igual = (a, b) => timingSafeEqual(hash(a), hash(b));

  const conhece = (req) => {
    const [, valor] = (req.headers.cookie ?? '').match(/(?:^|;\s*)convite=([0-9a-f]{64})(?:;|$)/) ?? [];
    return !!valor && igual(valor, passe);
  };

  // true quando o pedido já foi respondido aqui.
  function barrar(req, res) {
    const [rota, busca = ''] = req.url.split('?');
    const campos = new URLSearchParams(busca);
    const tentou = campos.get('convite');
    if (tentou === null && conhece(req)) return false;
    campos.delete('convite');
    const cab = { 'cache-control': 'no-store', 'referrer-policy': 'no-referrer' };
    if (tentou !== null && igual(limpar(tentou), senha)) {
      const seguro = req.headers['x-forwarded-proto']?.startsWith('https') ? '; Secure' : '';
      const resto = campos.toString();
      res.writeHead(302, { ...cab, location: rota.replace(/^[/\\]+/, '/') + (resto && `?${resto}`), 'set-cookie': `convite=${passe}; Path=/; Max-Age=${SEIS_MESES}; HttpOnly; SameSite=Lax${seguro}` }).end();
      return true;
    }
    res.writeHead(401, { ...cab, 'content-type': 'text/html; charset=utf-8' }).end(req.method === 'HEAD' ? undefined : pagina([...campos], tentou !== null));
    return true;
  }
  return { conhece, barrar };
}
