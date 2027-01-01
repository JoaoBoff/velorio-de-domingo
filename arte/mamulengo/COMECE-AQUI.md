# Comece aqui

Pacote de arte do jogo de cartas: 13 bonecos 3D no estilo mamulengo, o código que os gera e as regras da estética.

## Pedido pronto para a IA do projeto

Se quem vai receber é uma IA (Claude Code, por exemplo), coloque a pasta dentro do projeto e mande isto:

> Leia `pacote-mamulengo/COMECE-AQUI.md` e `pacote-mamulengo/ESTILO.md` inteiros antes de mexer em qualquer coisa.
> Use os GLB prontos de `modelos/jogo/glb/` sem remodelar. Monte a iluminação descrita em "Luz na engine" e
> compare o resultado com `referencias/elenco.png`, mostrando uma captura. Qualquer arte nova deve sair do
> código deste pacote (comece por `novo_personagem.py`) e seguir as regras do guia.

## O que tem aqui

| Caminho | Conteúdo |
|---|---|
| `ESTILO.md` | Regras, paleta, materiais, proporções, elenco e luz. |
| `cartas/` | Frentes, versos, máscaras de brilho e o guia `ESTETICA-CARTAS.md` (vem em `pacote-cartas.zip`). |
| `referencias/` | A direção aprovada, o elenco final e o que evitar. |
| `modelos/jogo/glb/` | Os modelos para o jogo: 13 bonecos, banco e mesa. |
| `modelos/jogo/retratos/` | Uma imagem de cada boneco (720 × 900). |
| `modelos/lib.py` | Formas, entalhe, materiais e estampas. |
| `modelos/jogo/kit.py` | Corpo, rosto, esqueleto, animações e exportação. |
| `modelos/jogo/elenco.py` | A receita de cada um dos 13. |
| `modelos/jogo/novo_personagem.py` | Modelo comentado para criar outro. |
| `modelos/jogo/mesa.html` | Mesa de teste no navegador, com a luz de referência. |
| `modelos/jogo/LEIAME.md` | Ficha técnica e importação por engine. |
| `modelos/mamulengo.py` | O estudo original que definiu o estilo. |
| `modelos/jogo/blend/` | Opcional, vem em `pacote-mamulengo-blender.zip`: os arquivos do Blender para editar à mão. |

## Cartas

Extraia `pacote-cartas.zip` no mesmo lugar deste pacote e mande para a IA do projeto:

> Leia `pacote-mamulengo/cartas/ESTETICA-CARTAS.md`. Use os PNG e o `cartas.json` sem redesenhar, escreva o texto
> por código, reproduza os efeitos de `cartas/index.html` e compare o resultado com `cartas/prancha.png`.

## Colocar no jogo

1. Copie `modelos/jogo/glb/` para o projeto.
2. Importe (detalhes no `LEIAME.md`). Cada boneco tem as animações `parado`, `falando`, `rindo`, `venceu` e
   `perdeu`; `parado` e `falando` repetem.
3. Boneco, banco e mesa compartilham a altura: coloque os três no mesmo Y.
4. Prenda o leque de cartas do jogo no osso `cartas` (mão esquerda).
5. Monte a luz do `ESTILO.md` e compare com as referências.

## Criar um personagem novo

Precisa do Blender 5.3 (testado no 5.3.1). Placa de vídeo é opcional; sem ela só demora mais.

Copie `modelos/jogo/novo_personagem.py`, edite e rode dentro de `modelos/jogo`. Do jeito que está, ele gera o
padeiro de `referencias/exemplo-personagem-novo.png`:

```powershell
& "$env:ProgramFiles\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 --python novo_personagem.py
```

No macOS e no Linux, troque o caminho do executável por `blender`.

Antes de aceitar o boneco, confira no retrato:

- a silhueta diz quem é sem ler o nome;
- há um adereço grande e uma piada;
- há facetas, lascas e alguma assimetria;
- o letreiro se lê no tamanho em que aparece no jogo;
- ao lado dos outros 13, parece da mesma família.

## Reproduzir os 13 originais

Dentro de `modelos/jogo`:

```powershell
& "$env:ProgramFiles\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 --python elenco.py -- coveiro viuva padre executivo atendente estagiario tio peao perua zumbi soldado profeta sindico banco mesa
```

Todo sorteio usa semente fixa. Outra versão do Blender pode gerar pequenas diferenças.

## Antes de publicar

Na Steam, declare a arte como conteúdo pré-gerado por IA: ela foi gerada por código escrito pelo Claude e
executado no Blender. Nenhuma textura externa foi usada.
