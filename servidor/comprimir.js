// Roda na montagem da imagem do Docker: deixa o jogo já comprimido em .br ao lado de cada arquivo.
// Baixa menos do que o gzip, e o servidor não gasta tempo com isso ao ligar.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { COMPRIMIDOS } from './server.js';

const pasta = process.argv[2] ?? 'public';
for (const nome of fs.readdirSync(pasta, { recursive: true })) {
  const local = path.join(pasta, nome);
  if (!fs.statSync(local).isFile() || COMPRIMIDOS.includes(path.extname(nome)) || nome.endsWith('.import')) continue;
  const corpo = fs.readFileSync(local);
  const { constants: c } = zlib;
  fs.writeFileSync(`${local}.br`, zlib.brotliCompressSync(corpo, { params: { [c.BROTLI_PARAM_QUALITY]: 10, [c.BROTLI_PARAM_LGWIN]: 24, [c.BROTLI_PARAM_SIZE_HINT]: corpo.length } }));
}
