import importlib.util
import json
import math
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from PIL import Image


ROOT = Path(__file__).resolve().parent.parent
spec = importlib.util.spec_from_file_location('generate_icons', ROOT / 'branding/generate_icons.py')
icons = importlib.util.module_from_spec(spec)
spec.loader.exec_module(icons)


class IconGradientTest(unittest.TestCase):
    def setUp(self):
        self.icon = {'layers': [['face', 18, 18, 72, 72, 8]]}

    def test_gradient_has_depth_in_preview_and_raster(self):
        image = icons.render(self.icon)
        foreground, _ = icons.adaptive_art(image)
        for art in (image, foreground):
            size = art.width
            samples = [art.getpixel((size // 2, int(y * size))) for y in (.4, .5, .6)]
            self.assertEqual(len(set(samples)), 3)
            self.assertGreater(sum(samples[0][:3]), sum(samples[-1][:3]))

    def test_monochrome_icon_remains_shadow_free(self):
        foreground, mono = icons.adaptive_art(icons.render(self.icon))
        self.assertTrue(any(0 < a < 100 for a in foreground.getchannel('A').getdata()))
        for color, mask in zip(foreground.getdata(), mono.getdata()):
            if color[3] < 100:
                self.assertEqual(mask[3], 0)
            elif mask[3]:
                self.assertEqual(mask[:3], (255, 255, 255))

    def test_registered_marks_fit_circular_adaptive_safe_zone(self):
        registry = json.loads((ROOT / 'apps.json').read_text(encoding='utf-8'))
        designs = json.loads((ROOT / 'branding/icons.json').read_text(encoding='utf-8'))
        for app in registry['apps']:
            design = designs[icons.design_name(app)]
            if 'layers' not in design:
                continue  # Supplied bitmaps use a full-size launcher instead.
            with self.subTest(app=app['Name']):
                art, _ = icons.adaptive_art(icons.render(design))
                center = art.width / 2
                radius = max(math.hypot(i % art.width - center, i // art.width - center)
                             for i, alpha in enumerate(art.getchannel('A').getdata()) if alpha >= 127)
                self.assertLessEqual(radius * 108 / art.width, 33)

    def test_island_launcher_uses_gallery_artwork(self):
        project = ROOT / 'Colibry Island/app/src/main'
        android = '{http://schemas.android.com/apk/res/android}'
        app = ET.parse(project / 'AndroidManifest.xml').getroot().find('application')
        preview = ROOT / 'branding/generated/Island.png'
        self.assertIn('src="generated/Island.png"', (ROOT / 'branding/index.html').read_text(encoding='utf-8'))
        for attribute in ('icon', 'roundIcon'):
            launcher = app.get(android + attribute).split('/')[-1]
            res = project / 'res'
            bitmap = ET.parse(res / f'mipmap-anydpi-v26/{launcher}.xml').getroot()
            name = bitmap.get(android + 'src').split('/')[-1]
            self.assertEqual((res / f'drawable-nodpi/{name}.png').read_bytes(), preview.read_bytes())
            with Image.open(preview) as art:
                for density, size in icons.DENSITIES.items():
                    with Image.open(res / f'mipmap-{density}/{launcher}.png') as legacy:
                        expected = art.resize((size, size), Image.Resampling.LANCZOS)
                        self.assertEqual(legacy.tobytes(), expected.tobytes())


if __name__ == '__main__':
    unittest.main()
