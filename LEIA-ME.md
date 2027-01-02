# Velório de Domingo

Jogo de cartas de humor pesado para 3 a 10 pessoas, no navegador (PC e celular), com plateia de até 500.

- `jogo/`: cliente em Godot 4.8
- `servidor/`: salas e regras em Node, e também entrega o jogo pronto (`servidor/public`)
- `servidor/baralhos/`: baralhos que vêm com o jogo
- `arte/mamulengo/`: o pacote dos bonecos, com o guia de estilo (`ESTILO.md`), o guia das cartas, as referências e o código que faz os modelos e as cartas
- `arte/gerar.py`: esculpe a plateia e as flores das coroas

No cliente, `mesa.gd` é a cena 3D (circo, boteco ou capela, plateia, bonecos, cartas na mesa), `main.gd` são as telas por cima dela e `placa.gd` são as peças entalhadas dos botões e painéis.

## Bonecos

São 13, do pacote Mamulengo, com o banco e a mesa. Os modelos ficam em `jogo/bonecos/*.glb` e entram prontos, sem remodelar. Antes de mexer em qualquer arte, lê `arte/mamulengo/ESTILO.md`: toda arte nova segue aquele guia.

- `figuras.gd` é a lista (arquivo, nome e altura). Cada pessoa escolhe o seu na sala, e dois jogadores nunca ficam com o mesmo.
- `boneco.gd` senta o boneco no banco, toca as animações do modelo (`parado`, `falando`, `rindo`, `venceu`, `perdeu`) e prende o leque na mão.
- `teatro.gd` é a luz do guia.
- No navegador cada boneco é baixado só quando senta à mesa, de `servidor/public/bonecos`.

A mesa de teste (`arte/mamulengo/modelos/jogo/mesa.html`) procura os modelos numa pasta `glb` ao lado dela: copia `jogo/bonecos` para lá antes de abrir.

Para criar outro, segue `arte/mamulengo/modelos/jogo/LEIAME.md`, põe o `.glb` em `jogo/bonecos` com o mesmo importador dos outros (`importar.gd`; copia o `.import` de um deles), acrescenta no fim de `TODAS`, aumenta `FIGURAS` em `servidor/jogo.js` e inclui o arquivo em `exclude_filter`, no `export_presets.cfg`.

## Arte das cartas

Também é do pacote: antes de mexer, lê `arte/mamulengo/cartas/ESTETICA-CARTAS.md`. As imagens e o `cartas.json` ficam em `jogo/cartas` e entram sem redesenhar.

- `carta.gd` monta a carta: imagem, texto em Zilla Slab na maior letra que cabe, reflexo, resplendor, cintilar, inclinação e virada. Os efeitos estão em `sombreadores/carta_arte.gdshader` e `raios.gdshader`.
- `mesa.gd` usa as mesmas imagens nas cartas 3D, e `subida.gd` é a animação de quando uma resposta vira única ou lendária.

## Baralhos

Quem cria a sala escolhe o baralho da partida, e dá para trocar entre uma partida e outra:

- **Velório**: morte, motel e parente.
- **Família**: almoço de domingo, sogra e a piada do pavê.
- **Firma**: crachá, reunião inútil e ódio do chefe.
- **Boteco**: cachaça, paixão ruim e ressaca moral.
- **Fim do mundo**: absurdo, com alienígena, seita e barata.
- **Tudo junto**: todos os de cima misturados.
- **Só as nossas**: só as cartas que as pessoas da sala escreveram.

As cartas de quem está na sala entram em qualquer um deles. Para criar outro baralho, põe um arquivo em `servidor/baralhos/` com `nome`, `texto`, `perguntas`, `respostas` e `pesadas` (que tem as suas próprias `perguntas` e `respostas`), e o nome dele na lista de `servidor/baralhos.js`. Só com as leves, precisa de pelo menos 40 perguntas e 100 respostas.

As cartas de sexo, droga e nojeira ficam em `pesadas`. Em **Ajustes**, quem cria a sala joga **Só leves** ou **Com as pesadas** (o padrão). As cartas de quem está na sala entram nos dois casos.

Nenhuma carta do jogo usa tema com criança.

## Importar um baralho

Em "Minhas cartas", o botão **Importar** abre um arquivo `.json` neste formato:

```json
{
  "perguntas": ["O que tem dentro do freezer da vizinha?", "O SUS agora cobre ____."],
  "respostas": ["Um pão de queijo gigante", "O wi-fi do vizinho"]
}
```

`____` é a lacuna (até 3 por pergunta). Cada carta tem até 140 letras, com até 200 perguntas e 200 respostas por pessoa. As cartas do arquivo se somam às que já estão no aparelho, e as repetidas ficam de fora. As imagens entram depois, em **Editar**, na carta de resposta.

## Baralho com código

Em "Minhas cartas", **Código** guarda as cartas da pessoa no servidor, com as fotos, e devolve um código de 8 letras. Com ele, ou com o link `/?baralho=CÓDIGO`, qualquer um soma aquelas cartas às suas. Guardar de novo no mesmo aparelho atualiza o mesmo código; em outro aparelho, cria um novo. Quem tem o código vê as cartas e as fotos.

Fica em `servidor/guardados.js`, e os arquivos em `dados/baralhos`: até 20 mil baralhos e 2 GB de fotos. Nada é apagado sozinho. Para tirar um do ar, apaga o arquivo `CÓDIGO.json`.

## Fim da partida e troca da mão

- A partida vai até 3, 5, 7 ou 10 pontos ou, na **partida rápida**, por 5, 8 ou 12 rodadas. Na rápida vence quem tiver mais pontos, e o empate dá mais de um campeão. Rodada anulada não conta.
- **Trocar**: uma vez por partida, na hora de jogar, cada um troca quantas cartas quiser. Não vale às cegas.
- **Derrubar uma lendária**: quem vence uma rodada em que outra pessoa jogou uma carta lendária ganha 1 ponto a mais. Não vale no sorteio, nem quando o relógio ou um robô escolhe.

## Roleta

Toda rodada começa com a roleta, que sorteia uma regra para a mesa (nunca a mesma duas vezes seguidas). As regras estão na lista `REGRAS`, em `servidor/jogo.js`. Para tirar uma do jogo, basta apagar a linha dela. Quem cria a sala escolhe em **Ajustes** quais delas entram na partida, ou joga sem roleta.

A roleta é um modelo 3D que desce da lona (`jogo/roda.gd`). As fatias são pintadas na hora, com as regras da sala.

## Pódio

No fim da partida a mesa dá lugar ao pódio, com os três primeiros, e às melhores respostas da noite (`melhores`, em `servidor/jogo.js`): primeiro as de nível mais alto, depois as mais votadas e as mais recentes. Resposta decidida no sorteio ou pelo relógio só entra se faltar. **Mandar no grupo** monta uma imagem (`jogo/cartaz.gd`), que o celular compartilha e o computador baixa.

## Bonecos que reagem

Quem já jogou encara quem está demorando depois de 40% do tempo e começa a bater na mesa depois de 62% (`_apressar`, em `jogo/mesa.gd`). Quando as respostas viram, alguns riem.

## Plateia

Quem assiste entra pelo QR code da sala (ou pelo botão **Plateia**), de graça e sem instalar nada. A página fica em `servidor/plateia`, pesa menos de 100 KB e não carrega o jogo 3D. O endereço é `/p/CÓDIGO`.

- Entre uma rodada e outra, a plateia escolhe a **próxima regra** entre três (`abrirUrna`). O botão da próxima rodada espera até 8 segundos (`TEMPO_URNA`), ou até todo mundo votar. No empate, sorteio. Sem voto nenhum, a roleta sorteia como sempre.
- Enquanto a mesa decide, ela vota na **favorita**, que ganha 1 ponto a mais. No empate, sorteio. O voto só aparece depois da escolha.
- **Vaia, aplauso, risada, tomate e flor** aparecem na hora. O tomate e a flor vão em quem venceu, em quem está julgando ou em alguém da mesa.
- Cada pessoa vira um vulto com nome na arquibancada (`jogo/arquibancada.gd`), até 200. Quem cai tem o lugar guardado por 1 minuto.
- **Subir ao palco**: fora da partida, a pessoa aperta "Quero jogar a próxima". Quem criou a sala vê a fila e chama. O jogo abre no aparelho de quem foi chamado, com o lugar já garantido por 2 minutos (`tempoSubir`). Com a mesa cheia, a pessoa toma o lugar de um robô.
- Quem criou a sala pode fechar a plateia em **Ajustes**.

### Tela de palco

`/tv/CÓDIGO` (ou `/?palco=CÓDIGO`, ou o botão dentro de **Plateia**) abre a mesa 3D para a TV ou para a live, com o QR code no canto. O servidor não manda a mão de ninguém para ela, e quem jogou cada carta só aparece depois da escolha. Ela não manda em nada na sala. Até 4 por sala.

As regras estão em `servidor/plateia.js`.

## Ritmo da rodada

- **Uma resposta por vez** (fase `revelando`): cada resposta aparece sozinha, com a frase completa, por uns 3 a 7 segundos, conforme o tamanho. O juiz passa antes, se quiser. Sem juiz, quem passa é quem criou a sala. Dá para voltar a mostrar todas juntas em **Ajustes**.
- **Sino do juiz**: enquanto o pessoal escolhe, o juiz toca o sino até 5 vezes. Cada batida tira 1 segundo do relógio, sem deixar menos de 5. Os números estão no alto de `servidor/jogo.js`.

## Sons

`jogo/som.gd` toca os arquivos de `jogo/sons`, que saem de `python3 arte/sons/fazer_sons.py`. As gravações são todas CC0, com os autores em `arte/sons/CREDITOS.md`. O alto-falante ao lado de **Sair** troca entre normal, baixo e mudo, e cada aparelho guarda a sua escolha. Com a tela de palco aberta, o som sai dela, e os celulares ficam mudos até alguém ligar.

## Cenários

Quem cria a sala escolhe em **Ajustes** onde é o velório: no circo, no boteco ou na capela. Muda só o visual, e a arquibancada é a mesma nos três. A lista é `CENARIOS`, em `servidor/jogo.js` e em `jogo/mesa.gd`, na mesma ordem. Parede e teto estão em `parede.gdshader`, o piso em `palco.gdshader`, e as peças só são baixadas quando o cenário é escolhido: o fundo (`tenda`, `bar` ou `altar`), a cerca em volta do palco (`cerca_<cenário>`, um módulo repetido 24 vezes) e os objetos do chão (`chao_<cenário>`).

## Menus

Botões, painéis, campos e folhetos são imagens renderizadas com o kit do pacote em `arte/mamulengo/interface/gerar_interface.py` e desenhadas por `jogo/placa.gd`, que mantém as quinas e estica o miolo. O vermelho é a ação principal da tela, o azul é o que está escolhido e o creme é o resto, como manda o ESTILO.md. A letra é a Zilla Slab. A página da plateia usa as mesmas peças em `.webp`, dentro de `servidor/plateia`.

## Peças de cenário

A roleta, o pódio, a tenda, o bar, o altar, o letreiro, as cercas, os objetos do chão, o tomate e a rosa saem de `arte/mamulengo/modelos/jogo/cenario.py`, com o mesmo kit dos bonecos. Para refazer, com o Blender 5.3 ou `pip install bpy==5.3.1`:

    python cenario.py -- roleta roda podio bar altar tomate rosa respingo tintas tenda letreiro cerca_circo cerca_boteco cerca_capela chao_circo chao_boteco chao_capela

## Cartas raras, únicas e lendárias

Só a resposta tem nível; a pergunta é sempre a carta padrão. O nível é automático e sai do que acontece nas partidas (`servidor/fama.js`).

- **Resposta**: sobe quando ganha mais do que a sorte daria. Lendária é a que ganhou pelo menos 3 vezes e quase sempre vence. Se começar a perder, desce.
- Rodada decidida no sorteio, pelo relógio ou com uma jogada só não conta vitória nem derrota.

A contagem vale para todas as salas do servidor e fica em `servidor/dados/fama.json` (ou na pasta da variável `DADOS`). O arquivo não guarda o texto das cartas, só um hash.

## Tempo

Cada jogada (jogar, passar carta, votar ou julgar) tem 20 segundos, ou o tempo que quem criou a sala escolher em **Ajustes** (15, 20, 30 ou 45). Para julgar ou votar com mais de 4 respostas na mesa, são 3 segundos a mais por resposta. Quando o tempo acaba, vale a carta que a pessoa já tinha marcado; se não marcou, o jogo sorteia por ela. Os tempos são `TEMPOS`, `TEMPO_LEITURA` e `TEMPO_ROLETA`, em `servidor/jogo.js`.

## Robôs

Quem cria a sala pode pôr robôs antes de começar, para completar as 3 pessoas do mínimo. Eles escolhem no sorteio, e a rodada que um robô julga ou em que vota não conta para o nível das cartas. Se a sala estiver cheia, uma pessoa que entra toma o lugar de um robô.

## Modo leve

Se o aparelho passa 4 segundos com menos de 24 quadros por segundo, o jogo tira as sombras e baixa a resolução do 3D (`_medir`, em `jogo/main.gd`). Se ainda estiver lento, corta metade da plateia. Textos e cartas continuam nítidos.

## Rodar no PC

    cd servidor
    npm ci
    npm start

Abre http://localhost:3000. Para testar sozinho, cria uma sala e usa **Pôr robô**.

Testes: `npm test`.

## Depois de mexer no Godot

Exporta de novo, que grava em `servidor/public`:

    arte/exportar_web.sh

## Publicar no Coolify

1. Sobe esta pasta para um repositório Git. `servidor/public` precisa ir junto, porque o Docker não exporta o Godot.
2. No Coolify: novo recurso, a partir do repositório, Build Pack **Dockerfile**.
3. Porta exposta: **3000**. Verificação de saúde: `/saude`.
4. Põe um domínio com **https://**. O WebSocket usa o mesmo domínio, em `/ws`.
5. Em armazenamento persistente (Persistent Storage), monta um volume em `/app/dados`. Sem ele, as cartas perdem o nível e os baralhos com código somem a cada deploy. O volume precisa aceitar escrita do usuário `node` (uid 1000).
6. Mantém **uma réplica só**: as salas ficam na memória do servidor. Um novo deploy encerra as partidas em andamento.

Não há banco de dados: só arquivos, com a fama das cartas e os baralhos com código. As outras cartas de cada pessoa ficam só no navegador dela.

As cartas de resposta podem ter imagem. O navegador reduz a foto para um JPEG de até 512 px e guarda junto com as cartas. Ao entrar numa sala, ele envia as imagens ao servidor, que as mantém só na memória, enquanto a sala existir (até 60 por pessoa, 150 KB cada, 256 MB no total).
