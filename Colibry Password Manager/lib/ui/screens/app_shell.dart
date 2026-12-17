import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import 'package:zenith_ui/zenith_ui.dart';

import '../../models/vault_item.dart';
import '../../providers/vault_controller.dart';
import '../widgets/vault_ui.dart';
import 'item_editor_sheet.dart';
import 'security_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final page = switch (_index) {
      0 => const DashboardScreen(),
      1 => const SecurityScreen(),
      _ => const SettingsScreen(),
    };
    final wide = MediaQuery.sizeOf(context).width >= 820;
    if (wide) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Row(
          children: [
            _DesktopRail(
              index: _index,
              onSelect: (value) => setState(() => _index = value),
            ),
            Expanded(child: page),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: page,
      bottomNavigationBar: _MobileNav(
        index: _index,
        onSelect: (value) => setState(() => _index = value),
      ),
    );
  }
}

class _DesktopRail extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;

  const _DesktopRail({required this.index, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return Container(
      width: 94,
      margin: const EdgeInsets.fromLTRB(16, 16, 0, 16),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 18),
      decoration: BoxDecoration(
        color: GlassColors.glassWhite.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: GlassColors.glassBorder),
      ),
      child: Column(
        children: [
          VaultMark(color: theme.secondary, size: 42),
          const SizedBox(height: 30),
          _RailButton(
            icon: LucideIcons.shield,
            label: 'Vault',
            selected: index == 0,
            onTap: () => onSelect(0),
          ),
          const SizedBox(height: 8),
          _RailButton(
            icon: LucideIcons.shieldCheck,
            label: 'Health',
            selected: index == 1,
            onTap: () => onSelect(1),
          ),
          const SizedBox(height: 8),
          _RailButton(
            icon: LucideIcons.settings,
            label: 'Settings',
            selected: index == 2,
            onTap: () => onSelect(2),
          ),
          const Spacer(),
          Text(
            '0.45',
            style: GlassTextStyles.labelSmall.copyWith(
              color: theme.secondary,
              fontSize: 9,
            ),
          ),
          Text('BETA', style: GlassTextStyles.labelSmall.copyWith(fontSize: 8)),
        ],
      ),
    );
  }
}

class _RailButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RailButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final color = selected ? theme.secondary : GlassColors.textMuted;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: 180.ms,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: selected
              ? theme.primary.withValues(alpha: 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 5),
            Text(
              label,
              style: GlassTextStyles.labelSmall.copyWith(
                color: color,
                fontSize: 9,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileNav extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;

  const _MobileNav({required this.index, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return Container(
      decoration: BoxDecoration(
        color: theme.backgroundCard.withValues(alpha: 0.94),
        border: const Border(top: BorderSide(color: GlassColors.glassBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            _MobileNavButton(
              icon: LucideIcons.shield,
              label: 'Vault',
              selected: index == 0,
              onTap: () => onSelect(0),
            ),
            _MobileNavButton(
              icon: LucideIcons.shieldCheck,
              label: 'Health',
              selected: index == 1,
              onTap: () => onSelect(1),
            ),
            _MobileNavButton(
              icon: LucideIcons.settings,
              label: 'Settings',
              selected: index == 2,
              onTap: () => onSelect(2),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobileNavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MobileNavButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final color = selected ? theme.secondary : GlassColors.textMuted;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                label,
                style: GlassTextStyles.labelSmall.copyWith(
                  color: color,
                  fontSize: 9,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final vault = context.watch<VaultController>();
    final wide = MediaQuery.sizeOf(context).width >= 1080;
    final items = vault.filteredItems;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                wide ? 34 : 20,
                24,
                wide ? 34 : 20,
                28,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(theme: theme, onLock: vault.lock),
                  const SizedBox(height: 22),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _Overview(theme: theme, vault: vault),
                        ),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: 300,
                          child: _Snapshot(theme: theme, vault: vault),
                        ),
                      ],
                    )
                  else
                    _Overview(theme: theme, vault: vault),
                  const SizedBox(height: 22),
                  SearchField(
                    controller: _search,
                    hint: 'Search your vault',
                    onChanged: vault.setSearchQuery,
                    onClear: () {
                      _search.clear();
                      vault.setSearchQuery('');
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 13),
                  _Filters(vault: vault),
                  const SizedBox(height: 22),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        vault.searchQuery.isEmpty
                            ? 'Your items'
                            : 'Search results',
                        style: GlassTextStyles.titleSmall,
                      ),
                      Text(
                        '${items.length} ${items.length == 1 ? 'item' : 'items'}',
                        style: GlassTextStyles.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (items.isEmpty)
                    _EmptyState(onAdd: () => _edit(context))
                  else
                    ...items.asMap().entries.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: VaultItemTile(
                          item: entry.value,
                          onTap: () => _details(context, entry.value),
                          onFavorite: () => vault.toggleFavorite(entry.value),
                        ).itemEnter(entry.key),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(
                        LucideIcons.shieldCheck,
                        size: 14,
                        color: theme.secondary,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          vault.isDemoVault
                              ? 'Starter items are local samples. Replace them with your own.'
                              : 'Encrypted locally · never synced without your permission.',
                          style: GlassTextStyles.bodySmall,
                        ),
                      ),
                      if (vault.hasCopiedSecret)
                        QuietButton(
                          label: 'Clear clipboard',
                          icon: LucideIcons.x,
                          onPressed: vault.clearClipboard,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context),
        backgroundColor: theme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(LucideIcons.plus, size: 18),
        label: Text(
          'New item',
          style: GlassTextStyles.labelLarge.copyWith(color: Colors.white),
        ),
      ),
    );
  }

  void _edit(BuildContext context, {VaultItem? item}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ItemEditorSheet(item: item),
    );
  }

  void _details(BuildContext context, VaultItem item) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ItemDetailSheet(
        item: item,
        onEdit: () {
          Navigator.pop(context);
          _edit(context, item: item);
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final ZenithThemeColors theme;
  final VoidCallback onLock;

  const _Header({required this.theme, required this.onLock});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        VaultMark(color: theme.secondary, size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'COLIBRY PASSWORD MANAGER',
                    style: GlassTextStyles.titleSmall.copyWith(
                      letterSpacing: 1.6,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: theme.secondary.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      '0.95 BETA',
                      style: GlassTextStyles.labelSmall.copyWith(
                        color: theme.secondary,
                        fontSize: 8,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Everything important, one quiet place.',
                style: GlassTextStyles.bodySmall,
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.greenAccent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Colors.greenAccent.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const StatusDot(color: Colors.greenAccent, size: 6),
                  const SizedBox(width: 6),
                  Text(
                    'UNLOCKED',
                    style: GlassTextStyles.labelSmall.copyWith(
                      color: Colors.greenAccent,
                      fontSize: 8,
                    ),
                  ),
                ],
              ),
            ),
            QuietButton(
              label: 'Lock now',
              icon: LucideIcons.lock,
              onPressed: onLock,
            ),
          ],
        ),
      ],
    );
  }
}

class _Filters extends StatelessWidget {
  final VaultController vault;

  const _Filters({required this.vault});

  @override
  Widget build(BuildContext context) {
    final values = [
      (VaultFilter.all, 'All items', LucideIcons.layers),
      (VaultFilter.favorites, 'Favorites', LucideIcons.star),
      (VaultFilter.logins, 'Logins', LucideIcons.globe),
      (VaultFilter.cards, 'Cards', LucideIcons.creditCard),
      (VaultFilter.notes, 'Notes', LucideIcons.fileText),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: values
            .map(
              (value) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TagPill(
                  label: value.$2,
                  icon: value.$3,
                  selected: vault.filter == value.$1,
                  onTap: () => vault.setFilter(value.$1),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  final ZenithThemeColors theme;
  final VaultController vault;

  const _Overview({required this.theme, required this.vault});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.primary.withValues(alpha: 0.84),
            theme.primary.withValues(alpha: 0.36),
            theme.secondary.withValues(alpha: 0.26),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.secondary.withValues(alpha: 0.22)),
        boxShadow: [
          BoxShadow(
            color: theme.primary.withValues(alpha: 0.16),
            blurRadius: 25,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow(
                      'vault overview',
                      color: Colors.white.withValues(alpha: 0.72),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your secrets are\nunder control.',
                      style: GlassTextStyles.titleMedium.copyWith(
                        fontSize: 25,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Local encryption is active. You are the only one with the keys.',
                      style: GlassTextStyles.bodySmall.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              _HealthRing(score: vault.healthScore, color: theme.secondary),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              MetricTile(
                value: '${vault.items.length}',
                label: 'vault items',
                icon: LucideIcons.database,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              MetricTile(
                value: '${vault.healthScore}%',
                label: vault.healthLabel.toLowerCase(),
                icon: LucideIcons.activity,
                color: theme.secondary,
              ),
              const SizedBox(width: 8),
              MetricTile(
                value: '${vault.autoLockMinutes}m',
                label: 'auto-lock',
                icon: LucideIcons.timer,
                color: theme.tertiary,
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(duration: 420.ms).slideY(begin: 0.04);
  }
}

class _HealthRing extends StatelessWidget {
  final int score;
  final Color color;

  const _HealthRing({required this.score, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 78,
      height: 78,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CircularProgressIndicator(
            value: score / 100,
            strokeWidth: 7,
            backgroundColor: Colors.white.withValues(alpha: 0.12),
            color: color,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: GlassTextStyles.titleSmall.copyWith(fontSize: 19),
              ),
              Text(
                'health',
                style: GlassTextStyles.labelSmall.copyWith(
                  fontSize: 8,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Snapshot extends StatelessWidget {
  final ZenithThemeColors theme;
  final VaultController vault;

  const _Snapshot({required this.theme, required this.vault});

  @override
  Widget build(BuildContext context) {
    return VaultPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.shieldCheck, size: 17, color: theme.secondary),
              const SizedBox(width: 8),
              Text(
                'SECURITY SNAPSHOT',
                style: GlassTextStyles.labelLarge.copyWith(
                  color: theme.secondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 17),
          _SnapshotRow(
            label: 'Weak passwords',
            value: vault.weakPasswordCount,
            good: vault.weakPasswordCount == 0,
          ),
          _SnapshotRow(
            label: 'Reused passwords',
            value: vault.reusedPasswordCount,
            good: vault.reusedPasswordCount == 0,
          ),
          _SnapshotRow(
            label: 'Old passwords',
            value: vault.oldPasswordCount,
            good: vault.oldPasswordCount == 0,
          ),
          const SizedBox(height: 7),
          Text(
            'A quick audit runs locally every time you unlock.',
            style: GlassTextStyles.bodySmall.copyWith(height: 1.35),
          ),
          const SizedBox(height: 8),
          QuietButton(
            label: 'Open security center',
            icon: LucideIcons.arrowUpRight,
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SecurityFocusScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

class _SnapshotRow extends StatelessWidget {
  final String label;
  final int value;
  final bool good;

  const _SnapshotRow({
    required this.label,
    required this.value,
    required this.good,
  });

  @override
  Widget build(BuildContext context) {
    final color = good ? Colors.greenAccent : Colors.orangeAccent;
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          StatusDot(color: color),
          const SizedBox(width: 9),
          Expanded(child: Text(label, style: GlassTextStyles.bodySmall)),
          Text(
            '$value',
            style: GlassTextStyles.bodyMedium.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class VaultItemTile extends StatelessWidget {
  final VaultItem item;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  const VaultItemTile({
    super.key,
    required this.item,
    required this.onTap,
    required this.onFavorite,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    final color = item.type == VaultItemType.card
        ? theme.tertiary
        : theme.secondary;
    final digits = item.cardNumber.replaceAll(' ', '');
    final suffix = digits.length > 4
        ? digits.substring(digits.length - 4)
        : digits;
    final subtitle = item.type == VaultItemType.card
        ? '•••• $suffix'
        : item.type == VaultItemType.secureNote
        ? item.folder
        : item.username;
    return VaultPanel(
      padding: EdgeInsets.zero,
      radius: 18,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: color.withValues(alpha: 0.26)),
                  ),
                  child: Icon(vaultItemIcon(item.type), size: 19, color: color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GlassTextStyles.bodyMedium.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (item.favorite) ...[
                            const SizedBox(width: 6),
                            Icon(
                              LucideIcons.star,
                              size: 12,
                              color: theme.tertiary,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GlassTextStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (item.isLogin && item.hasWeakPassword)
                  Container(
                    margin: const EdgeInsets.only(right: 3),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: Colors.orangeAccent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: const Icon(
                      LucideIcons.alertTriangle,
                      size: 13,
                      color: Colors.orangeAccent,
                    ),
                  ),
                IconButton(
                  onPressed: onFavorite,
                  icon: Icon(
                    LucideIcons.star,
                    size: 17,
                    color: item.favorite
                        ? theme.tertiary
                        : GlassColors.textMuted,
                  ),
                ),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 17,
                  color: GlassColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().theme;
    return VaultPanel(
      child: Column(
        children: [
          Icon(
            LucideIcons.search,
            size: 34,
            color: theme.secondary.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 11),
          Text('Nothing here yet', style: GlassTextStyles.titleSmall),
          const SizedBox(height: 5),
          Text(
            'Try another filter or add your first vault item.',
            textAlign: TextAlign.center,
            style: GlassTextStyles.bodySmall,
          ),
          const SizedBox(height: 12),
          QuietButton(
            label: 'Add an item',
            icon: LucideIcons.plus,
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}
