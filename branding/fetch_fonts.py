"""Reproduce bundled Outfit weights from a pinned OFL-licensed upstream file.
Requires fonttools; does not invoke an application build or dependency upgrade.
"""
from io import BytesIO
from pathlib import Path
from urllib.request import urlopen
from hashlib import sha256
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parent.parent
COMMIT = "8b0a1d0f5983c89bc2b93f1b5fb55f9e252744b5"
BASE = f"https://raw.githubusercontent.com/google/fonts/{COMMIT}/ofl/outfit/"
OUTPUT = ROOT / "packages/zenith_ui/assets/fonts"


def main():
    with urlopen(BASE + "Outfit%5Bwght%5D.ttf", timeout=30) as response:
        source = response.read(1024 * 1024)
    if sha256(source).hexdigest() != "fc7287273e66929776e2ba54f144fe699080bec29f61bf649d70d871468aeade":
        raise SystemExit("Pinned Outfit source checksum does not match")
    with urlopen(BASE + "OFL.txt", timeout=30) as response:
        license_text = response.read(65536)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    (OUTPUT / "OFL.txt").write_bytes(license_text)
    names = {100:"Thin", 200:"ExtraLight", 300:"Light", 400:"Regular", 500:"Medium",
             600:"SemiBold", 700:"Bold", 800:"ExtraBold", 900:"Black"}
    for weight, name in names.items():
        font = TTFont(BytesIO(source))
        instance = instantiateVariableFont(font, {"wght": weight}, inplace=True)
        instance.recalcTimestamp = False
        instance.save(OUTPUT / f"Outfit-{name}.ttf")
        instance.close()
    print(f"Bundled nine Outfit weights and OFL license from {COMMIT}; source SHA-256 {sha256(source).hexdigest()}")


if __name__ == "__main__":
    main()
