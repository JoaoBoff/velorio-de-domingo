#!/bin/sh
# Monta a versão de PC em saida/windows e saida/linux: compila a ligação com a Steam e com o microfone (nativo/)
# e exporta o jogo com ela. Precisa de Rust, com o alvo x86_64-pc-windows-gnu, e do mingw-w64.
# Com STEAM_APP=123 grava o número do jogo na Steam; com SERVIDOR=wss://... grava o endereço do servidor.
set -e
cd "$(dirname "$0")/.."
(cd nativo && cargo build --release) & linux=$!
(cd nativo && cargo build --release --target x86_64-pc-windows-gnu --target-dir target/win)
wait $linux
mkdir -p jogo/nativo saida/windows saida/linux
win=nativo/target/win/x86_64-pc-windows-gnu/release
cp nativo/target/release/libvelorio.so "$win/velorio.dll" jogo/nativo/
cp "$(ls -t nativo/target/release/build/steamworks-sys-*/out/libsteam_api.so nativo/target/release/build/steamworks-sys/*/out/libsteam_api.so 2>/dev/null | head -1)" jogo/nativo/
cp "$(ls -t $win/build/steamworks-sys-*/out/steam_api64.dll $win/build/steamworks-sys/*/out/steam_api64.dll 2>/dev/null | head -1)" jogo/nativo/
cat > jogo/nativo/velorio.gdextension <<'FIM'
[configuration]
entry_symbol = "gdext_rust_init"
compatibility_minimum = 4.3

[libraries]
linux.x86_64 = "libvelorio.so"
windows.x86_64 = "velorio.dll"

[dependencies]
linux.x86_64 = { "libsteam_api.so": "" }
windows.x86_64 = { "steam_api64.dll": "" }
FIM
cp jogo/project.godot /tmp/project.godot.antes
trap 'cp /tmp/project.godot.antes jogo/project.godot' EXIT
[ -z "$STEAM_APP" ] || sed -i "s|^steam_app=.*|steam_app=$STEAM_APP|" jogo/project.godot
[ -z "$SERVIDOR" ] || sed -i "s|^servidor=.*|servidor=\"$SERVIDOR\"|" jogo/project.godot
godot --headless --path jogo --import
godot --headless --path jogo --export-release Windows
godot --headless --path jogo --export-release Linux
