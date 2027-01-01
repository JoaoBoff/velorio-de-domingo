// Baralhos que vêm com o jogo, na ordem em que aparecem na sala.
// Para criar outro: um arquivo em baralhos/ com nome, texto, perguntas e respostas, e o nome do arquivo nesta lista.
import fs from 'node:fs';

const ORDEM = ['velorio', 'firma', 'boteco', 'apocalipse'];

export const BARALHOS = ORDEM.map((id) => ({
  id,
  ...JSON.parse(fs.readFileSync(new URL(`./baralhos/${id}.json`, import.meta.url), 'utf8')),
}));
