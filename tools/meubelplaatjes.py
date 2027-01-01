"""Maakt de plaatjes voor de meubellijst van de interieur-editor uit de Homestead die op deze pc staat.
Alleen nodig als de meubellijst verandert. Vraagt Pillow.
Gebruik: python tools/meubelplaatjes.py <spelmap>"""
import os, re, sys
from PIL import Image
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
bron = os.path.join(sys.argv[1], "mods", "Homestead", "pictures")
doel = os.path.join(root, "scripts", "jacht_meubels")
os.makedirs(doel, exist_ok=True)
T, KOL, RIJ = 160, 8, 3
groep, n, mist = 0, 0, 0
for regel in open(os.path.join(root, "scripts", "lib", "jacht_inrichten_catalogus.luau"), encoding="utf8"):
    if re.match(r'^\t\{ "', regel):
        groep, n, vel = groep + 1, 0, Image.new("RGBA", (T * KOL, T * RIJ))
    m = re.match(r'^\t\t\{ "0x([0-9A-F]{16})"', regel)
    if m:
        p = os.path.join(bron, m[1].lower() + ".png")
        if os.path.exists(p):
            vel.paste(Image.open(p).convert("RGBA").resize((T, T), Image.LANCZOS), (n % KOL * T, n // KOL * T))
        else:
            mist += 1
        n += 1
    if groep and regel.startswith("\t} }"):
        vel.save(os.path.join(doel, f"{groep}.png"), optimize=True)
print(f"{groep} platen, {mist} plaatjes niet gevonden")
