"""Monta os sons do jogo a partir das gravações de fontes/ (todas CC0, ver CREDITOS.md).
Uso: python3 fazer_sons.py   (precisa de numpy, scipy e ffmpeg). Escreve em jogo/sons/*.ogg."""
import os, subprocess
import numpy as np
from scipy.signal import butter, sosfilt, resample_poly
AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.join(AQUI, '..', '..', 'jogo', 'sons')
R = 44100
sorte = np.random.default_rng(7)


def ler(nome, de=0.0, ate=None):
    b = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{AQUI}/fontes/{nome}.mp3', '-ac', '1', '-ar', str(R), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    x = np.frombuffer(b, np.float32).astype(float)
    x = x[int(de * R):None if ate is None else int(ate * R)]
    # Sem silêncio no começo, para o som sair junto com a imagem.
    alto = np.flatnonzero(np.abs(x) > 0.03 * np.abs(x).max())
    return x[max(0, alto[0] - 60):] if len(alto) and de == 0 else x


def tom(x, f):
    """f > 1 é mais agudo e mais curto."""
    return np.interp(np.arange(0, len(x) - 1, f), np.arange(len(x)), x)


def filtro(x, f, tipo='low'):
    return sosfilt(butter(2, f, tipo, fs=R, output='sos'), x)


def pontas(x, entra=0.003, sai=0.05):
    x = x.copy(); a, b = max(1, int(entra * R)), max(1, int(sai * R))
    x[:a] *= np.linspace(0, 1, a); x[-b:] *= np.linspace(1, 0, b) ** 1.5
    return x


def juntar(*partes):
    """partes: (quando, volume, som)"""
    y = np.zeros(max(int(q * R) + len(s) for q, _, s in partes))
    for q, v, s in partes:
        y[int(q * R):int(q * R) + len(s)] += v * s / (np.abs(s).max() + 1e-9)
    return y


def sala(x, tam=0.5, quanto=0.18):
    """Um eco curto de lona."""
    n = int(tam * R)
    cauda = filtro(sorte.normal(size=n) * np.exp(-6 * np.arange(n) / n), 3500)
    m = len(x) + n
    molhado = np.fft.irfft(np.fft.rfft(x, 2 * m) * np.fft.rfft(cauda, 2 * m))[:m]
    return np.pad(x, (0, n)) + quanto * molhado * np.abs(x).max() / (np.abs(molhado).max() + 1e-9)


def prato(seg=1.6):
    n = int(seg * R); t = np.arange(n) / R
    x = filtro(sorte.normal(size=n), 4200, 'high') * np.exp(-3.2 * t)
    for f in (3170, 4410, 5230, 6890, 8120):
        x += 0.14 * np.sin(2 * np.pi * f * t + sorte.random() * 6) * np.exp(-4 * t)
    return x


def coro(fontes, vozes, abre, seg=None):
    """Muita gente: a mesma voz em alturas, tempos e distâncias diferentes."""
    partes = []
    for k in range(vozes):
        x = tom(fontes[k % len(fontes)], sorte.uniform(0.80, 1.28))
        partes.append((sorte.random() * abre, sorte.uniform(0.35, 1.0), filtro(x, sorte.uniform(2200, 6500))))
    y = juntar(*partes)
    return pontas(y[:int(seg * R)] if seg else y, 0.01, 0.25)


def volta(x, emenda=0.6):
    """Emenda o fim no começo, para tocar sem parar."""
    n = int(emenda * R); a = np.linspace(0, 1, n)
    y = x[:-n].copy(); y[:n] = y[:n] * np.sqrt(a) + x[-n:] * np.sqrt(1 - a)
    return y


def gravar(nome, x, pico=0.8):
    x = x / np.abs(x).max()
    x = np.tanh(x * 1.15) / np.tanh(1.15) * pico
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(R), '-ac', '1', '-i', '-', '-map_metadata', '-1', '-fflags', '+bitexact', '-flags:a', '+bitexact', '-c:a', 'libvorbis', '-q:a', '2.5', f'{SAIDA}/{nome}.ogg'],
                   input=x.astype(np.float32).tobytes(), check=True)


# --- Cartas
for i in (1, 2, 3):
    gravar(f'carta_pega{i}', pontas(ler(f'card-slide-{i}')[:int(.22 * R)]), .5)
    gravar(f'carta_joga{i}', pontas(ler(f'card-place-{i}')[:int(.30 * R)]), .8)
    s, p = ler(f'card-slide-{i + 1}')[:int(.2 * R)], ler(f'card-place-{i}')[:int(.25 * R)]
    gravar(f'carta_vira{i}', pontas(juntar((0, .6, s), (.13, 1, tom(p, .85)))), .8)
gravar('baralho', pontas(ler('card-shuffle')[:int(1.5 * R)], sai=.2), .6)

# --- Roleta: o rufar cresce, cada fatia bate na seta e a parada leva prato.
n = int(.20 * R)
esteira = filtro(filtro(sorte.normal(size=n), 1800, 'high'), 8000) * np.exp(-26 * np.arange(n) / R)
caixa = pontas(juntar((0, .6, ler('caixa')[:n]), (0, 1, esteira)))  # a esteira de metal embaixo do tambor
partes, t = [], 0.0
while t < 3.55:
    partes.append((t, (0.25 + 0.75 * (t / 3.55) ** 1.6) * sorte.uniform(.75, 1), tom(caixa, sorte.uniform(.95, 1.05))))
    t += sorte.uniform(.046, .054)
gravar('tambor', sala(juntar(*partes), .3, .2), .6)
cat = ler('catraca')
estalos = [cat[i:i + int(.05 * R)] for i in (np.argmax(np.abs(cat)),)]
gravar('tique_roda', pontas(tom(estalos[0], .9), .0005, .02), .55)
gravar('roleta_para', sala(juntar((0, 1, caixa), (0, .7, tom(ler('impactWood_heavy_000'), .7)), (0, .75, prato()), (.05, .5, ler('tambourine-1'))), .5), .85)

# --- Plateia
bu = ler('boo'); risos = [ler(f'risada-{i}') for i in (1, 2, 3)]
palma = [ler(f'clap-{i}') for i in (1, 2, 3)]; plateia = ler('applause-1', .5)
for i in (1, 2, 3):
    gravar(f'vaia{i}', coro([bu], 3, .18), .7)
    gravar(f'riso{i}', coro([risos[i - 1], risos[i % 3]], 2, .15), .6)
    gravar(f'aplauso{i}', pontas(juntar(*[(k * .17 + sorte.random() * .05, sorte.uniform(.5, 1), tom(palma[k % 3], sorte.uniform(.85, 1.2))) for k in range(9)]), sai=.1), .6)
gravar('vaia_geral', sala(coro([bu], 16, .5), .5), .8)
gravar('riso_geral', sala(juntar((0, 1, coro(risos, 14, .6, 2.6)), (.1, .35, coro([ler('laugh-1')], 3, .5, 2.2))), .4), .8)
def palmas(seg, de=0): return pontas(plateia[int(de * R):int((de + seg) * R)], .15, min(1.6, seg * .5))
gravar('aplauso_geral', palmas(3.6), .8)
gravar('susto', sala(coro([ler('gasp-1')], 5, .12), .4), .7)
gravar('murmurio', volta(filtro(filtro(ler('crowd-1')[:int(9 * R)], 900), 120, 'high')), .5)

# --- Tomate e flor
for i, k in ((1, 1), (2, 3), (3, 5)):
    gravar(f'tomate{i}', pontas(juntar((0, 1, tom(ler(f'squish-{k}'), .8)), (0, .55, filtro(ler('splash-2')[:int(.5 * R)], 2500)))), .85)
gravar('voo', pontas(ler('whoosh-5'), sai=.04), .45)
gravar('flor', pontas(juntar((0, 1, tom(ler('tambourine-1'), 1.2)), (.02, .5, tom(ler('bell-3'), 1.5)))), .4)

# --- Mesa
for i in (0, 1, 2):
    gravar(f'pancada{i + 1}', pontas(tom(ler(f'impactWood_heavy_00{i}'), .8)[:int(.4 * R)]), .8)
martelo = ler('gavel-1')[:int(.5 * R)]
gravar('martelo', sala(juntar((0, .9, martelo), (.24, 1, martelo)), .4), .85)
sino = ler('bell-3')
gravar('sino', sala(juntar((0, .8, tom(sino, 1.1)), (.13, 1, tom(sino, 1.1))), .5, .1), .7)
gravar('relogio', pontas(ler('clock_tick-1')[:int(.12 * R)]), .5)
gravar('acabou_tempo', pontas(ler('apito-cai'), sai=.1), .5)
gravar('sobe', pontas(ler('apito-sobe'), sai=.08), .45)

# --- Festa. A lendária tem rufar, gongo, clarim e a plateia inteira.
gravar('vitoria', sala(juntar((0, 1, ler('trumpet-3')), (0, .5, prato(1.2)), (.25, .5, palmas(2.6, 4))), .5), .8)
gongo, gongo2 = tom(ler('gong-1'), .6), tom(ler('gong-2'), .5)
gravar('unica', sala(juntar((0, 1, gongo), (0, .5, prato(1.4)), (.15, .45, tom(sino, .75)), (.35, .45, tom(sino, 1.0)), (.55, .5, tom(sino, 1.5))), .7), .8)
gravar('lendaria', sala(juntar((0, 1, gongo), (0, .8, gongo2), (0, .6, prato(2.2)), (.25, .9, ler('trumpet-1')), (.6, .6, palmas(3.8, 7))), .8), .9)
gravar('podio', sala(juntar((0, 1, ler('trumpet-2')), (1.95, .6, prato(2)), (1.9, .8, palmas(4.5, 2))), .6), .85)
