"""Lecture de PNG minimale, sans dépendance (8 bits, RGB/RGBA/gris, non entrelacé)."""

import struct
import zlib


def lire_png(chemin):
    """Renvoie (largeur, hauteur, canaux, lignes) ; chaque ligne est un bytearray de pixels."""
    donnees = open(chemin, "rb").read()
    assert donnees[:8] == b"\x89PNG\r\n\x1a\n", "pas un PNG"
    i, idat = 8, b""
    palette = None
    while i < len(donnees):
        n = struct.unpack(">I", donnees[i:i + 4])[0]
        genre = donnees[i + 4:i + 8]
        bloc = donnees[i + 8:i + 8 + n]
        if genre == b"IHDR":
            largeur, hauteur, profondeur, type_couleur, _, _, entrelace = struct.unpack(">IIBBBBB", bloc)
            assert profondeur == 8 and entrelace == 0, "PNG 8 bits non entrelacé attendu"
        elif genre == b"PLTE":
            palette = bloc
        elif genre == b"IDAT":
            idat += bloc
        i += 12 + n
    canaux = {0: 1, 2: 3, 3: 1, 4: 2, 6: 4}[type_couleur]
    brut = zlib.decompress(idat)
    pas = largeur * canaux
    lignes, precedente = [], bytearray(pas)
    pos = 0
    for _ in range(hauteur):
        filtre = brut[pos]
        ligne = bytearray(brut[pos + 1:pos + 1 + pas])
        pos += 1 + pas
        if filtre == 1:
            for x in range(canaux, pas):
                ligne[x] = (ligne[x] + ligne[x - canaux]) & 0xFF
        elif filtre == 2:
            for x in range(pas):
                ligne[x] = (ligne[x] + precedente[x]) & 0xFF
        elif filtre == 3:
            for x in range(pas):
                gauche = ligne[x - canaux] if x >= canaux else 0
                ligne[x] = (ligne[x] + ((gauche + precedente[x]) >> 1)) & 0xFF
        elif filtre == 4:
            for x in range(pas):
                a = ligne[x - canaux] if x >= canaux else 0
                b = precedente[x]
                c = precedente[x - canaux] if x >= canaux else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pred = a if pa <= pb and pa <= pc else (b if pb <= pc else c)
                ligne[x] = (ligne[x] + pred) & 0xFF
        lignes.append(ligne)
        precedente = ligne
    if type_couleur == 3:  # palette → RGB
        lignes = [bytearray(b for idx in l for b in palette[idx * 3:idx * 3 + 3]) for l in lignes]
        canaux = 3
    return largeur, hauteur, canaux, lignes
