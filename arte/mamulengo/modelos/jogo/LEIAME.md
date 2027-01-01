# Bonecos de mamulengo para o jogo

Os 12 personagens da mesa refeitos em mamulengo, mais o Seu Adalberto, o banco e a mesa.

## Arquivos

| Pasta | O que é |
|---|---|
| `glb/` | Os modelos para o jogo. É só isto que vai para o projeto. |
| `retratos/` | Foto de cada boneco, renderizada a partir do próprio modelo leve. Serve para tela de escolha. |
| `blend/` | Arquivos do Blender, para editar à mão. |
| `kit.py`, `elenco.py` | Código que gera tudo. |
| `mesa.html`, `servir.ps1` | Mesa de teste no navegador. |

Personagens: `coveiro`, `viuva`, `padre`, `executivo`, `atendente`, `estagiario`, `tio`, `peao`, `perua`, `zumbi`,
`soldado`, `profeta`, `sindico`. Cenário: `banco`, `mesa`.

## Ficha técnica (cada personagem)

- 25 a 31 mil triângulos, 1 malha, 1 material.
- Texturas 2048 × 2048: cor, normal e oclusão/rugosidade/metal (embutidas no GLB).
- Escala em metros. A origem é o ponto em que o boneco senta; a frente é +Z.
- 11 ossos: `raiz`, `tronco`, `cabeca`, `queixo`, `braco_D`, `antebraco_D`, `braco_E`, `antebraco_E`,
  `canela_D`, `canela_E`, `cartas`.
- `cartas` não mexe na malha: fica na mão esquerda e é o ponto para prender o leque de cartas do jogo.
- Animações: `parado` (em laço), `falando` (em laço), `rindo`, `venceu`, `perdeu`.
- O banco e a mesa usam a mesma origem de altura do boneco: basta colocar os três no mesmo Y.

## Como usar

- **Godot 4:** arraste o `.glb` para o projeto; o `AnimationPlayer` já vem com as cinco animações. Marque
  `parado` e `falando` como repetição na importação.
- **Unity:** instale o pacote glTFast (`com.unity.cloud.gltfast`) e arraste o `.glb`.
- **Unreal:** importe direto (o suporte a glTF já vem ligado).
- **Web (three.js):** veja `mesa.html`.

Para regerar um boneco depois de mexer no código:

```powershell
& "$env:ProgramFiles\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python elenco.py -- coveiro
```

## Mesa de teste

Precisa de internet (o three.js vem de um CDN). Rode nesta pasta e abra http://localhost:8766/

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File servir.ps1
```

## Antes de publicar

- **Steam:** esta arte foi gerada por IA (código escrito pelo Claude e executado no Blender). No questionário de
  conteúdo, declare como conteúdo pré-gerado por IA. Estampas, desgaste e letreiros são criados pelo próprio
  código; nenhuma textura externa foi usada. A fonte das letras é a padrão do Blender.
- Os nomes e frases dos personagens em `mesa.html` são sugestões; não estão gravados nas texturas.
- Há texto em português dentro de algumas texturas (placas, crachá, "SAC"). Se o jogo for traduzido, essas
  peças precisam de versões.
- Ainda não há versões de baixo detalhe (LOD) nem teste dentro da engine do jogo.
