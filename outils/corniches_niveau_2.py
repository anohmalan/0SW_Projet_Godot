"""Place des corniches (petites plateformes solides, en zigzag) dans le niveau 2 pour que le
joueur puisse monter d'un étage à l'autre, en en posant le moins possible.

Les murs sont lus dans la scène (world_niveau_2.tscn) : les rectangles de collision tels qu'ils
sont dans l'éditeur. Les positions sont en pixels de assets/niveaux/niveau_2/tunnel_king.png (le monde est
agrandi ×ECHELLE dans niveau_2.tscn).

Usage : python outils/corniches_niveau_2.py <depart_x> <depart_y> <drapeau_x> <drapeau_y> [apercu.png]
(départ et drapeau dans le repère du niveau, comme dans niveau_2.tscn)
Écrit outils/corniches_niveau_2.json (liste des corniches).
"""

import json
import math
import re
import struct
import sys
import zlib
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from png_simple import lire_png  # noqa: E402

RACINE = Path(__file__).resolve().parent.parent / "src" / "proj_session_jeu_video"
IMAGE = RACINE / "assets" / "niveaux" / "niveau_2" / "tunnel_king.png"
SCENE = RACINE / "scenes" / "niveaux" / "niveau_2" / "world_niveau_2.tscn"
ECHELLE = 1.5
G = 8                      # grille d'analyse (px de l'image)
SAUT = 112 / ECHELLE       # hauteur de saut du joueur (~75 px de l'image)
PAS_ECHELLE = 60           # écart vertical maximal entre deux marches
HAUTEUR_JOUEUR = 72        # 105 px dans le monde ÷ 1,5, arrondi
DEMI_LARGEUR = 9           # demi-largeur du joueur
LARGEUR_CORNICHE = 48
ECART_COLONNES = 24        # espace horizontal entre les deux colonnes d'un zigzag
PORTEE_HORIZONTALE = 140   # distance latérale couverte en marchant / en tombant
PORTEE_SAUT = 90           # distance latérale couverte pendant un saut vers le haut
PAS_GRILLE_X = 24          # espacement des emplacements libres (hors murs)
PAS_MARCHE = 48            # toutes les corniches sont sur des hauteurs multiples de ce pas
SAUT_CONFORT = 52          # montée maximale d'une marche (saut ~75 : il reste de la marge)
PORTEE_CONFORT = 64        # distance latérale maximale entre deux marches
LARGEUR_SOL_UTILE = 64     # les sols plus étroits (sommets de piliers) ne sont pas des objectifs


# --- Lecture des murs ----------------------------------------------------------

def rectangles_de_la_scene():
    """Rectangles de collision (repère de la TileMapLayer = px de l'image), corps tournés compris.
    Les corniches existantes sont ignorées : elles seront remplacées."""
    texte = SCENE.read_text(encoding="utf-8")
    formes = {i: (float(w), float(h)) for i, w, h in re.findall(
        r'\[sub_resource type="RectangleShape2D" id="([^"]+)"\]\s*size = Vector2\(([-\d.e]+), ([-\d.e]+)\)', texte)}
    noeuds, courant = {}, None
    for ligne in texte.splitlines():
        m = re.match(r'\[node name="([^"]+)"(?: type="(\w+)")?(?: parent="([^"]*)")?', ligne)
        if m:
            nom, genre, parent = m.groups()
            chemin = nom if parent in (None, ".") else f"{parent}/{nom}"
            courant = noeuds[chemin] = {"genre": genre, "parent": parent, "pos": (0.0, 0.0), "rot": 0.0,
                                         "echelle": (1.0, 1.0), "forme": None, "desactive": False}
        elif courant is not None:
            if m := re.match(r'position = Vector2\(([-\d.e]+), ([-\d.e]+)\)', ligne):
                courant["pos"] = (float(m[1]), float(m[2]))
            elif m := re.match(r'rotation = ([-\d.e]+)', ligne):
                courant["rot"] = float(m[1])
            elif m := re.match(r'scale = Vector2\(([-\d.e]+), ([-\d.e]+)\)', ligne):
                courant["echelle"] = (float(m[1]), float(m[2]))
            elif m := re.match(r'shape = SubResource\("([^"]+)"\)', ligne):
                courant["forme"] = m[1]
            elif ligne.startswith("disabled = true"):
                courant["desactive"] = True

    def transformer(chemin, p):
        """Applique les transformations du nœud et de ses parents (hors racine) au point p."""
        while chemin and chemin in noeuds:
            n = noeuds[chemin]
            x, y = p[0] * n["echelle"][0], p[1] * n["echelle"][1]
            c, s = math.cos(n["rot"]), math.sin(n["rot"])
            p = (x * c - y * s + n["pos"][0], x * s + y * c + n["pos"][1])
            chemin = n["parent"] if n["parent"] not in (None, ".") else None
        return p

    rects = []
    for chemin, n in noeuds.items():
        if n["genre"] != "CollisionShape2D" or n["desactive"] or n["forme"] not in formes:
            continue
        parent = n["parent"] or ""
        if parent.startswith("Corniches"):
            continue
        w, h = formes[n["forme"]]
        coins = [transformer(chemin, (sx * w / 2, sy * h / 2)) for sx in (-1, 1) for sy in (-1, 1)]
        xs, ys = [c[0] for c in coins], [c[1] for c in coins]
        rects.append((min(xs), min(ys), max(xs), max(ys)))
    return rects


def main():
    depart = (float(sys.argv[1]) / ECHELLE, float(sys.argv[2]) / ECHELLE)
    drapeau = (float(sys.argv[3]) / ECHELLE, float(sys.argv[4]) / ECHELLE)
    L, H, C, lignes = lire_png(str(IMAGE))
    CX, CY = L // G, H // G
    dedans = [[lignes[min(H - 1, cy * G + G // 2)][min(L - 1, cx * G + G // 2) * C + 3] >= 128
               for cx in range(CX)] for cy in range(CY)]
    mur = [[False] * CX for _ in range(CY)]
    rects = rectangles_de_la_scene()
    for (x0, y0, x1, y1) in rects:
        for cy in range(max(0, int(y0 // G)), min(CY, int(math.ceil(y1 / G)))):
            for cx in range(max(0, int(x0 // G)), min(CX, int(math.ceil(x1 / G)))):
                # Cellule pleine si le rectangle en couvre au moins la moitié dans chaque sens.
                if min(x1, (cx + 1) * G) - max(x0, cx * G) >= G / 2 and min(y1, (cy + 1) * G) - max(y0, cy * G) >= G / 2:
                    mur[cy][cx] = True
    libre = lambda cx, cy: 0 <= cx < CX and 0 <= cy < CY and dedans[cy][cx] and not mur[cy][cx]
    cellules_joueur = -(-HAUTEUR_JOUEUR // G)

    def zone_libre(x0, x1, y0, y1):
        if x1 < x0:
            x0, x1 = x1, x0
        if y1 <= y0:
            return True
        for cy in range(int(y0 // G), int((y1 - 1) // G) + 1):
            for cx in range(int(x0 // G), int(x1 // G) + 1):
                if not libre(cx, cy):
                    return False
        return True

    def debout(cx, cy):
        return cy + 1 < CY and mur[cy + 1][cx] and all(libre(cx, cy - k) for k in range(cellules_joueur))

    sols = []
    for cy in range(CY):
        cx = 0
        while cx < CX:
            if debout(cx, cy):
                d = cx
                while cx < CX and debout(cx, cy):
                    cx += 1
                if (cx - d) * G >= 2 * DEMI_LARGEUR + 4:  # assez large pour s'y tenir
                    sols.append(((cy + 1) * G, d * G, cx * G))
            else:
                cx += 1

    def premier_mur_sous(x, y):
        cx, cy = int(x // G), int(y // G)
        while cy < CY:
            if not (0 <= cx < CX) or not dedans[cy][cx]:
                return None
            if mur[cy][cx]:
                return cy * G
            cy += 1
        return None

    def atteignable(a, b, confort=False):
        """Aller de la surface a à la surface b sans traverser de mur. En mode confort (corniches),
        les sauts sont nettement plus petits que le maximum, pour monter sans viser au pixel près."""
        ya, a0, a1 = a
        yb, b0, b1 = b
        d = DEMI_LARGEUR
        if yb >= ya:  # même niveau ou plus bas : marcher jusqu'au bord, puis tomber
            if b0 >= a1:
                dep, chute = a1 - d - 1, b0 + d + 2
            elif b1 <= a0:
                dep, chute = a0 + d + 1, b1 - d - 2
            elif b1 > a1 + 2 * d:
                dep, chute = a1 - d - 1, a1 + d + 2
            elif b0 < a0 - 2 * d:
                dep, chute = a0 + d + 1, a0 - d - 2
            else:
                return yb == ya
            if abs(chute - dep) > (PORTEE_CONFORT if confort else PORTEE_HORIZONTALE):
                return False
            return (zone_libre(dep, chute, ya - HAUTEUR_JOUEUR, ya - 1)
                    and zone_libre(chute - d, chute + d, ya - HAUTEUR_JOUEUR, yb - 1))
        if ya - yb > (SAUT_CONFORT if confort else SAUT - 5):  # trop haut pour un saut
            return False
        if b0 >= a1:
            appel, pose = a1 - d - 1, b0 + d + 2
        elif b1 <= a0:
            appel, pose = a0 + d + 1, b1 - d - 2
        elif a1 > b1 + 2 * d + 4:
            appel, pose = b1 + d + 2, b1 - d - 2
        elif a0 < b0 - 2 * d - 4:
            appel, pose = b0 - d - 2, b0 + d + 2
        else:
            return False
        if abs(pose - appel) > (PORTEE_CONFORT if confort else PORTEE_SAUT):
            return False
        return (zone_libre(appel - d, appel + d, yb - HAUTEUR_JOUEUR, ya - 1)
                and zone_libre(appel, pose, yb - HAUTEUR_JOUEUR, yb - 1))

    def surface_de(surfaces, p):
        x, y = p
        sous = [s for s in surfaces if s[1] - 8 <= x <= s[2] + 8 and s[0] >= y - 8]
        return min(sous, key=lambda s: s[0] - y, default=None)

    def atteignables(surfaces, depuis):
        vus, file = {depuis}, [depuis]
        while file:
            a = file.pop()
            for b in surfaces:
                if b not in vus and atteignable(a, b):
                    vus.add(b)
                    file.append(b)
        return vus

    def gene(m, c):
        """Deux corniches trop proches (le joueur n'aurait pas la place entre elles)."""
        (xa, ya, wa), (xb, yb, wb) = m, c
        return xa < xb + wb + 16 and xb < xa + wa + 16 and abs(ya - yb) < HAUTEUR_JOUEUR + 12

    # 1) Emplacements possibles, sur des hauteurs alignées (multiples de PAS_MARCHE comptés depuis
    #    le sol de départ) : collés à un mur (préférés) ou dans le vide.
    s_depart = surface_de(sols, depart)
    base = s_depart[0] % PAS_MARCHE
    candidats, colles = [], set()
    w = LARGEUR_CORNICHE
    for y in range(int(base), H, PAS_MARCHE):
        ok = lambda x: zone_libre(x, x + w - 1, y - HAUTEUR_JOUEUR, y + 10)
        for x in range(0, L - w, 8):
            if not ok(x):
                continue
            gauche = not zone_libre(x - 8, x - 1, y, y + 10)
            droite = not zone_libre(x + w, x + w + 7, y, y + 10)
            if gauche or droite:
                candidats.append((x, y, w))
                colles.add((x, y, w))
            elif x % PAS_GRILLE_X == 0:
                candidats.append((x, y, w))
    noeuds = [("sol", s) for s in sols] + [("corniche", c) for c in candidats]
    surface = lambda n: n[1] if n[0] == "sol" else (n[1][1], n[1][0], n[1][0] + n[1][2])

    # 2) Déplacements possibles, calculés une seule fois (voisinage limité).
    seaux = {}
    for i, n in enumerate(noeuds):
        y, x0, x1 = surface(n)
        for bx in range(int(x0 // 200), int(x1 // 200) + 1):
            seaux.setdefault((bx, int(y // 100)), []).append(i)
    voisins = [[] for _ in noeuds]
    for i, n in enumerate(noeuds):
        a = surface(n)
        proches = set()
        for bx in range(int((a[1] - PORTEE_HORIZONTALE) // 200), int((a[2] + PORTEE_HORIZONTALE) // 200) + 1):
            for by in range(int((a[0] - SAUT) // 100), int((a[0] + 300) // 100) + 1):
                proches.update(seaux.get((bx, by), ()))
        for j in proches:
            confort = n[0] == "corniche" or noeuds[j][0] == "corniche"
            if j != i and atteignable(a, surface(noeuds[j]), confort):
                voisins[i].append(j)
    print(f"emplacements possibles : {len(candidats)} (dont {len(colles)} contre un mur)")

    # 3) Chemins les moins chers (une corniche contre un mur coûte 2, dans le vide 3, une corniche
    #    déjà posée 0), répétés jusqu'à relier tous les sols utiles.
    import heapq
    depart_i = next(i for i, n in enumerate(noeuds) if n[0] == "sol" and n[1] == s_depart)
    objectifs = [i for i, n in enumerate(noeuds) if n[0] == "sol" and n[1][2] - n[1][1] >= LARGEUR_SOL_UTILE]
    choisies = set()

    def cout(j):
        n = noeuds[j]
        if n[0] == "sol" or j in choisies:
            return 0
        return 2 if n[1] in colles else 3

    def atteints(actives):
        vus, pile = {depart_i}, [depart_i]
        while pile:
            i = pile.pop()
            for j in voisins[i]:
                if j not in vus and (noeuds[j][0] == "sol" or j in actives):
                    vus.add(j)
                    pile.append(j)
        return vus

    while True:
        dist, prec = {depart_i: 0}, {}
        tas = [(0, depart_i)]
        while tas:
            d, i = heapq.heappop(tas)
            if d > dist.get(i, 1 << 30):
                continue
            for j in voisins[i]:
                if noeuds[j][0] == "corniche" and j not in choisies and                         any(gene(noeuds[j][1], noeuds[k][1]) for k in choisies):
                    continue
                nd = d + cout(j)
                if nd < dist.get(j, 1 << 30):
                    dist[j], prec[j] = nd, i
                    heapq.heappush(tas, (nd, j))
        a_relier = [(dist[i], i) for i in objectifs if dist.get(i, 0) > 0]
        if not a_relier:
            break
        _, i = min(a_relier)
        while i != depart_i:
            if noeuds[i][0] == "corniche":
                choisies.add(i)
            i = prec[i]

    # 4) Élagage : on retire chaque corniche dont l'absence ne coupe l'accès à aucun objectif.
    vises = atteints(choisies) & set(objectifs)
    for k in sorted(choisies, key=lambda k: noeuds[k][1][1]):
        essai = choisies - {k}
        if vises <= atteints(essai):
            choisies = essai
    corniches = [noeuds[i][1] for i in sorted(choisies)]

    surfaces = sols + [(y, x, x + w) for (x, y, w) in corniches]
    vus = atteignables(surfaces, s_depart)
    s_drapeau = surface_de(surfaces, drapeau)
    print(f"murs lus : {len(rects)}  sols : {len(sols)}  corniches : {len(corniches)}  "
          f"sols atteignables : {sum(s in vus for s in sols)}/{len(sols)}")
    print("drapeau atteignable :", s_drapeau in vus, s_drapeau)
    (Path(__file__).resolve().parent / "corniches_niveau_2.json").write_text(
        json.dumps([{"x": x, "y": y, "largeur": w} for (x, y, w) in corniches]), encoding="utf-8")
    if len(sys.argv) > 5:
        apercu(L, H, lignes, C, rects, corniches, [s for s in sols if s not in vus], sys.argv[5])


def apercu(L, H, lignes, C, rects, corniches, bloques, chemin):
    R = 2
    W, Hh = L // R, H // R
    img = [bytearray(W * 3) for _ in range(Hh)]
    for y in range(Hh):
        l = lignes[y * R]
        for x in range(W):
            i = x * R * C
            img[y][x * 3:x * 3 + 3] = bytes((255, 255, 255)) if l[i + 3] < 128 else bytes((l[i] // 2, l[i + 1] // 2, l[i + 2] // 2))

    def rect(x0, y0, x1, y1, c):
        for yy in range(max(0, int(y0) // R), min(Hh, int(y1) // R + 1)):
            for xx in range(max(0, int(x0) // R), min(W, int(x1) // R + 1)):
                img[yy][xx * 3:xx * 3 + 3] = bytes(c)
    for (x0, y0, x1, y1) in rects:
        rect(x0, y0, x1, y1, (110, 110, 120))
    for (y, x0, x1) in bloques:
        rect(x0, y - 6, x1, y, (255, 60, 60))
    for (x, y, w) in corniches:
        rect(x, y, x + w, y + 8, (0, 230, 255))

    def bloc(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    png = b"\x89PNG\r\n\x1a\n" + bloc(b"IHDR", struct.pack(">IIBBBBB", W, Hh, 8, 2, 0, 0, 0))
    png += bloc(b"IDAT", zlib.compress(b"".join(b"\x00" + bytes(r) for r in img), 6)) + bloc(b"IEND", b"")
    Path(chemin).write_bytes(png)


if __name__ == "__main__":
    main()
