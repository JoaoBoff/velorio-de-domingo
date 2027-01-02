#!/bin/sh
# Exporta o jogo para servidor/public. Os bonecos vão em arquivos separados, em public/bonecos,
# e o navegador só baixa os que sentaram à mesa.
set -e
cd "$(dirname "$0")/.."
godot --headless --path jogo --import
mkdir -p servidor/public/bonecos
rm -f servidor/public/bonecos/*.scn
for glb in jogo/bonecos/*.glb; do
	nome=$(basename "$glb" .glb)
	case $nome in povo_*|banco|dedo|mesa|tomate|rosa|respingo|sino|letreiro|cerca_circo) continue ;; esac
	cena=$(sed -n 's|^path="res://\(.*\)"$|\1|p' "$glb.import")
	cp "jogo/$cena" "servidor/public/bonecos/$nome.scn"
done
# As músicas também: só baixa a do cenário da partida.
rm -rf servidor/public/musicas
mkdir -p servidor/public/musicas
cp jogo/musicas/*.ogg servidor/public/musicas/
godot --headless --path jogo --export-release Web
