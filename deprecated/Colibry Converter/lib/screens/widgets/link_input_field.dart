import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../core/theme/glass_colors.dart';
import '../../core/theme/zenith_theme.dart';

class LinkInputField extends StatefulWidget {
  final Function(String) onSubmit;
  final ValueChanged<String>? onChanged;
  final bool isLoading;

  const LinkInputField({
    super.key,
    required this.onSubmit,
    this.onChanged,
    this.isLoading = false,
  });

  @override
  State<LinkInputField> createState() => _LinkInputFieldState();
}

class _LinkInputFieldState extends State<LinkInputField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = ZenithTheme.of(context);
    return Container(
          decoration: BoxDecoration(
            color: GlassColors.glassWhite,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _focusNode.hasFocus
                  ? GlassColors.accentCyan
                  : GlassColors.glassBorder,
              width: _focusNode.hasFocus ? 1.2 : 0.5,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: GlassColors.textPrimary,
                  ),
                  onChanged: widget.onChanged,
                  decoration: const InputDecoration(
                    hintText: 'Paste YouTube or YouTube Music link...',
                    hintStyle: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: GlassColors.textMuted,
                    ),
                    filled: true,
                    fillColor: Colors.transparent,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                  onSubmitted: (_) => _submit(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: IconButton(
                  onPressed: widget.isLoading ? null : _submit,
                  icon: widget.isLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: theme.colors.secondary,
                          ),
                        )
                      : Icon(
                          LucideIcons.arrowRight,
                          size: 20,
                          color: theme.colors.secondary,
                        ),
                ),
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 400.ms, delay: 200.ms)
        .slideY(begin: 0.05, duration: 400.ms, delay: 200.ms);
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) {
      widget.onSubmit(text);
    }
  }
}
