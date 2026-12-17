import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/search_engine.dart';
import '../../providers/settings_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';

class SearchEngineScreen extends StatelessWidget {
  const SearchEngineScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsController>();
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final all = [
      ...ZenithConstants.searchEngines,
      if (settings.searchEngine.isCustom &&
          !ZenithConstants.searchEngines
              .any((e) => e.name == settings.searchEngine.name))
        settings.searchEngine,
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(LucideIcons.arrowLeft),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Text('Search engine', style: GlassTextStyles.titleMedium),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Pick how Browser handles searches from the address bar.',
                style: GlassTextStyles.bodySmall,
              ),
              const SizedBox(height: 12),
              ...all.map((e) {
                final selected = settings.searchEngine.name == e.name;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: GlassContainer(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    onTap: () => settings.setSearchEngine(e),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            shape: BoxShape.circle,
                            color: GlassColors.glassWhiteSelected,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            e.name.isNotEmpty ? e.name[0] : '?',
                            style: GlassTextStyles.bodyMedium
                                .copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.name,
                                  style: GlassTextStyles.bodyMedium.copyWith(
                                      color: selected
                                          ? theme.secondary
                                          : GlassColors.textPrimary,
                                      fontWeight: selected
                                          ? FontWeight.bold
                                          : FontWeight.w500)),
                              Text(
                                e.url,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GlassTextStyles.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (selected)
                          Icon(LucideIcons.check,
                              size: 16, color: theme.secondary),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              const SectionHeader(
                  title: 'Custom search engine', icon: LucideIcons.wrench),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Use a custom search engine. Use {q} as the placeholder for the query.',
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => _customDialog(context),
                      icon: const Icon(LucideIcons.plus, size: 14),
                      label: const Text('Set custom search engine'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _customDialog(BuildContext context) async {
    final settings = context.read<SettingsController>();
    final nameC = TextEditingController(
        text: settings.searchEngine.isCustom ? settings.searchEngine.name : '');
    final urlC = TextEditingController(
        text: settings.searchEngine.isCustom ? settings.searchEngine.url : '');
    final sugC = TextEditingController(
        text: settings.searchEngine.isCustom
            ? settings.searchEngine.suggestionUrl
            : '');
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text('Custom search', style: GlassTextStyles.titleSmall),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameC,
                style: const TextStyle(color: GlassColors.textPrimary),
                decoration: const InputDecoration(labelText: 'Name')),
            TextField(
                controller: urlC,
                style: const TextStyle(color: GlassColors.textPrimary),
                decoration: const InputDecoration(
                    labelText: 'Search URL (use {q})')),
            TextField(
                controller: sugC,
                style: const TextStyle(color: GlassColors.textPrimary),
                decoration: const InputDecoration(
                    labelText: 'Suggestion URL (optional, use {q})')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL',
                  style: TextStyle(color: GlassColors.textMuted))),
          ElevatedButton(
            onPressed: () async {
              if (nameC.text.trim().isEmpty || urlC.text.trim().isEmpty) {
                return;
              }
              await settings.setCustomSearchEngine(SearchEngine(
                name: nameC.text.trim(),
                url: urlC.text.trim(),
                suggestionUrl: sugC.text.trim(),
                favicon: '',
              ));
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
  }
}
