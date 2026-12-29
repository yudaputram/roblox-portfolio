"""Aset low-poly untuk demo: pedang, boneka latihan, arena, item toko, kios, boss, telur, dan pet.

Pakai: blender -b --factory-startup -P tools/blender/aset.py -- <folder hasil> [render <pedang|boneka|arena|toko|boss|pet>]
Tanpa "render": tulis aset.glb ke folder hasil dan data mesh yang dibaca game ke src/assets.

Koordinat ditulis dalam sumbu Roblox (stud, Y atas, depan = -Z). Titik nol setiap aset sama dengan
titik nol part logikanya di src/server, jadi mesh dipasang tanpa geseran.
"""
import json
import os
import random
import sys
from math import cos, pi, radians, sin, tau

import bmesh
import bpy
from mathutils import Color, Matrix, Vector

ARG = sys.argv[sys.argv.index("--") + 1 :]
HASIL = ARG[0]
DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "src", "assets")
KE_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

BAJA, BAJA_TERANG, EMAS = (0.70, 0.75, 0.82), (0.88, 0.91, 0.95), (0.86, 0.66, 0.26)
KAYU, KAYU_TUA, KULIT = (0.56, 0.38, 0.22), (0.36, 0.23, 0.14), (0.30, 0.17, 0.11)
KARUNG, TALI, JERAMI = (0.80, 0.65, 0.40), (0.62, 0.46, 0.26), (0.93, 0.79, 0.42)
MERAH, MERAH_TUA, PUTIH, GELAP = (0.74, 0.18, 0.15), (0.50, 0.10, 0.10), (0.94, 0.92, 0.86), (0.14, 0.11, 0.10)
BATU, BATU_TUA = (0.60, 0.60, 0.62), (0.36, 0.36, 0.40)
EMAS_TERANG, BIRU, BIRU_TUA = (0.98, 0.82, 0.38), (0.22, 0.52, 0.80), (0.13, 0.30, 0.52)
PERUNGGU, PERUNGGU_TUA, KARAT = (0.62, 0.42, 0.22), (0.38, 0.25, 0.15), (0.30, 0.52, 0.47)
TEBING, TEBING_TUA = (0.40, 0.41, 0.47), (0.25, 0.26, 0.31)
DAUN, DAUN_TUA, KRIM = (0.45, 0.72, 0.34), (0.25, 0.48, 0.26), (0.95, 0.90, 0.76)
UNGU, UNGU_TUA, KARANG = (0.52, 0.42, 0.72), (0.31, 0.24, 0.47), (0.88, 0.47, 0.38)


class Bentuk:
    """Kumpulan muka datar; warna disimpan per muka supaya sudut low-poly tetap tegas."""

    def __init__(self):
        self.bm = bmesh.new()
        self.warna = self.bm.loops.layers.float_color.new("Col")

    def tambah(self, titik, muka, warna, letak=Matrix()):
        """warna: satu untuk semua muka, atau daftar sepanjang muka."""
        v = [self.bm.verts.new(letak @ Vector(t)) for t in titik]
        for m, w in zip(muka, warna if isinstance(warna, list) else [warna] * len(muka)):
            f = self.bm.faces.new([v[i] for i in m])
            for loop in f.loops:
                loop[self.warna] = (*w, 1)

    def cincin(self, irisan, warna, letak=Matrix(), sisi=8, putar=0.0):
        """irisan = [(y, radius x, radius z)] dari bawah ke atas; radius 0 menutup jadi ujung lancip."""
        titik, baris = [], []
        for y, rx, rz in irisan:
            n = 1 if rx == 0 else sisi
            baris.append(range(len(titik), len(titik) + n))
            titik += [(rx * cos(tau * i / sisi + putar), y, rz * sin(tau * i / sisi + putar)) for i in range(n)]
        muka = []
        for a, b in zip(baris, baris[1:]):
            for i in range(sisi):
                j = (i + 1) % sisi
                if len(a) == 1:
                    muka.append((a[0], b[i], b[j]))
                elif len(b) == 1:
                    muka.append((a[i], b[0], a[j]))
                else:
                    muka.append((a[i], b[i], b[j], a[j]))
        if len(baris[0]) > 1:
            muka.append(tuple(baris[0]))
        if len(baris[-1]) > 1:
            muka.append(tuple(reversed(baris[-1])))
        self.tambah(titik, muka, warna, letak)

    def balok(self, ukuran, pos, warna, rot=(0, 0, 0), serong=0.05):
        t = bmesh.new()
        bmesh.ops.create_cube(t, size=1)
        for v in t.verts:
            v.co = Vector([a * b for a, b in zip(v.co, ukuran)])
        bmesh.ops.bevel(t, geom=t.edges[:], offset=min(serong, min(ukuran) * 0.3), segments=1, affect="EDGES")
        t.verts.index_update()
        self.tambah([v.co for v in t.verts], [[v.index for v in f.verts] for f in t.faces], warna, letak(pos, rot))
        t.free()


def letak(pos=(0, 0, 0), rot=(0, 0, 0)):
    x, y, z = (radians(r) for r in rot)
    return Matrix.Translation(pos) @ Matrix.Rotation(y, 4, "Y") @ Matrix.Rotation(x, 4, "X") @ Matrix.Rotation(z, 4, "Z")


def gelang(b, y, rx, rz, tebal, warna, posisi=Matrix(), sisi=10):
    b.cincin([(y - tebal, rx, rz), (y, rx + tebal, rz + tebal), (y + tebal, rx, rz)], warna, posisi, sisi)


def pedang():
    b = Bentuk()
    depan = letak(rot=(-90, 0, 0))  # sumbu Y cincin menjadi -Z
    b.cincin([(-0.5, 0.13, 0.15), (0.6, 0.13, 0.15)], KULIT, depan)
    for i in range(4):
        gelang(b, -0.35 + i * 0.25, 0.13, 0.15, 0.035, TALI, depan, 8)
    b.cincin([(-0.82, 0.1, 0.1), (-0.66, 0.22, 0.22), (-0.5, 0.1, 0.1)], EMAS, depan)
    b.balok((0.3, 0.9, 0.26), (0, 0, -0.68), EMAS)
    for s in (1, -1):
        b.balok((0.26, 0.42, 0.22), (0, s * 0.6, -0.76), EMAS, (s * 24, 0, 0))
    # Bilah: tulang tengah tebal, mata pisau tipis berwarna lebih terang di kedua sisi.
    irisan = [(0.085, 0), (0.06, 0.62), (0, 1), (-0.06, 0.62), (-0.085, 0), (-0.06, -0.62), (0, -1), (0.06, -0.62)]
    titik = [(x, y * l, z) for z, l in ((-0.78, 0.27), (-3.5, 0.23)) for x, y in irisan] + [(0, 0, -4.35)]
    muka, warna = [tuple(range(8))], [BAJA]
    for i in range(8):
        j = (i + 1) % 8
        muka += [(i, j, j + 8, i + 8), (i + 8, j + 8, 16)]
        warna += [BAJA_TERANG if i in (1, 2, 5, 6) else BAJA] * 2
    b.tambah(titik, muka, warna)
    return b


def badan(kain, kain_tua, penyerang):
    b = Bentuk()
    b.cincin([(-3.0, 0.32, 0.32), (-0.6, 0.26, 0.26)], KAYU_TUA)
    for sudut in (45, 135):
        b.balok((2.6, 0.28, 0.4), (0, -2.86, 0), KAYU, (0, sudut, 0))
    b.cincin(
        [(-0.85, 0.35, 0.3), (-0.7, 0.8, 0.55), (-0.1, 0.98, 0.64), (0.8, 1.05, 0.66), (1.35, 0.85, 0.56), (1.6, 0.35, 0.32)],
        kain, sisi=10, putar=pi / 10,
    )
    gelang(b, -0.35, 0.92, 0.62, 0.08, KULIT if penyerang else TALI)
    gelang(b, 1.5, 0.5, 0.4, 0.08, TALI)
    if penyerang:
        b.balok((0.42, 0.36, 0.12), (0, -0.35, -0.68), EMAS)
        for s in (1, -1):  # selempang silang
            b.balok((0.24, 1.75, 0.1), (0, 0.45, -0.62), kain_tua, (0, 0, s * 38))
            b.cincin([(0, 0.52, 0.48), (0.22, 0.42, 0.4), (0.4, 0, 0)], BAJA, letak((s * 0.98, 1.0, 0), (0, 0, -s * 18)))
        b.balok((0.9, 0.36, 0.36), (-1.4, 0.95, 0), KAYU)
        gelang(b, 0, 0.2, 0.2, 0.06, TALI, letak((-1.65, 0.95, 0), (0, 0, 90)), 8)
    else:
        b.balok((4.4, 0.38, 0.38), (0, 0.95, 0), KAYU)
        for s in (1, -1):
            gelang(b, 0, 0.23, 0.23, 0.07, TALI, letak((s * 1.75, 0.95, 0), (0, 0, 90)), 8)
            for i in range(5):  # jerami keluar dari ujung lengan
                b.cincin([(0, 0.09, 0.09), (0.45, 0, 0)], JERAMI,
                         letak((s * 2.15, 0.95, 0), (25 * sin(tau * i / 5), 0, -s * 90 + 25 * cos(tau * i / 5))), 5)
        # Papan sasaran di dada: lingkaran makin kecil makin ke depan.
        for r, z, warna in ((0.62, -0.72, MERAH), (0.42, -0.75, PUTIH), (0.22, -0.78, MERAH)):
            b.cincin([(0, r, r), (0.08, r, r)], warna, letak((0, 0.55, z), (-90, 0, 0)), 14)
    return b


def kepala(penyerang):
    b = Bentuk()
    b.cincin([(-0.62, 0.3, 0.3), (-0.45, 0.52, 0.5), (0.05, 0.64, 0.6), (0.42, 0.5, 0.48), (0.62, 0.2, 0.2)], KARUNG, sisi=10)
    for s in (1, -1):  # mata jahitan silang
        for miring in (45, -45):
            b.balok((0.07, 0.3, 0.06), (s * 0.24, 0.08, -0.61), GELAP, (0, s * -14, miring), 0.01)
    b.balok((0.46, 0.05, 0.06), (0, -0.24, -0.57), GELAP, serong=0.01)
    if penyerang:
        b.cincin([(0.2, 0.74, 0.7), (0.34, 0.72, 0.68), (0.62, 0.55, 0.52), (0.82, 0, 0)], BAJA, sisi=10)
        gelang(b, 0.24, 0.7, 0.67, 0.07, BAJA_TERANG)
        b.balok((0.14, 0.5, 0.08), (0, 0.06, -0.72), BAJA_TERANG)
        for i in range(4):  # jambul
            b.balok((0.14, 0.34, 0.3), (0, 0.92 - 0.05 * i * i, -0.24 + 0.24 * i), MERAH, (18 * i, 0, 0))
    else:
        for i in range(6):
            b.cincin([(0, 0.08, 0.08), (0.42, 0, 0)], JERAMI,
                     letak((0, 0.56, 0), (28 * sin(tau * i / 6), 0, 28 * cos(tau * i / 6))), 5)
    return b


def lengan():
    b = Bentuk()
    b.cincin([(-1.0, 0.2, 0.2), (0.95, 0.24, 0.24)], KAYU)
    b.cincin([(-0.72, 0.27, 0.27), (0.0, 0.32, 0.32)], KULIT)
    for y in (-0.62, -0.1):
        gelang(b, y, 0.28, 0.28, 0.05, TALI, sisi=8)
    b.cincin([(-1.2, 0.2, 0.2), (-1.0, 0.27, 0.27), (-0.8, 0.2, 0.2)], KARUNG)
    return b


def lantai(radius=20, cincin=((0, 3, 6), (3, 7, 12), (7, 11.2, 18), (11.2, 15.6, 24), (15.6, 19.6, 30)),
           celah_batu=BATU_TUA, tengah=MERAH_TUA, selingan=(0.56, 0.53, 0.50), ubin=BATU):
    b, acak = Bentuk(), random.Random(7)
    b.cincin([(0, radius, radius), (0.03, radius, radius)], celah_batu, sisi=40)
    for k, (r0, r1, n) in enumerate(cincin):
        for i in range(n):
            a0, a1 = tau * (i + 0.5 * (k % 2)) / n, tau * (i + 1 + 0.5 * (k % 2)) / n
            celah = 0.07
            bawah = [(r, a) for r, a in ((r0 + celah, a0), (r1 - celah, a0), (r1 - celah, a1), (r0 + celah, a1))]
            titik = []
            for y, susut in ((0.03, 0), (0.09, 0.05)):
                for r, a in bawah:
                    arah = 1 if a == a0 else -1
                    r2 = r + (susut if r < (r0 + r1) / 2 else -susut)
                    a2 = a + arah * (celah + susut) / max(r2, 0.6)
                    titik.append((r2 * cos(a2), y, r2 * sin(a2)))
            terang = acak.uniform(0.86, 1.08)
            dasar = tengah if k == 0 else selingan if (i + k) % 5 == 0 else ubin
            warna = tuple(min(c * terang, 1) for c in dasar)
            b.tambah(titik, [(7, 6, 5, 4), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], warna)
    return b


def pagar():
    """Satu ruas, 6,28 stud ke arah X; 20 ruas menutup lingkaran beradius 20."""
    b = Bentuk()
    b.cincin([(0, 0.36, 0.36), (2.7, 0.3, 0.3), (3.05, 0, 0)], KAYU_TUA, letak((-3.14, 0, 0)))
    for y, miring in ((1.1, 0.8), (2.15, -1.0)):
        b.balok((6.4, 0.34, 0.2), (0, y, 0), KAYU, (0, 0, miring))
        gelang(b, y, 0.34, 0.34, 0.07, TALI, letak((-3.14, 0, 0)), 8)
    return b


def panji():
    b = Bentuk()
    b.cincin([(0, 0.7, 0.7), (0.35, 0.55, 0.55)], BATU_TUA)
    b.cincin([(0.3, 0.16, 0.16), (9.2, 0.12, 0.12)], KAYU_TUA)
    b.cincin([(9.1, 0.12, 0.12), (9.4, 0.28, 0.28), (9.95, 0, 0)], EMAS)
    b.balok((2.9, 0.18, 0.18), (0, 8.6, -0.25), KAYU)
    # Kain bergelombang: tiga lipatan, ujung bawah bercabang.
    x = [-1.2, -0.4, 0.4, 1.2]
    z = [-0.42, -0.26, -0.42, -0.26]
    bawah = [3.4, 4.2, 4.2, 3.4]
    for i in range(3):
        for y0, y1, warna in ((None, 8.0, MERAH), (8.0, 8.55, EMAS)):
            ya, yb = (bawah[i], bawah[i + 1]) if y0 is None else (y0, y0)
            t = [(x[i], ya, z[i]), (x[i + 1], yb, z[i + 1]), (x[i + 1], y1, z[i + 1]), (x[i], y1, z[i])]
            t += [(a, c, d + 0.06) for a, c, d in t]
            b.tambah(t, [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], warna)
    b.balok((1.0, 1.0, 0.06), (0, 6.3, -0.44), PUTIH, (0, 0, 45), 0.02)
    b.balok((0.55, 0.55, 0.06), (0, 6.3, -0.48), EMAS, (0, 0, 45), 0.02)
    return b


def tong():
    b = Bentuk()
    b.cincin([(0, 0.85, 0.85), (0.7, 1.08, 1.08), (1.7, 1.08, 1.08), (2.4, 0.85, 0.85)], KAYU, sisi=12)
    for y, r in ((0.45, 1.0), (1.95, 1.0)):
        gelang(b, y, r, r, 0.07, BAJA, sisi=12)
    b.cincin([(2.38, 0.74, 0.74), (2.44, 0.74, 0.74)], KAYU_TUA, sisi=12)
    return b


def sepatu():
    """Titik nol = LeftFootAttachment: telapak kaki, ujung kaki ke arah -Z. Kiri dan kanan sama."""
    b = Bentuk()
    b.balok((1.06, 0.2, 1.5), (0, 0.0, -0.16), PUTIH, serong=0.08)
    b.balok((1.0, 0.5, 1.4), (0, 0.32, -0.16), MERAH, serong=0.16)
    b.balok((0.98, 0.22, 0.5), (0, 0.2, -0.66), PUTIH, serong=0.08)
    b.cincin([(0.45, 0.5, 0.52), (1.15, 0.52, 0.54), (1.3, 0.6, 0.62), (1.42, 0.52, 0.54)], MERAH_TUA,
             letak((0, 0, 0.02)), 10)
    for i in range(3):  # tali di punggung kaki
        b.balok((0.62, 0.07, 0.12), (0, 0.6 + 0.02 * i, -0.62 + 0.18 * i), EMAS_TERANG, serong=0.02)
    for s in (1, -1):  # sayap: tiga bulu, makin ke atas makin panjang
        for i in range(3):
            b.balok((0.09, 0.2, 0.62 + 0.2 * i), (s * 0.62, 0.62 + 0.21 * i, 0.38 + 0.1 * i),
                    EMAS_TERANG if i % 2 == 0 else EMAS, (22 + 8 * i, s * 12, 0), 0.04)
    return b


def pegas():
    """Titik nol = BodyBackAttachment: permukaan punggung, +Z menjauhi badan."""
    b = Bentuk()
    poros = letak((0, 0, 0.72))
    b.balok((1.0, 1.7, 0.16), (0, 0, 0.1), KULIT, serong=0.06)
    for s in (1, -1):
        b.balok((0.2, 1.9, 0.12), (s * 0.34, 0, 0.18), TALI, serong=0.03)
    for y in (-0.95, 0.95):
        b.cincin([(y - 0.1, 0.56, 0.56), (y + 0.1, 0.56, 0.56)], BIRU_TUA, poros, 12)
        gelang(b, y, 0.54, 0.54, 0.06, BAJA_TERANG, poros, 12)
    # Tabung bersisi 6 yang mengikuti heliks.
    ruas, sisi, jari, tebal = 12, 6, 0.4, 0.085
    n = int(4.5 * ruas)
    titik, muka, warna = [], [], []
    for k in range(n + 1):
        a = tau * k / ruas
        for i in range(sisi):
            c = tau * i / sisi
            r = jari + tebal * cos(c)
            titik.append((r * cos(a), -0.86 + 1.72 * k / n + tebal * sin(c), 0.72 + r * sin(a)))
    for k in range(n):
        for i in range(sisi):
            j = (i + 1) % sisi
            muka.append((k * sisi + i, k * sisi + j, (k + 1) * sisi + j, (k + 1) * sisi + i))
            warna.append(BIRU if i < sisi // 2 else BAJA_TERANG)
    b.tambah(titik, muka, warna)
    return b


def mahkota():
    """Titik nol = HatAttachment: puncak kepala. Lingkarnya melebihi kepala supaya muat di atas rambut."""
    b = Bentuk()
    sisi, luar, dalam = 16, 0.78, 0.66
    titik, muka, warna = [], [], []
    for i in range(sisi):
        a = tau * i / sisi
        tinggi = 0.72 if i % 2 == 0 else 0.32
        for y, r in ((-0.2, luar), (tinggi, luar + 0.1), (-0.2, dalam), (tinggi, dalam + 0.1)):
            titik.append((r * cos(a), y, r * sin(a)))
    for i in range(sisi):
        p, q = i * 4, (i + 1) % sisi * 4
        muka += [(p, q, q + 1, p + 1), (p + 2, p + 3, q + 3, q + 2), (p + 1, q + 1, q + 3, p + 3), (p, p + 2, q + 2, q)]
        warna += [EMAS_TERANG if i % 2 else EMAS, EMAS, EMAS_TERANG, EMAS]
    b.tambah(titik, muka, warna)
    gelang(b, -0.14, luar, luar, 0.07, EMAS_TERANG, sisi=16)
    for i in range(0, sisi, 2):  # bola emas di tiap ujung, permata di bawahnya
        a = tau * i / sisi
        b.cincin([(-0.09, 0, 0), (0, 0.09, 0.09), (0.09, 0, 0)], EMAS_TERANG,
                 letak(((luar + 0.05) * cos(a), 0.78, (luar + 0.05) * sin(a))), 6)
        b.cincin([(-0.12, 0, 0), (0, 0.1, 0.1), (0.12, 0, 0)], MERAH if i % 4 == 0 else BIRU,
                 letak(((luar + 0.04) * cos(a), 0.14, (luar + 0.04) * sin(a))), 6)
    return b


def kios():
    """Muka kios ke arah -Z. Permukaan meja di y = 3.2, tempat ShopDisplay menaruh contoh item."""
    b = Bentuk()
    acak = random.Random(3)
    b.balok((10, 0.3, 5), (0, 0.15, 0), KAYU_TUA)
    for i in range(9):  # papan depan meja
        b.balok((1.0, 2.5, 0.2), (-4.2 + 1.05 * i, 1.55, -1.7), KAYU if i % 2 else (0.62, 0.43, 0.26), serong=0.04)
    b.balok((9.8, 0.3, 1.9), (0, 3.05, -1.2), KAYU_TUA, serong=0.08)
    for x in (-4.7, 4.7):
        for z, tinggi in ((-2.1, 7.0), (2.1, 8.0)):
            b.balok((0.42, tinggi, 0.42), (x, tinggi / 2, z), KAYU_TUA)
    b.balok((9.4, 6.4, 0.2), (0, 3.4, 2.1), KAYU)
    for y in (4.5, 6.0):  # rak belakang berisi barang acak
        b.balok((8.8, 0.18, 0.9), (0, y, 1.6), KAYU_TUA, serong=0.03)
        for i in range(7):
            x, warna = -3.7 + 1.23 * i, acak.choice((MERAH, BIRU, EMAS, KULIT, BIRU_TUA))
            if acak.random() < 0.5:
                b.balok((0.7, 0.6, 0.55), (x, y + 0.39, 1.6), warna, (0, acak.uniform(-12, 12), 0))
            else:
                b.cincin([(0, 0.24, 0.24), (0.42, 0.3, 0.3), (0.6, 0.12, 0.12), (0.8, 0.15, 0.15)], warna,
                         letak((x, y + 0.09, 1.6)), 8)
    for i in range(10):  # tenda bergaris, miring turun ke depan
        x, warna = -5.0 + 1.11 * i, MERAH if i % 2 == 0 else PUTIH
        b.balok((1.11, 0.16, 6.0), (x, 7.6, -0.4), warna, (-13, 0, 0), 0.02)
        b.cincin([(-0.7, 0, 0), (0, 0.55, 0.07)], warna, letak((x, 6.93, -3.3)), 8)
    b.balok((3.6, 0.3, 0.3), (0, 7.7, -2.2), KAYU_TUA)
    for r, z, warna in ((1.25, -2.45, EMAS), (1.0, -2.62, EMAS_TERANG)):  # papan nama berbentuk koin
        b.cincin([(0, r, r), (0.2, r, r)], warna, letak((0, 8.6, z), (-90, 0, 0)), 20)
    b.balok((0.8, 0.8, 0.12), (0, 8.6, -2.85), EMAS, (0, 0, 45), 0.04)
    return b


def badan_boss():
    """Lonceng perunggu retak di atas pinggang batu. Titik nol = sendi pinggang, 2,8 stud dari lantai."""
    b = Bentuk()
    b.cincin([(-0.75, 1.3, 1.1), (0.1, 1.7, 1.4)], TEBING_TUA, sisi=8)
    b.cincin([(-0.35, 2.75, 2.45), (-0.05, 2.85, 2.55), (0.35, 2.5, 2.2)], PERUNGGU_TUA, sisi=14)
    b.cincin([(0.35, 2.5, 2.2), (1.3, 2.12, 1.86), (2.6, 1.9, 1.66), (3.5, 1.78, 1.55), (4.1, 1.3, 1.15), (4.35, 0.6, 0.6)],
             PERUNGGU, sisi=14)
    gelang(b, 0.95, 2.24, 1.97, 0.1, EMAS, sisi=14)
    gelang(b, 3.0, 1.85, 1.62, 0.1, KARAT, sisi=14)
    # Retakan di dada: potongan gelap yang menyempit ke atas.
    for x, y, lebar, tinggi, putar in ((0.35, 1.35, 0.3, 0.8, 18), (0.12, 1.95, 0.24, 0.75, -22), (0.3, 2.5, 0.16, 0.6, 16)):
        b.balok((lebar, tinggi, 0.3), (x, y, -1.86 + (y - 1.35) * 0.13), GELAP, (0, 0, putar), 0.03)
    for s in (1, -1):
        b.cincin([(-0.7, 0.55, 0.6), (-0.1, 1.05, 1.0), (0.45, 0.85, 0.85), (0.75, 0.35, 0.4)], TEBING,
                 letak((s * 2.35, 3.75, 0), (0, 20, s * -14)), 7)
        b.balok((0.7, 0.18, 1.5), (s * 2.4, 4.35, 0), KARAT, (0, 0, s * -20))
    return b


def kepala_boss():
    b = Bentuk()
    b.cincin([(-0.2, 0.6, 0.6), (0.2, 0.95, 0.9), (0.95, 1.05, 0.98), (1.5, 0.8, 0.78), (1.75, 0.35, 0.35)], TEBING, sisi=7, putar=pi / 14)
    b.balok((1.9, 0.34, 0.5), (0, 1.12, -0.78), TEBING_TUA, (-12, 0, 0), 0.1)
    b.balok((1.15, 0.42, 0.4), (0, 0.2, -0.78), TEBING_TUA, (8, 0, 0), 0.1)
    for s in (1, -1):  # palang gantungan lonceng, terbaca sebagai tanduk
        b.balok((0.34, 1.2, 0.4), (s * 0.95, 1.7, 0.05), PERUNGGU, (0, 0, s * -24), 0.08)
        b.balok((0.42, 0.24, 0.5), (s * 1.2, 2.25, 0.05), EMAS, (0, 0, s * -24), 0.06)
    return b


def lengan_boss(palu):
    """Tergantung ke -Y dari bahu. Lengan kanan berujung palu lonceng."""
    b = Bentuk()
    b.cincin([(0.35, 0.3, 0.35), (0, 0.68, 0.7), (-1.6, 0.52, 0.55), (-2.0, 0.4, 0.42)], TEBING, sisi=7)
    b.cincin([(-1.8, 0.55, 0.58), (-2.6, 0.82, 0.8), (-3.7, 0.7, 0.7), (-3.95, 0.5, 0.5)], TEBING_TUA, sisi=7, putar=0.3)
    gelang(b, -3.45, 0.74, 0.74, 0.12, KARAT, sisi=9)
    if not palu:
        b.balok((1.25, 1.15, 1.2), (0, -4.35, -0.05), TEBING, serong=0.22)
        b.balok((1.3, 0.3, 0.5), (0, -4.65, -0.5), TEBING_TUA, serong=0.08)
        return b
    b.balok((0.5, 1.1, 0.5), (0, -4.1, 0), KAYU_TUA)
    tidur = letak((0, -5.05, 0), (90, 0, 0))
    b.cincin([(-1.75, 0.85, 0.85), (-1.55, 1.22, 1.22), (-0.6, 0.98, 0.98), (0.6, 0.98, 0.98), (1.55, 1.22, 1.22), (1.75, 0.85, 0.85)],
             PERUNGGU, tidur, 12)
    for y in (-0.6, 0.6):
        gelang(b, y, 1.0, 1.0, 0.1, EMAS, tidur, 12)
    return b


def kaki_boss():
    b = Bentuk()
    b.cincin([(0.3, 0.5, 0.5), (0, 0.78, 0.78), (-1.5, 0.66, 0.7), (-2.2, 0.85, 0.85)], TEBING_TUA, sisi=7)
    b.balok((1.65, 0.6, 2.1), (0, -2.4, -0.2), TEBING, serong=0.16)
    gelang(b, -1.55, 0.7, 0.74, 0.1, PERUNGGU_TUA, sisi=8)
    return b


def lantai_boss():
    return lantai(28, ((0, 4, 8), (4, 9, 14), (9, 14.5, 20), (14.5, 20, 26), (20, 25.4, 32), (25.4, 27.6, 40)),
                  (0.16, 0.16, 0.20), PERUNGGU_TUA, (0.36, 0.38, 0.42), (0.44, 0.45, 0.50))


def tiang_lonceng():
    """Pilar retak dengan lonceng kecil di lengannya. Lengan mengarah ke -Z, ke tengah arena."""
    b = Bentuk()
    b.balok((2.6, 0.8, 2.6), (0, 0.4, 0), TEBING_TUA, serong=0.14)
    for i, (y, lebar, putar) in enumerate(((1.9, 1.9, 4), (4.1, 1.75, -7), (6.3, 1.7, 5), (8.4, 1.6, -4))):
        b.balok((lebar, 2.15, lebar), (0, y, 0), TEBING if i % 2 == 0 else (0.35, 0.36, 0.42), (0, putar, 0), 0.12)
    b.balok((2.1, 0.5, 2.1), (0, 9.7, 0), TEBING_TUA, serong=0.12)
    b.balok((0.35, 0.35, 3.4), (0, 8.9, -1.9), KAYU_TUA)
    b.balok((0.1, 0.7, 0.1), (0, 8.4, -3.1), GELAP)
    lonceng = letak((0, 6.7, -3.1))
    b.cincin([(0, 0.95, 0.95), (0.2, 0.98, 0.98), (0.45, 0.78, 0.78), (1.0, 0.6, 0.6), (1.3, 0.35, 0.35), (1.42, 0.12, 0.12)],
             PERUNGGU, lonceng, 10)
    gelang(b, 0.5, 0.77, 0.77, 0.07, KARAT, lonceng)
    return b


def lempeng(b, tepi, tebal, warna, posisi=Matrix()):
    """Lembaran datar setebal `tebal`; tepi = [(x, y)] berurutan."""
    n = len(tepi)
    titik = [(x, y, z) for z in (-tebal / 2, tebal / 2) for x, y in tepi]
    muka = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))]
    muka += [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    b.tambah(titik, muka, warna, posisi)


def mata(b, x, y, z, r=0.13, putih=None):
    """Sepasang mata gelap dengan titik kilau, menghadap -Z."""
    for s in (1, -1):
        depan = letak((s * x, y, z), (-90, 0, 0))
        if putih:
            b.cincin([(0, putih, putih), (0.05, putih, putih)], PUTIH, depan, 10)
        b.cincin([(0, r, r), (0.1, r * 0.8, r * 0.8)], GELAP, depan, 8)
        b.balok((r * 0.5, r * 0.5, 0.04), (s * x - r * 0.3, y + r * 0.35, z - 0.12), PUTIH, serong=0.01)


def cangkang(atas):
    """Separuh telur. Tepi retaknya zigzag dan sama di kedua separuh, jadi keduanya rapat saat utuh."""
    b, sisi = Bentuk(), 14
    retak = [(1.3 + (0.17 if i % 2 else -0.17), 1.02) for i in range(sisi)]
    irisan = [(2.62, 0), (2.38, 0.42), (1.9, 0.8)] if atas else [(0, 0.4), (0.3, 0.8), (0.75, 1.02)]
    titik = [(r * cos(tau * i / sisi), y, r * sin(tau * i / sisi)) for y, r in irisan for i in range(sisi)]
    titik += [(r * cos(tau * i / sisi), y, r * sin(tau * i / sisi)) for i, (y, r) in enumerate(retak)]
    muka, warna = [tuple(range(3 * sisi, 4 * sisi))], [KRIM]
    for k in range(3):
        for i in range(sisi):
            j = (i + 1) % sisi
            a = [k * sisi + i, k * sisi + j, (k + 1) * sisi + j, (k + 1) * sisi + i]
            if irisan[k][1] == 0:
                a = [sisi * k, a[2], a[3]]  # puncak: semua titiknya berimpit
            muka.append(a)
            bercak = (i * 5 + k * 3 + (2 if atas else 0)) % 7
            warna.append(DAUN if bercak == 0 else DAUN_TUA if bercak == 3 and k == 1 else KRIM)
    if not atas:
        muka.append(tuple(range(sisi)))
        warna.append(KRIM)
    b.tambah(titik, muka, warna)
    return b


def sarang():
    """Lingkar batu berisi jerami. Dasar telur di y = 1.5, tempat PetDisplay menaruhnya."""
    b, acak = Bentuk(), random.Random(11)
    b.cincin([(0, 2.1, 2.1), (0.5, 1.9, 1.9), (1.2, 1.55, 1.55)], TEBING_TUA, sisi=12)
    for i in range(11):
        a = tau * i / 11
        b.balok((1.15, 0.75, 0.8), (2.0 * cos(a), 0.36, 2.0 * sin(a)), BATU if i % 3 else TEBING,
                (0, 90 - 360 * i / 11 + acak.uniform(-8, 8), acak.uniform(-6, 6)), 0.14)
    for i in range(26):
        a = tau * i / 26 + acak.uniform(-0.08, 0.08)
        r = 1.35 + 0.16 * (i % 3)
        b.balok((1.5, 0.15, 0.17), (r * cos(a), 1.22 + 0.14 * (i % 3), r * sin(a)), JERAMI if i % 2 else TALI,
                (0, 90 - 360 * a / tau + acak.uniform(-14, 14), acak.uniform(-9, 9)), 0.03)
    return b


def kepiting():
    """Kepiting batu. Titik nol semua pet = lantai di bawah badannya."""
    b = Bentuk()
    b.cincin([(0.3, 0.6, 0.5), (0.5, 0.98, 0.78), (0.85, 1.0, 0.8), (1.15, 0.72, 0.58), (1.28, 0.3, 0.26)],
             [BATU, BATU, BATU, TEBING, BATU, BATU, TEBING, BATU, BATU] * 4 + [TEBING_TUA, BATU], sisi=9)
    for x, z, h, putar in ((-0.28, 0.12, 0.62, 14), (0.18, 0.3, 0.46, -10), (0.36, -0.08, 0.34, -22)):  # kristal
        b.cincin([(0, 0.13, 0.13), (h * 0.6, 0.15, 0.15), (h, 0, 0)], BIRU, letak((x, 1.1, z), (0, 0, putar)), 5)
    for s in (1, -1):
        for z in (-0.1, 0.32):
            b.balok((0.55, 0.16, 0.18), (s * 1.0, 0.42, z), KARANG, (0, 0, s * 24), 0.04)
            b.balok((0.15, 0.42, 0.16), (s * 1.22, 0.2, z), KARANG, (0, 0, s * 10), 0.04)
        b.balok((0.24, 0.24, 0.62), (s * 0.86, 0.6, -0.72), KARANG, (0, s * 16, 0), 0.06)
        b.balok((0.5, 0.46, 0.36), (s * 0.82, 0.68, -1.08), KARANG, serong=0.12)
        b.balok((0.16, 0.2, 0.36), (s * 0.98, 0.78, -1.36), KARANG, serong=0.05)
        b.balok((0.14, 0.16, 0.3), (s * 0.68, 0.62, -1.33), KARANG, serong=0.05)
        b.balok((0.13, 0.42, 0.13), (s * 0.28, 1.28, -0.5), KARANG, serong=0.03)
        b.cincin([(-0.18, 0.1, 0.1), (0, 0.2, 0.2), (0.18, 0.1, 0.1)], PUTIH, letak((s * 0.28, 1.58, -0.5)), 8)
    mata(b, 0.28, 1.58, -0.69, 0.1)
    return b


def tunas():
    """Umbi berkaki dengan sepasang daun."""
    b = Bentuk()
    b.cincin([(0.16, 0.42, 0.4), (0.36, 0.78, 0.72), (0.8, 0.88, 0.8), (1.2, 0.66, 0.6), (1.45, 0.28, 0.26)],
             [KRIM] * 20 + [DAUN] * 20 + [KRIM, DAUN], sisi=10)
    for s in (1, -1):
        b.balok((0.36, 0.26, 0.5), (s * 0.34, 0.13, -0.1), DAUN_TUA, serong=0.07)
        b.balok((0.2, 0.34, 0.2), (s * 0.86, 0.72, -0.12), DAUN, (0, 0, s * 28), 0.06)
        b.balok((0.2, 0.09, 0.05), (s * 0.5, 0.64, -0.66), KARANG, (0, s * -28, 0), 0.02)
        daun = [(0, 0), (0.3, 0.22), (0.4, 0.62), (0.24, 1.02), (0, 1.3), (-0.24, 1.02), (-0.4, 0.62), (-0.3, 0.22)]
        miring = letak((s * 0.06, 1.62, 0), (0, 0, s * -48))
        lempeng(b, daun, 0.1, DAUN, miring)
        lempeng(b, [(-0.03, 0.05), (0.03, 0.05), (0.02, 1.1), (-0.02, 1.1)], 0.15, DAUN_TUA, miring)
    b.cincin([(1.35, 0.1, 0.1), (1.72, 0.07, 0.07)], DAUN_TUA, sisi=6)
    mata(b, 0.3, 0.86, -0.72, 0.13)
    b.balok((0.2, 0.05, 0.05), (0, 0.62, -0.79), GELAP, serong=0.01)
    return b


def ngengat():
    """Ngengat dengan perut lentera. Melayang; tingginya diatur Hover di Config."""
    b = Bentuk()
    badan = letak((0, 1.0, 0), (24, 0, 0))
    b.cincin([(-0.95, 0.16, 0.16), (-0.82, 0.36, 0.36), (-0.3, 0.42, 0.42), (-0.12, 0.26, 0.26)], EMAS_TERANG, badan, 8)
    for i in range(4):  # rangka lentera
        a = tau * i / 4 + pi / 4
        b.cincin([(-0.86, 0.05, 0.05), (-0.16, 0.05, 0.05)], UNGU_TUA, badan @ letak((0.4 * cos(a), 0, 0.4 * sin(a))), 5)
    gelang(b, -0.86, 0.34, 0.34, 0.07, UNGU_TUA, badan, 8)
    b.cincin([(-0.18, 0.3, 0.3), (0.1, 0.44, 0.42), (0.4, 0.4, 0.38), (0.6, 0.2, 0.2)], KRIM, badan, 9)
    b.cincin([(0.0, 0.24, 0.24), (0.2, 0.46, 0.44), (0.55, 0.46, 0.44), (0.78, 0.2, 0.2)], UNGU, letak((0, 1.42, -0.24)), 9)
    mata(b, 0.2, 1.8, -0.64, 0.14)
    for s in (1, -1):
        b.balok((0.05, 0.5, 0.05), (s * 0.2, 2.36, -0.34), UNGU_TUA, (-16, 0, s * -20), 0.01)
        b.cincin([(-0.09, 0, 0), (0, 0.09, 0.09), (0.09, 0, 0)], EMAS_TERANG, letak((s * 0.29, 2.62, -0.42)), 6)
        sayap = letak((s * 0.3, 1.3, 0.12), (0, s * -16, 0))
        atas = [(0, 0), (0.5, 0.75), (1.25, 1.1), (1.75, 0.85), (1.6, 0.2), (0.9, -0.12)]
        bawah = [(0, -0.05), (0.95, -0.2), (1.25, -0.6), (0.95, -1.05), (0.4, -0.75)]
        for tepi, warna in ((atas, UNGU), (bawah, UNGU_TUA)):
            lempeng(b, [(s * x, y) for x, y in tepi], 0.08, warna, sayap)
        for x, y, r in ((1.2, 0.6, 0.24), (0.85, -0.58, 0.16)):  # bintik di kedua sisi sayap
            b.cincin([(-0.07, r, r), (0.07, r, r)], EMAS_TERANG, sayap @ letak((s * x, y, 0), (90, 0, 0)), 8)
    return b


def burung_lonceng():
    """Burung hantu berbadan lonceng, sewarna dengan boss penjaga lonceng."""
    b = Bentuk()
    b.cincin([(0.3, 0.98, 0.9), (0.42, 1.02, 0.94), (0.62, 0.86, 0.78), (1.2, 0.74, 0.68), (1.75, 0.72, 0.66),
              (2.1, 0.5, 0.46), (2.25, 0.18, 0.18)], PERUNGGU, sisi=12)
    gelang(b, 0.5, 0.93, 0.85, 0.08, EMAS, sisi=12)
    gelang(b, 1.12, 0.74, 0.68, 0.06, EMAS_TERANG, sisi=12)
    b.cincin([(0.02, 0, 0), (0.14, 0.17, 0.17), (0.34, 0.08, 0.08)], GELAP, sisi=8)  # anak lonceng
    for s in (1, -1):
        b.cincin([(0, 0, 0), (0.1, 0.13, 0.13), (0.5, 0, 0)], EMAS, letak((s * 0.4, 2.02, -0.1), (0, 0, s * -28)), 5)
        for i in range(3):  # bulu sayap
            b.balok((0.14, 0.95 - 0.16 * i, 0.4), (s * (0.84 + 0.05 * i), 1.18 - 0.08 * i, -0.12 + 0.26 * i),
                    PERUNGGU_TUA if i % 2 == 0 else KARAT, (0, 0, s * 13), 0.05)
    mata(b, 0.27, 1.66, -0.62, 0.15, 0.27)
    b.cincin([(0, 0.12, 0.1), (0.24, 0, 0)], EMAS_TERANG, letak((0, 1.46, -0.7), (-125, 0, 0)), 4)
    return b


ASET = {
    "Sword": pedang,
    "DummyBody": lambda: badan(KARUNG, TALI, False),
    "DummyHead": lambda: kepala(False),
    "AttackerBody": lambda: badan(MERAH, MERAH_TUA, True),
    "AttackerHead": lambda: kepala(True),
    "AttackerArm": lengan,
    "ArenaFloor": lantai,
    "ArenaFence": pagar,
    "ArenaBanner": panji,
    "ArenaBarrel": tong,
    "SpeedBoot": sepatu,
    "JumpCoil": pegas,
    "GoldCrown": mahkota,
    "ShopKiosk": kios,
    "BossBody": badan_boss,
    "BossHead": kepala_boss,
    "BossHammerArm": lambda: lengan_boss(True),
    "BossArm": lambda: lengan_boss(False),
    "BossLeg": kaki_boss,
    "BossFloor": lantai_boss,
    "BossPillar": tiang_lonceng,
    "EggTop": lambda: cangkang(True),
    "EggBottom": lambda: cangkang(False),
    "EggNest": sarang,
    "PebbleCrab": kepiting,
    "Sprout": tunas,
    "LanternMoth": ngengat,
    "BellOwl": burung_lonceng,
}


def material():
    mat = bpy.data.materials.new("Warna")
    mat.use_nodes = True
    bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.65
    vertex = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    vertex.layer_name = "Col"
    mat.node_tree.links.new(vertex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def objek(nama, bentuk, mat):
    bm = bentuk.bm
    for f in bm.faces:
        for loop in f.loops:
            loop[bentuk.warna] = (*Color(loop[bentuk.warna][:3]).from_srgb_to_scene_linear(), 1)
    bm.transform(KE_BLENDER)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(nama)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    ob = bpy.data.objects.new(nama, mesh)
    bpy.context.collection.objects.link(ob)
    return ob


def data_mesh(bentuk):
    """Data untuk EditableMesh di Visuals.luau: titik, palet sRGB, dan segitiga [a, b, c, warna] dengan indeks mulai 1."""
    bm = bentuk.bm
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.verts.index_update()
    palet, segitiga = [], []
    for f in bm.faces:
        warna = [round(c, 3) for c in f.loops[0][bentuk.warna][:3]]
        if warna not in palet:
            palet.append(warna)
        segitiga.append([v.index + 1 for v in f.verts] + [palet.index(warna) + 1])
    # MeshPart diletakkan dari titik tengah mesh, jadi titik ditulis relatif terhadap Center.
    lo, hi = (Vector([f(v.co[i] for v in bm.verts) for i in range(3)]) for f in (min, max))
    tengah = (lo + hi) / 2
    titik = [[round(x, 4) for x in v.co - tengah] for v in bm.verts]
    return {"Center": [round(x, 4) for x in tengah], "Points": titik, "Colors": palet, "Triangles": segitiga}


def ekspor():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = material()
    for nama, buat in ASET.items():
        data = data_mesh(buat())
        with open(os.path.join(DATA, nama + ".json"), "w", newline="\n") as f:
            json.dump(data, f, separators=(",", ":"))
        print("UKUR", nama, len(data["Triangles"]), "segitiga")
        objek(nama, buat(), mat)
    bpy.ops.export_scene.gltf(filepath=os.path.join(HASIL, "aset.glb"), export_format="GLB", export_yup=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True)


def kamera(dari, ke, lensa=45):
    cam = bpy.data.objects.new("Kamera", bpy.data.cameras.new("Kamera"))
    cam.data.lens = lensa
    bpy.context.collection.objects.link(cam)
    a, z = KE_BLENDER @ Vector(dari), KE_BLENDER @ Vector(ke)
    cam.location = a
    cam.rotation_euler = (z - a).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam


def render(nama):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = material()

    def taruh(aset, posisi):
        objek(aset, ASET[aset](), mat).matrix_world = KE_BLENDER @ posisi @ KE_BLENDER.inverted()

    def boneka(x, z, penyerang):
        a = "Attacker" if penyerang else "Dummy"
        taruh(a + "Body", letak((x, 3, z)))
        taruh(a + "Head", letak((x, 5.2, z)))
        if penyerang:
            bahu = letak((x + 1.4, 4.2, z), (70, 0, 0))
            taruh(a + "Arm", bahu @ letak((0, -0.8, 0)))
            taruh("Sword", bahu @ letak((0, -1.8, 0), (-90, 0, 0)))

    if nama == "pedang":
        taruh("Sword", letak(rot=(0, 90, 0)))
        kamera((-1.7, 1.6, -6), (-1.7, 0, 0))
    elif nama == "boneka":
        boneka(3, 0, False)
        boneka(-3, 0, True)
        kamera((0, 5.5, -17), (0, 3, 0))
    elif nama == "toko":
        taruh("ShopKiosk", letak((0, 0, 3)))
        for s in (1, -1):
            taruh("SpeedBoot", letak((-3 + s * 0.6, 3.3, 1.8), (0, 25, 0)))
        taruh("JumpCoil", letak((0, 4.3, 1.8), (0, 150, 0)))
        taruh("GoldCrown", letak((3, 3.45, 1.8)))
        kamera((3, 7, -15), (0.8, 4.2, 2))
    elif nama == "boss":
        taruh("BossFloor", letak())
        taruh("BossBody", letak((0, 2.8, 0)))
        taruh("BossHead", letak((0, 7.2, 0)))
        taruh("BossHammerArm", letak((2.9, 6.5, 0), (18, 0, 0)))
        taruh("BossArm", letak((-2.9, 6.5, 0), (10, 0, 0)))
        for s in (1, -1):
            taruh("BossLeg", letak((s * 1.2, 2.7, 0)))
        for x in (-10, 10):
            taruh("BossPillar", letak((x, 0, 9)))
        kamera((6, 7.5, -25), (0, 5, 0), 40)
    elif nama == "pet":
        taruh("EggNest", letak((-7.2, 0, 0)))
        taruh("EggBottom", letak((-7.2, 1.5, 0)))
        taruh("EggTop", letak((-7.2, 1.5, 0)))
        for i, (pet, y) in enumerate((("PebbleCrab", 0), ("Sprout", 0), ("LanternMoth", 0.6), ("BellOwl", 0.3))):
            taruh(pet, letak((-3.2 + 3.5 * i, y, 0), (0, 18, 0)))
        kamera((0, 4.4, -23), (0, 1.7, 0), 42)
    else:
        taruh("ArenaFloor", letak())
        for i in range(20):
            sudut = 360 * i / 20
            if i not in (4, 5, 6):  # bukaan menghadap kamera
                a = radians(sudut)
                taruh("ArenaFence", letak((20 * cos(a), 0, -20 * sin(a)), (0, sudut + 90, 0)))
        for x, z, r in ((-14, 12, 150), (14, 12, 210), (-6.2, 18, 170), (6.2, 18, 190)):
            taruh("ArenaBanner", letak((x, 0, z), (0, r - 180, 0)))
        for x, z in ((-16.5, 6), (-15.2, 8.2), (16.4, 6.5)):
            taruh("ArenaBarrel", letak((x, 0, z)))
        boneka(-6, 2, False)
        boneka(6, 2, True)
        kamera((0, 13, -34), (0, 2, 2), 38)

    dunia = bpy.data.worlds.new("Langit")
    bpy.context.scene.world = dunia
    dunia.use_nodes = True
    dunia.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.58, 0.72, 1)
    matahari = bpy.data.objects.new("Matahari", bpy.data.lights.new("Matahari", "SUN"))
    matahari.data.energy = 3
    matahari.rotation_euler = (radians(48), 0, radians(150 if nama != "arena" else 160))
    bpy.context.collection.objects.link(matahari)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x, sc.render.resolution_y = 1400, 700
    sc.render.filepath = os.path.join(HASIL, nama + ".png")
    bpy.ops.render.render(write_still=True)


os.makedirs(HASIL, exist_ok=True)
if len(ARG) > 1:
    render(ARG[2])
else:
    ekspor()
