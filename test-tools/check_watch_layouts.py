"""Check phone previews, Watch Face Format sources and ambient layers without Gradle."""
import json
import re
from pathlib import Path
from xml.etree import ElementTree as ET

from PIL import Image

WATCH = Path(__file__).resolve().parents[1] / "Colibry Watch"
ASSETS = WATCH / "app/src/main/assets"
SOURCE = WATCH / "watchface/src"


def main():
    phone = WATCH / "app/src/main/kotlin/com/colibry/watch/phone"
    main_ui = (phone / "MainActivity.kt").read_text(encoding="utf-8")
    assert "WatchConfig(face, themeFor(face), System.currentTimeMillis())" in main_ui
    assert "saveFaceApk(WatchConfig(face, themeFor(face)))" in main_ui
    assert "push(" not in main_ui.split("fun selectTheme", 1)[1].split("fun chooseFace", 1)[0]
    assert "suite = themeFor(face)" in (phone / "ui/HomeScreen.kt").read_text(encoding="utf-8")
    assert 'putString("face.${face.key}", theme.id)' in (phone / "data/AppPreferences.kt").read_text(encoding="utf-8")
    for module in ("app", "wear", "watchface"):
        config = (WATCH / module / "build.gradle.kts").read_text(encoding="utf-8")
        assert '?: "0.96.1"' in config and "?: 101" in config
    assert (WATCH / "releases/0.96.1+101.md").is_file()
    gradle = (WATCH / "watchface/build.gradle.kts").read_text(encoding="utf-8")
    keys = re.findall(r'"([a-z]+)"', gradle.split("val faces = listOf(")[1].split(")")[0])
    themes = re.findall(r'"([a-z]*)"', gradle.split("val palettes = listOf(")[1].split(")")[0])
    ids = (WATCH / "shared/src/main/kotlin/com/colibry/watch/shared/WatchFaceId.kt").read_text(encoding="utf-8")
    previews = json.loads((ASSETS / "ambient.json").read_text(encoding="utf-8"))
    assert set(keys) == set(previews) == {p.name for p in SOURCE.glob("*/") if (p / "res/raw/watchface.xml").exists()}
    assert len({key + theme for key in keys for theme in themes}) == len(keys) * len(themes)
    for key in keys:
        assert f'"{key}"' in ids, key
        layout = ET.parse(SOURCE / key / "res/raw/watchface.xml")
        scene = layout.find("Scene")
        assert scene.get("backgroundColor") == "#ff000000", key
        for layer in scene:
            ambient = layer.get("name") == "ambient"
            alpha = "255" if ambient else "0"
            assert layer.find(f"Variant[@mode='AMBIENT'][@target='alpha'][@value='{alpha}']") is not None, key
        group = scene.find("Group[@name='ambient']")
        assert group.get("alpha") == "0", key
        assert {node.tag for node in group.iter()} <= {
            "Group", "Variant", "DigitalClock", "TimeText", "Font", "PartText", "Text", "Template", "Parameter"
        }, key
        assert [node.get("format") for node in group.iter("TimeText")] in (["hh:mm"], ["hh", "mm"]), key
        assert all(node.get("expression") in {"[DAY_OF_WEEK_S]", "[DAY]", "[MONTH_S]"}
                   for node in group.iter("Parameter")), key
        assert [part["kind"] for part in previews[key]] in (["time", "date"], ["hours", "minutes", "date"]), key
        for animation in scene.iter("PartAnimatedImage"):
            assert animation.find("Variant[@mode='AMBIENT'][@target='alpha'][@value='0']") is not None, key
            assert animation.find("AnimationController[@play='ON_VISIBLE'][@resumePlayBack='FALSE']") is not None, key
        for theme in themes:
            directory = ASSETS / "dials" / (key + theme) / "drawable-nodpi"
            resources = {p.stem for p in directory.iterdir()} | {p.stem for p in (SOURCE / "main/res/drawable-nodpi").iterdir()}
            for node in scene.iter():
                for attr in ("resource", "thumbnail"):
                    if attr in node.attrib:
                        assert node.get(attr) in resources, (key, theme, node.attrib)
            with Image.open(directory / "preview.webp") as image:
                assert image.size == (360, 360), (key, theme)
                image.load()
    print(f"Checked {len(keys)} static ambient layouts and {len(keys) * len(themes)} themed face resources.")


if __name__ == "__main__":
    main()
