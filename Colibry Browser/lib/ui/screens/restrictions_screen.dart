import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import '../../models/restriction.dart';
import '../../providers/restrictions_controller.dart';
import '../../providers/theme_controller.dart';
import '../widgets/glass_container.dart';
import '../widgets/section_header.dart';

class RestrictionsScreen extends StatelessWidget {
  const RestrictionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<RestrictionsController>();
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    final state = controller.state;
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
                  Text('Restrictions', style: GlassTextStyles.titleMedium),
                ],
              ),
              const SizedBox(height: 8),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.shieldCheck),
                      title: const Text('Enable restrictions'),
                      subtitle: const Text(
                          'Apply allow/block lists, keyword filters, and time limits.'),
                      value: state.enabled,
                      onChanged: (v) async {
                        if (v) {
                          await _ensurePin(context, controller);
                        }
                        await controller.setEnabled(v);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                  title: 'Lists', icon: LucideIcons.listChecks),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  children: [
                    ..._filterByType(state, RestrictionType.allowList)
                        .map((r) => _RuleTile(rule: r)),
                    ..._filterByType(state, RestrictionType.blockList)
                        .map((r) => _RuleTile(rule: r)),
                    ..._filterByType(state, RestrictionType.keyword)
                        .map((r) => _RuleTile(rule: r)),
                    Row(
                      children: [
                        Expanded(
                          child: _AddRuleButton(
                            icon: LucideIcons.plus,
                            label: 'Allow list',
                            onTap: () => _addRule(context,
                                RestrictionType.allowList, controller),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _AddRuleButton(
                            icon: LucideIcons.ban,
                            label: 'Block list',
                            onTap: () => _addRule(context,
                                RestrictionType.blockList, controller),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _AddRuleButton(
                            icon: LucideIcons.textCursorInput,
                            label: 'Keyword',
                            onTap: () => _addRule(context,
                                RestrictionType.keyword, controller),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                  title: 'Time limits', icon: LucideIcons.timer),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    _Slider(
                      label: 'Daily minutes',
                      value: state.dailyMinutesLimit.toDouble(),
                      min: 0,
                      max: 360,
                      divisions: 36,
                      suffix: 'min',
                      onChanged: (v) =>
                          controller.setDailyMinutesLimit(v.toInt()),
                    ),
                    if (state.dailyMinutesLimit > 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Used today: ${state.minutesUsedToday} min',
                          style: GlassTextStyles.bodySmall,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                  title: 'Behaviour', icon: LucideIcons.shieldAlert),
              GlassContainer(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                child: Column(
                  children: [
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.search),
                      title: const Text('Force SafeSearch'),
                      value: state.forceSafeSearch,
                      onChanged: controller.setForceSafeSearch,
                    ),
                    const SubtleDivider(indent: 32),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.eyeOff),
                      title: const Text('Lock incognito mode'),
                      value: state.lockIncognito,
                      onChanged: controller.setLockIncognito,
                    ),
                    const SubtleDivider(indent: 32),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(LucideIcons.lock),
                      title: const Text('Require PIN to exit'),
                      value: state.requirePinToExit,
                      onChanged: controller.setRequirePinToExit,
                    ),
                    const SubtleDivider(indent: 32),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(LucideIcons.key),
                      title: Text(
                          state.pinHash == null
                              ? 'Set a PIN'
                              : 'Change PIN',
                          style: GlassTextStyles.bodyMedium),
                      subtitle: Text(
                          state.pinHash == null
                              ? 'PIN will be required to disable restrictions'
                              : 'A PIN is set',
                          style: GlassTextStyles.bodySmall),
                      onTap: () => _changePin(context, controller),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              if (state.enabled)
                GlassContainer(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(LucideIcons.info,
                          size: 16, color: theme.secondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Allow-list overrides block-list. When a site matches any rule it is denied.',
                          style: GlassTextStyles.bodySmall,
                        ),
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

  List<Restriction> _filterByType(RestrictionState s, RestrictionType t) =>
      s.rules.where((r) => r.type == t).toList();

  Future<void> _ensurePin(
      BuildContext context, RestrictionsController c) async {
    if (c.state.pinHash != null) return;
    final pin = await _askPin(context, confirm: false);
    if (pin != null && pin.isNotEmpty) {
      await c.setPin(pin);
    }
  }

  Future<void> _changePin(
      BuildContext context, RestrictionsController c) async {
    final pin = await _askPin(context, confirm: true);
    if (pin != null && pin.isNotEmpty) {
      await c.setPin(pin);
    }
  }

  Future<String?> _askPin(BuildContext context, {required bool confirm}) async {
    final c = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text(confirm ? 'Set new PIN' : 'Set a PIN',
            style: GlassTextStyles.titleSmall),
        content: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          obscureText: true,
          style: const TextStyle(color: GlassColors.textPrimary),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL',
                  style: TextStyle(color: GlassColors.textMuted))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('SAVE'),
          ),
        ],
      ),
    );
    return result;
  }

  Future<void> _addRule(BuildContext context, RestrictionType type,
      RestrictionsController controller) async {
    final c = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: GlassColors.backgroundCard,
        title: Text(_titleFor(type), style: GlassTextStyles.titleSmall),
        content: TextField(
          controller: c,
          style: const TextStyle(color: GlassColors.textPrimary),
          decoration: InputDecoration(
            hintText: _hintFor(type),
            hintStyle: const TextStyle(color: GlassColors.textMuted),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('CANCEL',
                  style: TextStyle(color: GlassColors.textMuted))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, c.text),
            child: const Text('ADD'),
          ),
        ],
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    await controller.addRule(Restriction(
      id: controller.newId(),
      type: type,
      value: result.trim(),
    ));
  }

  String _titleFor(RestrictionType t) {
    switch (t) {
      case RestrictionType.allowList:
        return 'Add to allow list';
      case RestrictionType.blockList:
        return 'Add to block list';
      case RestrictionType.keyword:
        return 'Add blocked keyword';
      case RestrictionType.timeLimit:
        return 'Time limit';
    }
  }

  String _hintFor(RestrictionType t) {
    switch (t) {
      case RestrictionType.allowList:
        return 'example.com';
      case RestrictionType.blockList:
        return 'example.com';
      case RestrictionType.keyword:
        return 'any text';
      case RestrictionType.timeLimit:
        return 'minutes';
    }
  }
}

class _AddRuleButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _AddRuleButton(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: GlassColors.glassWhite,
          border: Border.all(color: GlassColors.glassBorder, width: 0.5),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Icon(icon, size: 14, color: GlassColors.textSecondary),
            const SizedBox(height: 4),
            Text(label,
                style: GlassTextStyles.labelSmall.copyWith(fontSize: 9)),
          ],
        ),
      ),
    );
  }
}

class _RuleTile extends StatelessWidget {
  final Restriction rule;
  const _RuleTile({required this.rule});
  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Icon(
        rule.type == RestrictionType.allowList
            ? LucideIcons.checkCircle
            : rule.type == RestrictionType.blockList
                ? LucideIcons.ban
                : LucideIcons.textCursorInput,
        size: 14,
        color: rule.type == RestrictionType.allowList
            ? GlassColors.accentCyan
            : GlassColors.accentPink,
      ),
      title: Text(rule.value, style: GlassTextStyles.bodyMedium),
      trailing: IconButton(
        icon: const Icon(LucideIcons.x, size: 14, color: GlassColors.textMuted),
        onPressed: () =>
            context.read<RestrictionsController>().removeRule(rule.id),
      ),
    );
  }
}

class _Slider extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String suffix;
  final ValueChanged<double> onChanged;
  const _Slider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.suffix,
    required this.onChanged,
  });
  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeController>().currentEffectiveTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: GlassTextStyles.bodyMedium)),
            Text('${value.toInt()} $suffix',
                style: GlassTextStyles.bodySmall.copyWith(
                    color: theme.secondary, fontWeight: FontWeight.bold)),
          ],
        ),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
