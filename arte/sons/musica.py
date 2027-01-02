"""As músicas de fundo: a Marcha Fúnebre de Chopin (1839, domínio público) tocada como circo, boteco e capela.
O arranjo e a parte do meio foram escritos aqui, nota por nota. Os instrumentos são do FluidR3 GM (Frank Wen, licença MIT).

Uso: python3 musica.py   (precisa de fluidsynth, fluid-soundfont-gm, ffmpeg e numpy). Escreve em jogo/musicas/*.ogg.
Cada música é tocada duas vezes, e só a segunda volta é guardada: assim o eco do fim já está no começo, e ela repete sem emenda.
"""
import os
import struct
import subprocess
import sys
import tempfile
import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.join(AQUI, '..', '..', 'jogo', 'musicas')
FONTE = '/usr/share/sounds/sf2/FluidR3_GM.sf2'
R, PULSO = 44100, 480
NOTAS = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}


def alt(nome):
    """'Bb4' -> 70"""
    n = NOTAS[nome[0]] + (nome.count('#') - nome.count('b')) + 12 * (int(nome[-1]) + 1)
    return n


class Musica:
    def __init__(self, bpm, compassos, tempos=4, gingado=0.0):
        self.bpm, self.total, self.gingado, self.ev = bpm, compassos * tempos, gingado, []

    def instrumento(self, canal, programa, volume, lado=64, eco=50):
        self.ev += [(0, 0, bytes([0xC0 | canal, programa]))] + [(0, 0, bytes([0xB0 | canal, c, v])) for c, v in ((7, volume), (10, lado), (91, eco))]

    def nota(self, canal, t, dura, n, forca=90):
        # O contratempo atrasa um pouco: é o gingado.
        if self.gingado and abs(t % 1 - .5) < .01:
            t += self.gingado
        for volta in (0, 1):
            x = t + volta * self.total
            self.ev += [(round(x * PULSO), 2, bytes([0x90 | canal, n, max(1, min(127, int(forca)))])), (round((x + dura * .94) * PULSO), 1, bytes([0x80 | canal, n, 0]))]

    def linha(self, canal, t, texto, forca=90, oitava=0, curto=1.0):
        """'Bb4:1 -:0.5 C5:0.5' : nota ou pausa, e quantos tempos dura. Devolve onde parou."""
        for p in texto.split():
            n, d = p.split(':')
            d = float(d)
            if n != '-':
                self.nota(canal, t, d * curto, alt(n) + 12 * oitava, forca * (1.08 if t % 2 == 0 else .95))
            t += d
        return t

    def gravar(self, nome, volume):
        fim = max([round(self.total * 2 * PULSO)] + [t for t, _, _ in self.ev])
        corpo = b'\x00\xff\x51\x03' + struct.pack('>I', int(60e6 / self.bpm))[1:]
        antes = 0
        for t, _, e in sorted(self.ev, key=lambda x: x[:2]) + [(fim, 3, b'\xff\x2f\x00')]:
            d, v = t - antes, bytearray()
            v.append(d & 127)
            while d := d >> 7:
                v.insert(0, 128 | d & 127)
            corpo, antes = corpo + bytes(v) + e, t
        with tempfile.TemporaryDirectory() as pasta:
            mid, wav = f'{pasta}/m.mid', f'{pasta}/m.wav'
            open(mid, 'wb').write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, PULSO) + b'MTrk' + struct.pack('>I', len(corpo)) + corpo)
            subprocess.run(['fluidsynth', '-ni', '-q', '-g', '0.6', '-r', str(R), '-F', wav, FONTE, mid], check=True, stdout=subprocess.DEVNULL)
            b = subprocess.run(['ffmpeg', '-v', 'error', '-i', wav, '-ac', '2', '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        x = np.frombuffer(b, np.float32).reshape(-1, 2).astype(float)
        n = round(self.total * 60 / self.bpm * R)
        x = x[n:2 * n]
        x *= 10 ** (volume / 20) / np.sqrt((x ** 2).mean())
        x = np.tanh(x * 1.1) / 1.1
        os.makedirs(SAIDA, exist_ok=True)
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '2.5', f'{SAIDA}/{nome}.ogg'], input=x.astype(np.float32).tobytes(), check=True)
        print(nome, '%.1f s' % (len(x) / R), 'pico %.2f' % np.abs(x).max(), os.path.getsize(f'{SAIDA}/{nome}.ogg') // 1024, 'KB')


# O tema de Chopin, em si bemol menor: dois compassos que se repetem e a resposta.
TEMA = ['Bb4:1 Bb4:0.75 Bb4:0.25 Bb4:2', 'Db5:0.75 C5:0.25 C5:0.75 Bb4:0.25 Bb4:0.75 A4:0.25 Bb4:1']
RESPOSTA = ['Db5:1 Db5:0.75 Db5:0.25 Db5:2', 'F5:0.75 Eb5:0.25 Eb5:0.75 Db5:0.25 Db5:0.75 C5:0.25 Db5:1']
# A parte do meio, nossa: ré bemol maior, como se alguém contasse uma história boa do morto.
MEIO = ['Ab4:0.5 Db5:0.5 F5:1 Eb5:0.5 Db5:0.5 Bb4:1', 'Ab4:0.5 C5:0.5 Eb5:1 Db5:0.5 C5:0.5 Ab4:1', 'Gb4:0.5 Bb4:0.5 Db5:1 Gb5:0.5 F5:0.5 Eb5:1', 'F5:0.5 Eb5:0.5 Db5:0.5 C5:0.5 Db5:2',
        'Ab4:0.5 Db5:0.5 F5:1 Ab5:0.5 Gb5:0.5 F5:1', 'Eb5:0.5 F5:0.5 Gb5:1 F5:0.5 Eb5:0.5 C5:1', 'Db5:0.5 F5:0.5 Bb5:1 Ab5:0.5 Gb5:0.5 F5:1', 'F5:0.5 Eb5:0.5 C5:0.5 A4:0.5 Bb4:2']
ACORDES = {'Bbm': ('Bb2', 'F2', 'Db4 F4 Bb4'), 'Gb': ('Gb2', 'Db2', 'Db4 Gb4 Bb4'), 'Db': ('Db2', 'Ab2', 'Db4 F4 Ab4'), 'Ab': ('Ab2', 'Eb2', 'C4 Eb4 Ab4'), 'Ab7': ('Ab2', 'Eb2', 'C4 Eb4 Gb4'), 'F7': ('F2', 'C3', 'A3 Eb4 F4')}
# Dois acordes por compasso: 8 do tema, 4 da resposta, 4 do tema, 8 do meio.
HARMONIA = (['Bbm Gb', 'Bbm F7'] * 4 + ['Db Ab', 'Db Ab7'] * 2 + ['Bbm Gb', 'Bbm F7'] * 2
            + ['Db Bbm', 'Ab Ab7', 'Gb Gb', 'Ab7 Db', 'Db Bbm', 'Ab7 Ab7', 'Bbm Gb', 'F7 Bbm'])
MELODIA = TEMA * 4 + RESPOSTA * 2 + TEMA * 2 + MEIO


def acordes():
    for c, par in enumerate(HARMONIA):
        for k, a in enumerate(par.split()):
            yield c * 4 + k * 2, ACORDES[a]


def circo():
    """Bandinha: tuba no tempo, acordeão no contratempo, clarinete no tema, realejo no meio."""
    m = Musica(112, 24)
    m.instrumento(0, 58, 104, 58)
    m.instrumento(1, 21, 70, 84)
    m.instrumento(2, 71, 96, 48)
    m.instrumento(3, 9, 62, 30)
    m.instrumento(4, 82, 46, 96)
    m.instrumento(5, 57, 70, 74)
    for t, (b, q, a) in acordes():
        m.nota(0, t, .55, alt(b), 96)
        m.nota(0, t + 1, .5, alt(q), 82)
        for s in (.5, 1.5):
            for n in a.split():
                m.nota(1, t + s, .32, alt(n), 70)
        for s, n, f in ((0, 36, 74), (1, 38, 42), (.5, 42, 30), (1.5, 42, 30)):
            m.nota(9, t + s, .2, n, f)
    for c, l in enumerate(MELODIA):
        m.linha(2 if c < 8 or c >= 12 else 5, c * 4, l, 92, curto=.85)
        if 4 <= c < 8 or c >= 16:
            m.linha(3, c * 4, l, 66, 1, .5)
        if c % 4 == 3:
            for k in range(8):
                m.nota(9, c * 4 + 2 + k * .25, .1, 38, 26 + k * 5)
        if c % 8 == 0:
            m.nota(9, c * 4, 2, 49, 52)
    m.gravar('circo', -19)


def boteco():
    """Samba de fim de tarde: violão, cavaquinho, flauta, cuíca e pandeiro."""
    m = Musica(92, 24, gingado=.03)
    m.instrumento(0, 24, 96, 50, 30)
    m.instrumento(1, 25, 66, 88, 30)
    m.instrumento(2, 73, 88, 64)
    m.instrumento(3, 32, 84, 60, 20)
    m.instrumento(4, 22, 64, 40)
    for t, (b, q, a) in acordes():
        ns = [alt(n) for n in a.split()]
        m.nota(3, t, .8, alt(b) , 84)
        m.nota(3, t + 1, .7, alt(q), 96)
        for s in (.25, .75, 1.5):
            for k, n in enumerate(ns):
                m.nota(0, t + s + k * .012, .22, n, 62)
        for s in (0, .25, .5, .75, 1, 1.25, 1.5, 1.75):
            m.nota(9, t + s, .1, 54, 44 if s % .5 else 30)
            if s in (.25, .5, 1, 1.5, 1.75):
                for n in ns:
                    m.nota(1, t + s, .12, n + 12, 46 if s != .5 else 60)
        m.nota(9, t, .3, 64, 40)
        m.nota(9, t + 1, .3, 36, 60)
        for s in (.75, 1.5):
            m.nota(9, t + s, .1, 77, 36)
    for c, l in enumerate(MELODIA):
        # A melodia chega um tiquinho antes, como quem canta samba.
        m.linha(2 if c < 8 or c >= 16 else 4, c * 4, l, 84, 1 if c >= 16 or c < 8 else 0, .9)
        if c % 4 == 3:
            m.nota(9, c * 4 + 3, .3, 78, 46)
            m.nota(9, c * 4 + 3.5, .3, 79, 46)
    m.gravar('boteco', -20)


def capela():
    """Órgão desafinado de propósito, sino e um coro com sono."""
    m = Musica(66, 16)
    m.instrumento(0, 19, 74, 64, 90)
    m.instrumento(1, 52, 60, 70, 100)
    m.instrumento(2, 20, 84, 54, 90)
    m.instrumento(3, 14, 60, 90, 100)
    ordem = list(range(0, 4)) + list(range(8, 12)) + list(range(16, 24))
    for c, qual in enumerate(ordem):
        for k, a in enumerate(HARMONIA[qual].split()):
            b, _, ac = ACORDES[a]
            m.nota(0, c * 4 + k * 2, 1.95, alt(b), 74)
            for n in ac.split():
                m.nota(0, c * 4 + k * 2, 1.9, alt(n), 46)
                if c >= 4:
                    m.nota(1, c * 4 + k * 2 + .06, 1.9, alt(n), 58)
        m.linha(2, c * 4, MELODIA[qual], 74)
        if c % 2 == 0:
            m.nota(3, c * 4, 4, alt('Bb3' if qual < 8 or qual > 15 else 'Db4'), 62)
    # O organista troca o dedo uma vez por volta.
    m.nota(2, 15 * 4 + 1.5, .3, alt('B4'), 60)
    m.gravar('capela', -21)


def menu():
    """Valsinha de caixinha de música para a tela de entrada: violão, acordeão ao fundo e a caixinha cantando."""
    m = Musica(104, 32, tempos=3)
    m.instrumento(0, 24, 78, 52, 60)
    m.instrumento(1, 21, 44, 84, 70)
    m.instrumento(2, 10, 92, 60, 80)
    m.instrumento(3, 32, 74, 64, 30)
    m.instrumento(4, 71, 62, 44, 70)
    a = ['Db', 'Db', 'Bbm', 'Bbm', 'Gb', 'Gb', 'Ab7', 'Ab7', 'Db', 'Db', 'Bbm', 'Bbm', 'Gb', 'Ab7', 'Db', 'Ab7',
         'Bbm', 'Bbm', 'F7', 'F7', 'Bbm', 'Gb', 'F7', 'F7', 'Gb', 'Gb', 'Db', 'Bbm', 'Gb', 'Ab7', 'Db', 'Ab7']
    # A melodia é nossa. No compasso 17 o clarinete lembra, de longe, o começo da marcha.
    l = ['F5:2 Ab5:1', 'Ab5:1.5 Gb5:0.5 F5:1', 'F5:2 Db5:1', 'Bb4:3', 'Bb4:1 Db5:1 Gb5:1', 'Gb5:1.5 F5:0.5 Eb5:1', 'Eb5:2 C5:1', 'Ab4:3',
         'F5:2 Ab5:1', 'Bb5:1.5 Ab5:0.5 F5:1', 'Db5:1 F5:1 Ab5:1', 'F5:3', 'Gb5:1 F5:1 Eb5:1', 'C5:1 Eb5:1 Gb5:1', 'F5:1.5 Eb5:0.5 Db5:1', 'C5:1 -:2',
         'Bb4:1 Bb4:0.75 Bb4:0.25 Bb4:1', 'Db5:1 C5:1 Bb4:1', 'A4:1 C5:1 Eb5:1', 'Eb5:1 C5:1 A4:1', 'Bb4:1 Db5:0.75 Db5:0.25 F5:1', 'Gb5:1 F5:1 Db5:1', 'C5:1.5 Db5:0.5 C5:1', 'A4:3',
         'Bb5:2 Gb5:1', 'Gb5:1 Ab5:1 Bb5:1', 'Ab5:2 F5:1', 'Db5:1 F5:1 Ab5:1', 'Gb5:1.5 F5:0.5 Eb5:1', 'Eb5:1 C5:1 Ab4:1', 'Db5:3', '-:3']
    for c, (nome, linha) in enumerate(zip(a, l)):
        b, q, ac = ACORDES[nome]
        t, ns = c * 3, [alt(n) for n in ac.split()]
        m.nota(3, t, 1.6, alt(b if c % 2 == 0 else q), 70)
        for k, s in enumerate((0, .5, 1, 1.5, 2, 2.5)):
            m.nota(0, t + s, 1.2, ([alt(b) + 12] + ns + ns[1::-1])[k], 58 if k else 66)
        if c >= 8:
            for n in ns:
                m.nota(1, t, 2.95, n, 46)
        meio = 16 <= c < 24
        m.linha(4 if meio else 2, t, linha, 70 if meio else 78, 0 if meio else 1)
        if meio:
            m.linha(2, t, ' '.join(f'{x.split(":")[0]}:{x.split(":")[1]}' for x in linha.split()[:1]), 50, 1)
    m.gravar('menu', -21)


if __name__ == '__main__':
    for f in (circo, boteco, capela, menu):
        if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]:
            f()
