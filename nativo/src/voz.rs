//! Cada pacote tem 20 ms de voz: Opus, um canal, 48 kHz.
use godot::prelude::*;
use nnnoiseless::DenoiseState;
use opus::{Application, Bitrate, Channels, Decoder, Encoder};

const TAXA: u32 = 48_000;
const QUADRO: usize = 960;

/// Estica ou encolhe o som de uma taxa para outra, em linha reta entre as amostras.
struct Conversor {
    resto: Vec<f32>,
    pos: f64,
}

impl Conversor {
    fn novo() -> Self {
        Self { resto: vec![], pos: 0.0 }
    }

    fn passar(&mut self, som: impl Iterator<Item = f32>, de: f64, para: f64, saida: &mut Vec<f32>) {
        self.resto.extend(som);
        let passo = de / para;
        while (self.pos as usize) + 1 < self.resto.len() {
            let i = self.pos as usize;
            let f = (self.pos - i as f64) as f32;
            saida.push(self.resto[i] * (1.0 - f) + self.resto[i + 1] * f);
            self.pos += passo;
        }
        let fora = (self.pos as usize).min(self.resto.len());
        self.resto.drain(..fora);
        self.pos -= fora as f64;
    }
}

/// A boca: recebe o que o microfone captou e devolve os pacotes prontos para mandar.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct PonteBoca {
    #[init(val = Encoder::new(TAXA, Channels::Mono, Application::Voip).ok())]
    opus: Option<Encoder>,
    #[init(val = DenoiseState::new())]
    limpa: Box<DenoiseState<'static>>,
    #[init(val = Conversor::novo())]
    conversor: Conversor,
    som: Vec<f32>,
    fala: f32,
    nivel: f32,
}

#[godot_api]
impl PonteBoca {
    #[func]
    fn preparar(&mut self, bits: i32) {
        if let Some(o) = self.opus.as_mut() {
            let _ = o.set_bitrate(Bitrate::Bits(bits));
            let _ = o.set_inband_fec(false);
        }
    }

    /// `ganho` é o volume do microfone. Cada item é {pacote, fala, nivel}: a chance de ser voz e o volume, de 0 a 1.
    #[func]
    fn ouvir(&mut self, som: PackedVector2Array, taxa: f64, ganho: f32) -> Array<Dictionary<Variant, Variant>> {
        self.conversor.passar(som.as_slice().iter().map(|v| (v.x + v.y) * 0.5 * ganho), taxa, TAXA as f64, &mut self.som);
        let mut pacotes = Array::new();
        let Some(opus) = self.opus.as_mut() else { return pacotes };
        while self.som.len() >= QUADRO {
            let mut limpo = [0f32; QUADRO];
            let mut fala = 0f32;
            for (k, parte) in self.som[..QUADRO].chunks(DenoiseState::FRAME_SIZE).enumerate() {
                // O redutor de ruído trabalha com números do tamanho de um i16.
                let entra: Vec<f32> = parte.iter().map(|s| s * 32768.0).collect();
                let i = k * DenoiseState::FRAME_SIZE;
                fala = fala.max(self.limpa.process_frame(&mut limpo[i..i + DenoiseState::FRAME_SIZE], &entra));
            }
            self.som.drain(..QUADRO);
            for s in limpo.iter_mut() {
                *s = (*s / 32768.0).clamp(-1.0, 1.0);
            }
            self.fala = fala;
            self.nivel = (limpo.iter().map(|s| s * s).sum::<f32>() / QUADRO as f32).sqrt();
            if let Ok(p) = opus.encode_vec_float(&limpo, 400) {
                let mut d: Dictionary<Variant, Variant> = Dictionary::new();
                d.set("pacote", &PackedByteArray::from(p.as_slice()));
                d.set("fala", self.fala);
                d.set("nivel", self.nivel);
                pacotes.push(&d);
            }
        }
        pacotes
    }
}

/// O ouvido: um para cada pessoa que fala.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
struct PonteOuvido {
    #[init(val = Decoder::new(TAXA, Channels::Mono).ok())]
    opus: Option<Decoder>,
    #[init(val = Conversor::novo())]
    conversor: Conversor,
}

#[godot_api]
impl PonteOuvido {
    /// Devolve o som do pacote na taxa pedida. Pacote estragado vira silêncio.
    #[func]
    fn abrir(&mut self, pacote: PackedByteArray, taxa: f64) -> PackedVector2Array {
        let mut som = [0f32; QUADRO * 6];
        let n = match self.opus.as_mut() {
            Some(o) => o.decode_float(pacote.as_slice(), &mut som, false).unwrap_or(0),
            None => 0,
        };
        let mut saida = Vec::with_capacity(n + 2);
        self.conversor.passar(som[..n].iter().copied(), TAXA as f64, taxa, &mut saida);
        saida.into_iter().map(|s| Vector2::new(s, s)).collect()
    }
}
