import json
import re
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from urllib.parse import unquote


ROOT = Path(__file__).resolve().parent.parent
ANDROID = '{http://schemas.android.com/apk/res/android}'


class BrandingTest(unittest.TestCase):
    def test_icon_gallery_and_readme_links(self):
        registry = json.loads((ROOT / 'apps.json').read_text(encoding='utf-8'))
        projects = [app['Dir'] for app in registry['apps']] + registry['excludedDirectories']
        readme = (ROOT / 'README.md').read_text(encoding='utf-8')
        gallery = (ROOT / 'branding/index.html').read_text(encoding='utf-8')
        links = re.findall(r'\[<img src="([^"]+)"[^>]*>\]\(#([^)]+)\)', readme)
        self.assertEqual(len(links), len(projects))
        headings = {title.lower().replace(' ', '-') for title in re.findall(r'^### (.+)$', readme, re.M)}
        targets = {unquote(path): target for path, target in links}
        for project in projects:
            name = Path(project).name
            icon = 'Island' if name == 'Colibry Island' else name
            path = f'branding/generated/{icon}.png'
            target = name.removeprefix('Colibry ').replace('WearOS', 'Wear OS').lower().replace(' ', '-')
            with self.subTest(project=project):
                self.assertTrue((ROOT / path).is_file())
                self.assertEqual(targets[path], target)
                self.assertIn(target, headings)
                self.assertIn(f'src="generated/{icon}.png"', unquote(gallery))
                self.assertIn(f'href="generated/{icon}.svg"', unquote(gallery))

    def test_launcher_labels_use_short_app_names(self):
        registry = json.loads((ROOT / 'apps.json').read_text(encoding='utf-8'))
        projects = registry['apps'] + [
            {'Dir': directory, 'Name': Path(directory).name.removeprefix('Colibry ')}
            for directory in registry['excludedDirectories']
        ]
        for app in projects:
            with self.subTest(app=app['Name']):
                project = ROOT / app['Dir']
                self.assertTrue(project.name.startswith('Colibry '))
                android = project / 'android' if (project / 'android/app').is_dir() else project
                expected_id = 'com.colibry.' + re.sub('[^a-z]', '', app['Name'].lower())
                if app.get('Target') == 'wear':
                    expected_id = 'com.colibry.' + app['Name'].removesuffix('-WearOS').lower() + '.wear'
                builds = list((android / 'app').glob('build.gradle*'))
                self.assertTrue(builds)
                for build in builds:
                    self.assertRegex(build.read_text(encoding='utf-8'),
                                     r'''applicationId\s*=?\s*["']''' + re.escape(expected_id) + r'''["']''')
                manifest = android / 'app/src/main/AndroidManifest.xml'
                application = ET.parse(manifest).getroot().find('application')
                label = application.attrib[ANDROID + 'label']
                if label.startswith('@string/'):
                    key = label.removeprefix('@string/')
                    strings = ET.parse(android / 'app/src/main/res/values/strings.xml')
                    label = strings.find(f"string[@name='{key}']").text
                expected = app['Name'].removesuffix('-WearOS').replace('-', ' ')
                self.assertEqual(label, expected)
                for component in application:
                    if component.find(".//category[@{%s}name='android.intent.category.LAUNCHER']" % ANDROID[1:-1]) is not None:
                        allowed_labels = (None, expected, application.get(ANDROID + 'label'))
                        if app['Name'] == 'UI' and component.get(ANDROID + 'name') == '.StudioActivity':
                            allowed_labels += ('Personalize',)
                        self.assertIn(component.get(ANDROID + 'label'), allowed_labels)

    def test_android_service_settings_point_to_current_source_packages(self):
        for folder, metadata in (
            ('Colibry Keyboard/android', 'ime_method.xml'),
            ('Colibry Island', 'accessibility_config.xml'),
        ):
            main = ROOT / folder / 'app/src/main'
            element = ET.parse(main / 'res/xml' / metadata).getroot()
            package, activity = element.get(ANDROID + 'settingsActivity').rsplit('.', 1)
            self.assertTrue(package.startswith('com.colibry.'))
            source = next(main.rglob(activity + '.kt'))
            self.assertIn('package ' + package, source.read_text(encoding='utf-8'))

    def test_excluded_apps_stay_out_of_registry(self):
        registry = json.loads((ROOT / 'apps.json').read_text(encoding='utf-8'))
        excluded = {'Audio', 'Converter', 'Messages'}
        self.assertEqual({'deprecated/Colibry Audio', 'deprecated/Colibry Converter'},
                         set(registry['excludedDirectories']))
        for directory in registry['excludedDirectories']:
            self.assertTrue((ROOT / directory / 'pubspec.yaml').is_file())
        self.assertFalse(excluded & {app['Name'] for app in registry['apps']})


if __name__ == '__main__':
    unittest.main()
