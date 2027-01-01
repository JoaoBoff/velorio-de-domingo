# Estética das cartas

**Regra principal: cada raridade é um objeto diferente da cultura popular, não a mesma carta em outra cor.**
Quem joga reconhece a raridade pela silhueta, pelo material e pelo movimento, antes de ler o nome.

Veja tudo junto em `prancha.png`.

| Carta | Objeto | Material e cores | Marca própria | Efeito no jogo |
|---|---|---|---|---|
| Pergunta (preta) | Matriz de xilogravura | Madeira entintada `#19141b`, corte creme `#efe4ca`, vermelho `#c0392b` | Sol com bigode, mandacaru e casinha | Nenhum |
| Comum (branca) | Folheto de cordel | Papel `#f2e7cc`, tinta `#261d1d` gasta, borda rasgada | Galo de xilogravura | Nenhum |
| Rara (azul) | Azulejo de sobrado | Louça `#f3f1e8`, azul `#2560ad`, amarelo `#efb62c` | Losango, peixe, azulejos em relevo | Reflexo no esmalte |
| Única (roxa) | Couro do boi de festa | Veludo `#441f6b`, lantejoulas, espelhos, fitas | Estrela, cabeça do boi, fitas penduradas | Reflexo e espelhos que cintilam |
| Lendária (dourada) | Talha dourada de igreja | Ouro gasto sobre vermelho `#8c2b1c`, rubis, veludo | Sol entalhado, franja e borlas | Resplendor girando, poeira de ouro e reflexo |

A escada é de propósito: comum é papel, rara ganha volume, única ganha coisas que saem da carta em cima e
embaixo, lendária é a única que emite luz. Raridade nunca depende só da cor: há forma e nome escrito.

**Versos.** Pergunta: preto entalhado, disco vermelho. Resposta (todas as raridades): chita vermelha em moldura
azul. O verso não entrega a raridade, para a virada ser surpresa. Os dois têm a cara do Seu Adalberto. Nenhum
traz nome ou logotipo de jogo.

## Arquivos

| Arquivo | O que é |
|---|---|
| `png/<carta>.png` | Frente sem o texto, 1080 × 1512, fundo transparente. |
| `png/verso-pergunta.png`, `png/verso-resposta.png` | Versos. |
| `png/brilho-rara.png`, `-unica`, `-lendaria` | Máscara (alfa) de onde o reflexo passa: ouro, esmalte, lantejoula, espelho. |
| `cartas.json` | Posições e cores para o jogo. |
| `index.html` | Prévia com os efeitos. Serve de referência de implementação. |
| `gerar_cartas.py` | Gera todas as imagens no Blender. |

## Montar no jogo

Todas as imagens têm o mesmo tamanho e o corpo da carta no mesmo lugar: `carta = [90, 126, 900, 1260]`
(x, y, largura, altura, em pixels). Use a imagem inteira para desenhar e esse retângulo para o clique, o
alinhamento na mão e o empilhamento. Chifres, sol, fitas e franja ficam fora dele.

**Texto.** Não está na imagem: o jogo escreve. Fonte Zilla Slab, peso 700 (Google Fonts, licença OFL; baixe e
embuta no jogo, o pacote não a inclui). Em `cartas.json`, cada carta tem `texto` (caixa `[x, y, largura,
altura]`), `cor` e `tamanho` (tamanho máximo, na escala de 1080 de largura). Centralize e reduza a letra até
caber. Alinhamento à esquerda não combina com estas molduras.

**Reflexo.** Desenhe uma faixa de luz inclinada (cerca de 112°, estreita, 10% da largura do degradê) por cima
da carta, em modo de mistura *screen* ou aditivo, com a opacidade multiplicada pelo alfa da máscara. Sozinha,
ela cruza a carta a cada 4,2 s; com o ponteiro sobre a carta, acompanha o ponteiro.

**Resplendor (lendária).** Atrás da carta: raios de 6° a cada 18°, `#ffd76a` com 33% de opacidade, esmaecendo
para fora, uma volta a cada 38 s, centrados em `centro`. Por cima: uns 34 grãos dourados subindo devagar.

**Cintilar (única).** Em cada um dos `pontos`, uma estrela branca de quatro pontas que cresce, gira 45° e some,
a cada 2,6 s, com atraso de 0,43 s entre um espelho e outro.

**Virar.** Meia volta no eixo vertical em 0,45 s. Ao passar o ponteiro, suba a carta 10 px e incline até 8°
na horizontal e 6° na vertical.

**Importação.** Alfa não pré-multiplicado, cor sRGB (a máscara é dado, sem sRGB se a engine separar), filtro
linear com mipmaps. 1080 × 1512 é múltiplo de 4, então aceita compressão em blocos.

## Ver a prévia

```powershell
.\servir.ps1
```

Depois abra `http://localhost:8767/`. Com `?prancha` no fim do endereço aparecem frentes e versos parados.

## Gerar de novo ou criar variações

Precisa do Blender 5.3 e da pasta `modelos/` ao lado desta (o gerador usa o mesmo kit dos bonecos).

```powershell
& "$env:ProgramFiles\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 --python gerar_cartas.py
```

Para refazer só algumas, acrescente ` -- rara unica`. Os nomes são `pergunta`, `comum`, `rara`, `unica`,
`lendaria`, `verso-pergunta` e `verso-resposta`.

Para uma raridade ou um evento novo, escolha outro objeto (ex-voto, carranca, bandeirinha de São João,
cerâmica de barro) em vez de recolorir uma carta existente.

## Origem e licença

Toda a arte foi gerada por código escrito pelo Claude e executado no Blender, sem textura nem imagem externa.
Na Steam, declare como conteúdo pré-gerado por IA. Os textos de exemplo da prévia são originais.
