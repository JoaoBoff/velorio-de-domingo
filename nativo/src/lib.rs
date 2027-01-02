//! Ponte do Velório de Domingo para PC: a Steam (oficina) e a voz (Opus, com redutor de ruído).
//! No navegador nada disto existe; lá a voz é feita em `jogo/voz_web.js`, com o mesmo formato de pacote.
use godot::prelude::*;

mod steam;
mod voz;

struct Velorio;

#[gdextension]
unsafe impl ExtensionLibrary for Velorio {}
