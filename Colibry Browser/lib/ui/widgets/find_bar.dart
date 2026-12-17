import 'dart:async';
import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/theme/colors.dart';
import '../../core/theme/text_styles.dart';
import 'granite/granite_view.dart';

class FindBar extends StatefulWidget {
  final GraniteController? controller;
  final VoidCallback onClose;
  const FindBar({super.key, required this.controller, required this.onClose});

  @override
  State<FindBar> createState() => _FindBarState();
}

class _FindBarState extends State<FindBar> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  StreamSubscription? _findSub;
  int _activeIndex = 0;
  int _totalMatches = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
      if (widget.controller != null) {
        _findSub = widget.controller!.onFindResult.listen((r) {
          if (mounted) {
            setState(() {
              _activeIndex = r.active;
              _totalMatches = r.total;
            });
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _findSub?.cancel();
    _controller.dispose();
    _focus.dispose();
    widget.controller?.clearFind();
    super.dispose();
  }

  void _search(String query) {
    final c = widget.controller;
    if (c == null) return;
    if (query.isEmpty) {
      c.clearFind();
      setState(() {
        _activeIndex = 0;
        _totalMatches = 0;
      });
      return;
    }
    c.findAll(query);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: GlassColors.glassWhite,
        border: Border.all(color: GlassColors.glassBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: [
          const Icon(LucideIcons.search,
              size: 14, color: GlassColors.textMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focus,
              style: GlassTextStyles.bodyMedium
                  .copyWith(color: GlassColors.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Find in page',
                hintStyle: GlassTextStyles.bodyMedium
                    .copyWith(color: GlassColors.textMuted),
              ),
              onChanged: (v) => _search(v),
              onSubmitted: (_) {
                widget.controller?.findNext(forward: true);
              },
            ),
          ),
          if (_totalMatches > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '${_activeIndex + 1}/$_totalMatches',
                style: GlassTextStyles.bodySmall
                    .copyWith(color: GlassColors.textSecondary, fontSize: 11),
              ),
            ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.arrowUp,
                size: 14, color: GlassColors.textMuted),
            onPressed: () {
              widget.controller?.findNext(forward: false);
            },
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.arrowDown,
                size: 14, color: GlassColors.textMuted),
            onPressed: () {
              widget.controller?.findNext(forward: true);
            },
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.x,
                size: 14, color: GlassColors.textMuted),
            onPressed: widget.onClose,
          ),
        ],
      ),
    );
  }
}
