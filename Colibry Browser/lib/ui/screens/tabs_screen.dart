import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../providers/tabs_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/tab_card.dart';

class TabsScreen extends StatefulWidget {
  const TabsScreen({super.key});

  @override
  State<TabsScreen> createState() => _TabsScreenState();
}

class _TabsScreenState extends State<TabsScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = context.watch<TabsController>();
    final query = _query.trim().toLowerCase();
    final visible = query.isEmpty
        ? tabs.tabs
        : tabs.tabs
              .where(
                (tab) =>
                    tab.title.toLowerCase().contains(query) ||
                    tab.url.toLowerCase().contains(query),
              )
              .toList(growable: false);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(
                count: tabs.tabs.length,
                regular: tabs.regularTabs.length,
                incognito: tabs.incognitoTabs.length,
                onNew: () async {
                  await tabs.newTab();
                },
                onNewIncognito: () async {
                  await tabs.newTab(incognito: true);
                },
                onCloseAll: () async {
                  final navigator = Navigator.of(context);
                  await tabs.closeAll();
                  navigator.pop();
                },
                onCloseIncognito: () async {
                  await tabs.closeAll(incognitoOnly: true);
                },
              ),
              const SizedBox(height: 10),
              if (tabs.tabs.isNotEmpty)
                TextField(
                  controller: _search,
                  onChanged: (value) => setState(() => _query = value),
                  style: GlassTextStyles.bodyMedium,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: 'Search tabs',
                    prefixIcon: const Icon(LucideIcons.search, size: 16),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(LucideIcons.x, size: 14),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                    filled: true,
                    fillColor: GlassColors.glassWhite,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: GlassColors.glassBorder,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Expanded(
                child: tabs.tabs.isEmpty
                    ? Center(
                        child: Text(
                          'No tabs open',
                          style: GlassTextStyles.bodyMedium,
                        ),
                      )
                    : visible.isEmpty
                    ? Center(
                        child: Text(
                          'No tabs match "$_query"',
                          style: GlassTextStyles.bodyMedium,
                        ),
                      )
                    : GridView.builder(
                        physics: const BouncingScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.7,
                            ),
                        itemCount: visible.length,
                        itemBuilder: (_, i) {
                          final tab = visible[i];
                          return TabCard(
                            tab: tab,
                            isActive: tabs.activeTabId == tab.id,
                            onTap: () async {
                              await tabs.activate(tab.id);
                              if (context.mounted) Navigator.of(context).pop();
                            },
                            onClose: () => tabs.closeTab(tab.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final int count;
  final int regular;
  final int incognito;
  final VoidCallback onNew;
  final VoidCallback onNewIncognito;
  final VoidCallback onCloseAll;
  final VoidCallback onCloseIncognito;
  const _Header({
    required this.count,
    required this.regular,
    required this.incognito,
    required this.onNew,
    required this.onNewIncognito,
    required this.onCloseAll,
    required this.onCloseIncognito,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Row(
      children: [
        IconButton(
          icon: const Icon(LucideIcons.arrowLeft),
          onPressed: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$count TABS',
                  style: GlassTextStyles.titleSmall
                      .copyWith(letterSpacing: 1.2)),
              Text('$regular open · $incognito incognito',
                  style: GlassTextStyles.bodySmall),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(LucideIcons.plus, size: 20),
          onPressed: onNew,
        ),
        IconButton(
          icon: const Icon(LucideIcons.eyeOff, size: 20),
          onPressed: onNewIncognito,
        ),
        PopupMenuButton<String>(
          color: theme.backgroundCard,
          icon: const Icon(LucideIcons.moreVertical, size: 20),
          onSelected: (v) {
            if (v == 'close_all') onCloseAll();
            if (v == 'close_incognito') onCloseIncognito();
          },
          itemBuilder: (_) => [
            const PopupMenuItem(
              value: 'close_incognito',
              child: Row(children: [
                Icon(LucideIcons.eyeOff, size: 14, color: GlassColors.textMuted),
                SizedBox(width: 8),
                Text('Close incognito tabs',
                    style: TextStyle(color: Colors.white)),
              ]),
            ),
            const PopupMenuItem(
              value: 'close_all',
              child: Row(children: [
                Icon(LucideIcons.x, size: 14, color: GlassColors.accentPink),
                SizedBox(width: 8),
                Text('Close all tabs',
                    style: TextStyle(color: Colors.white)),
              ]),
            ),
          ],
        ),
      ],
    );
  }
}
