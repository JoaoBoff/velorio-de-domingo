# Estética "Mamulengo de madeira"

Bonecos de teatro popular do Nordeste: cabeça entalhada em madeira, pintada à mão, queixo articulado, roupa de
pano estampado, sentados em bancos pintados em volta de uma mesa com toalha de chita. O tom é de festa popular
com humor seco.

Referências: `referencias/conceito-aprovado-*.png` (a direção escolhida), `referencias/elenco.png` (os 13 prontos)
e `referencias/antes-o-que-evitar.png` (o ponto de partida, rejeitado por parecer genérico).

## Regras que seguram a estética

1. **Madeira pintada, nunca plástico nem massinha.** A tinta lasca nas quinas, tem marca de pincel e verniz leve.
2. **Entalhe de faca.** Cabeça, nariz, orelhas e mãos têm facetas planas. Nada de esfera ou cápsula lisa.
3. **Assimetria.** Olhos de tamanhos diferentes, uma sobrancelha mais alta, chapéu torto, letras desalinhadas.
4. **Queixo articulado.** Bloco separado, boca escura aparente, dentes quadrados, às vezes um de ouro ou um buraco.
5. **Rosto pintado.** Olho com aro preto, branco, pupila e brilho; pálpebra pesada; bochecha vermelha redonda com
   três pintas brancas; risco vermelho de olheira.
6. **Juntas à mostra.** Pino de madeira no joelho, coxa e canela separadas.
7. **Um adereço grande e uma piada por personagem.** A silhueta tem de identificar quem é sem ler o nome.
8. **Tecido com trama ou estampa** (chita, xadrez, listra, camuflado). Nunca cor chapada.
9. **Luz de teatro:** fundo ameixa escuro, luz principal quente, contraluz laranja, preenchimento azulado.

**Não fazer:** corpos iguais mudando só a cor, olhos de ponto, superfícies lisas e uniformes, formas geométricas
simples à mostra, textura fotográfica baixada da internet, estilo "render de IA" com brilho de plástico.

## Paleta

| Uso | Cor |
|---|---|
| Preto pintado | `#221a1c` |
| Branco osso | `#f3ead6` |
| Vermelho | `#c1362c` |
| Amarelo | `#efb62c` |
| Azul petróleo | `#1f6f86` |
| Creme (placas) | `#f1dfb4` |
| Vermelho de letreiro | `#9e1f1a` |
| Madeira crua | `#a96f3e` |
| Madeira sob a tinta (escura, média, clara) | `#7d4f2a` `#b9824c` `#d6a468` |
| Interior da boca | `#1a0b08` |
| Ouro, latão, ferro | `#e0ac3c` `#b9913f` `#8e9298` |
| Couro | `#43261a` |
| Chita: pétalas | `#f3c13a` `#f4eee0` `#e9698f` `#2d74b8` |
| Chita: folha, nervura, contorno, miolo | `#1e6b45` `#93c46a` `#4a1420` `#f2bb2e` |
| Cenário: fundo, veludo, chão | `#231425` `#3d2138` `#3a2238` |

Peles (tinta sobre madeira): de `#e9b796` (clara) a `#b8774e` (escura); o zumbi é `#95ad63`.
O nariz usa um tom mais vermelho ou escuro que a pele do mesmo boneco.

## Materiais (em `modelos/lib.py`)

- **`painted_wood`**: três tons da mesma tinta em manchas (72%, 100%, 112%); lascas nas quinas e salpicos que
  mostram a madeira; rugosidade 0,38; verniz 0,18; relevo de pincelada. Lascas (`chips`): pele 0,45 a 1,0;
  roupa e objetos 0,6 a 1,0; letras 0,08 a 0,1.
- **`fabric`**: trama de 22 (palha) a 110 (renda); brilho de tecido 0,1 a 0,6; manchado 0,05 a 0,4;
  rugosidade 0,92.
- **`metal`**: rugosidade irregular, nunca espelho perfeito.
- **`chita`**: estampa floral sem emenda, desenhada por código, com semente fixa.

## Formas e proporções

Unidades de montagem: assento em z = 0, frente em -Y. Na exportação tudo é multiplicado por 0,36 (metros).

- Cabeça e tronco têm quase a mesma altura (cerca de 1,2 unidade cada): é um boneco cabeçudo.
- Centro da cabeça em z 1,72 a 1,86.
- Cabeças: `pera`, `longa`, `redonda`, `ovo`, `quadrada`, `pontuda`.
- Troncos: `saco`, `barriga`, `magro`, `pera`.
- Narizes: `cunha`, `gancho`, `comprido`, `batata`, botão arrebitado (qualquer outro nome).
- Bigodes: `retorcido`, `morsa`, `escova`, `fino`.
- Calçados: `sapato`, `tenis`, `bota`, `chinelo`, descalço (qualquer outro nome).
- Facetas: cabeça 70 a 95 cortes; nariz 30; orelha 20; mão 44.
- Olhos: centro em x ±0,17 a 0,19; raio 0,09 a 0,13; pálpebra 0 (arregalado) a 0,58 (tédio).
- Bochechas: raio 0,06 a 0,11.
- Queixo: largura 0,31 a 0,52; abertura 0,085 a 0,12.
- Mãos em posição fixa de segurar cartas, polegar por cima.

## Elenco

| Arquivo | Nome | Cabeça / tronco | Cor principal | O que identifica | Frase |
|---|---|---|---|---|---|
| `coveiro` | Tião Coveiro | longa / magro | terno `#4b3a2b` | cartola com flor murcha, bigodão, pá | Já separou o seu lugar na mesa. |
| `viuva` | Dona Perpétua | redonda / pera | chita roxa | coque com pente, rosa, pérolas, seis anéis | Seis alianças e nenhuma explicação. |
| `padre` | Padre Onofre | ovo / barriga | batina `#231e29` | óculos escuros, estola de chita, garrafa, terço | Ouviu coisa pior no confessionário. |
| `executivo` | Doutor Astolfo | quadrada / barriga | terno `#27406a` | charuto, cabelo lambido, corrente de ouro | Cobra juros até da risada. |
| `atendente` | Keila do SAC | redonda / magro | tricô `#ea7420` | fone com fio espiral, lápis no coque, crachá | Vai estar anotando a sua carta. |
| `estagiario` | Estagiário Enzo | pontuda / magro | moletom `#9aa5b0` | aparelho, mancha de café, crachá | Não remunerado, mas participativo. |
| `tio` | Tio Valdir | pera / barriga | regata `#2f8250` | boné 10, palito, toalha, chinelo | É pavê ou é pra jogar? |
| `peao` | Compadre Tonho | quadrada / saco | xadrez vermelho | chapéu de palha, capim, fivela, esporas | Segura, que essa carta é braba. |
| `perua` | Dona Shirley | redonda / pera | listra `#e0458a` | cachos ruivos, argolas, bolsa de oncinha | Querida, essa carta foi de quinta. |
| `zumbi` | Finado Jurandir | redonda / magro | trapo `#716b7a` | cérebro à mostra, olho na mola, costuras | Perdeu o olho na rodada passada. |
| `soldado` | Cabo Nogueira | redonda / saco | camuflado | máscara de gás, papel higiênico no capacete | Preparado para o fim. E para o banheiro. |
| `profeta` | Profeta Severino | longa / saco | estopa `#80603a` | barba e topete brancos, placa do fim | O fim vem depois desta rodada. |
| `sindico` | Seu Adalberto | pera / saco | chita `#b4232a` | bigode retorcido, molho de chaves, placa de multa | Multa por respirar. |

Os nomes e frases são sugestões e podem ser trocados: não estão gravados nos modelos.

## Luz na engine

Os GLB trazem cor, relevo e brilho assados, mas **a aparência depende da luz**. Valores usados em
`modelos/jogo/mesa.html` (three.js; em outra engine, ajuste as intensidades comparando com as referências):

| Item | Valor |
|---|---|
| Fundo | `#231425`, névoa da mesma cor de 9 a 18 m |
| Mapeamento de tom | Khronos PBR Neutral |
| Ambiente (reflexo) | sala neutra, intensidade 0,38 |
| Principal (direcional, sombra suave) | `#ffeedd`, 2,4, posição (-3, 5, 4) |
| Contraluz | `#ffb36b`, 1,4, posição (3, 2,5, -3) |
| Preenchimento | `#9db4ff`, 0,7, posição (4, 1,5, 2) |
| Céu / chão (hemisférica) | `#c9b6ff` / `#3a2030`, 0,35 |
| Chão | `#3a2238`, rugosidade 0,95 |
| Câmera | campo de visão vertical de 30° (aspecto de lente longa) |

Os retratos usam a luz definida em `fotografar()`, no `modelos/jogo/kit.py`.

## Cartas e interface

As cartas têm guia próprio: `cartas/ESTETICA-CARTAS.md`. Cada raridade é um objeto diferente (xilogravura,
cordel, azulejo, boi de festa, talha dourada), nunca a mesma carta em outra cor.

Botões creme `#f1dfb4` com contorno `#231a1c`, destaque `#c1362c` ou `#1f6f86`, fonte Zilla Slab.
