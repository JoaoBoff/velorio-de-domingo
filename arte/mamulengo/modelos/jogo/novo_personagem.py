"""Modelo comentado para criar um personagem novo no mesmo estilo.

Copie este arquivo, troque NOME e a função, e rode dentro desta pasta:

    blender --background --factory-startup --python-exit-code 1 --python novo_personagem.py

Saídas: glb/<nome>.glb, retratos/<nome>.png e blend/<nome>.blend.
Leia ESTILO.md antes: as decisões abaixo seguem as regras de lá.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *  # noqa: E402,F403
from elenco import pano, pele, tinta  # noqa: E402

NOME = 'padeiro'


def padeiro():
    # 1. PELE: madeira pintada e lascada. O nariz leva um tom mais vermelho que a pele.
    skin = pele('#d9956c', .65)
    cabelo = tinta('cabelo', '#3a2416', .5)

    # 2. CABEÇA: forma ('pera', 'longa', 'redonda', 'ovo', 'quadrada', 'pontuda') e uma semente
    #    nova, que muda o desenho das facetas.
    r = Rosto('pera', skin, zc=1.74, boca=-.355, larg=.40, abertura=.095, semente=131, facetas=80)
    r.orelhas(tam=1.05)
    r.nariz('batata', pele('#c4644c', .5), 1.1)

    # 3. OLHAR: pálpebra pesada faz o humor; um olho maior e uma sobrancelha mais alta dão vida.
    r.olhos(x=.18, z=.095, dz=.018, tam=((.115, .095), (.10, .082)), palpebra=.5, olhar=(.03, -.024))
    r.sobrancelhas([(-.04, .22), (-.18, .27), (-.33, .25)], [(.04, .26), (.18, .36), (.33, .30)], cabelo)
    r.bochechas(x=.36, z=-.09, r=.095)

    # 4. BOCA: sempre articulada, com dentes quadrados; um de ouro ou um faltando.
    r.boca(labio=tinta('labio', '#a2463c'), ouro=(2,), n=4, baixo=3)
    r.bigode('retorcido', cabelo, .85)
    mechas(r, cabelo, n=5, z0=.22, comp=.34, semente=4)

    # 5. CHAPÉU: sempre um pouco torto.
    algodao = pano('algodao', '#f1ecdf', 90, .35, .08)
    with parte('cabeca', 1600):
        faixa = torno('toca', [(0, 0), (.43, 0), (.43, .22), (.40, .25), (0, .25)], algodao)
        copa = ellipsoid('copa', (0, 0, .42), (.54, .50, .25), algodao, seg=48, rings=32)
        toca = sculpt('toca', [faixa, copa], algodao, voxel=.013, smooth=3)  # funde as partes, sem emenda
        carve(toca, 34, .022, seed=7)
        M = Matrix.Translation((0, .04, r.zc + .40)) @ rot_about((0, 0, 0), math.radians(11), 'Y')
        transform([toca], M)

    # 6. CORPO: forma ('saco', 'barriga', 'magro', 'pera') e tecido com trama, nunca cor lisa.
    camisa = fabric('listrada', '#2d74b8', weave=70, sheen=.4, mottled=.18, stripes=('#f4eee0', 38.0, 0))
    c = Corpo('barriga', camisa, pregas=.04, npleat=10, pescoco=skin)
    avental = pano('avental', '#e6dbc0', 60, .25, .22)
    with pintura(c.p):  # detalhes pintados: viram só textura
        decal(c.surf, poly([(-.22, .98), (.22, .98), (.27, .64), (.47, .56), (.47, .12), (-.47, .12), (-.47, .56),
                            (-.27, .64)]), avental, .030, 'avental', rings=26, seg=150)
        for s in (-1, 1):
            decal(c.surf, poly([(s * .15, .97), (s * .23, .97), (s * .36, 1.14), (s * .28, 1.16)]), avental, .034,
                  'alca')
        decal(c.surf, disc(-.22, .70, .10, .075, .4), tinta('farinha', '#fbf7ee', .05, .8), .046, 'farinha')
        decal(c.surf, disc(.20, .30, .07, .055, -.3), tinta('farinha', '#fbf7ee', .05, .8), .046, 'farinha')
    c.cinto(MAT['couro'], z=.28, raio=.042)

    # 7. ADEREÇO GRANDE: um objeto que conta quem é, visível por trás do ombro.
    pao = tinta('pao', '#c98536', .45, .55)
    with parte('tronco', 900) as peca:
        a, b = V((-.28, .50, .16)), V((-1.00, .34, 1.98))
        tube('baguete', [a, a.lerp(b, .55), b], [.085, .135, .085], pao, seg=28)
        with pintura(peca):
            for k in (.56, .68, .80, .91):
                ellipsoid('corte', a.lerp(b, k) + V((0, -.122, 0)), (.095, .022, .030),
                          tinta('miolo', '#f0d59a', .1), rot=(0, .55, 0), seg=16, rings=10)

    # 8. PIADA: uma placa curta, em português, que se lê de longe.
    with parte('tronco', 300):
        cyl('cabo', (.40, .50, .18), (1.02, .32, 1.86), .040, mat=MAT['cru'], seg=14)
    placa('tronco', (1.06, .28, 2.05), .82, .56, [('FIADO', .175, .055, MAT['letra']),
                                                  ('SÓ AMANHÃ', .092, -.13, MAT['tinta'])], giro=(0, .12, .06))

    # 9. BRAÇOS E PERNAS prontos do kit.
    bracos(c, camisa, skin, curta=True, grossura=1.05)
    pernas(tinta('calca', '#3a3f55', .9), 'chinelo', sapato=MAT['vermelho'], pele=skin)
    return c.ombro, r.zc, r.mt


if __name__ == '__main__':
    produzir(NOME, padeiro)
