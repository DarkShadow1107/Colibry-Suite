import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zenith_browser/providers/tabs_controller.dart';
import 'package:zenith_browser/services/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'private tabs never enter storage and durable changes are debounced',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await StorageService.instance();
      final tabs = TabsController(storage);
      addTearDown(tabs.dispose);
      final regular = await tabs.newTab(url: 'https://example.com');
      final secret = await tabs.newTab(
        url: 'https://private.example',
        incognito: true,
      );
      expect(storage.tabs.map((tab) => tab.id), [regular.id]);
      expect(storage.activeTabId, regular.id);
      await tabs.update(
        secret.id,
        (tab) => tab.copyWith(title: 'Private title'),
      );
      await tabs.update(
        regular.id,
        (tab) => tab.copyWith(title: 'Updated title'),
      );
      expect(storage.tabs.single.title, isNot('Updated title'));
      await tester.pump(const Duration(milliseconds: 450));
      await tabs.flush();
      expect(storage.tabs.single.title, 'Updated title');
      expect(storage.tabs.any((tab) => tab.isIncognito), isFalse);
      await tabs.closeAll();
      expect(tabs.tabs, hasLength(1));
      expect(tabs.activeTab, isNotNull);
      expect(tabs.activeTab!.url, isEmpty);
    },
  );
}
