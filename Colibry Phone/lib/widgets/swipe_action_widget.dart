import 'package:flutter/material.dart';

class SwipeActionWidget extends StatelessWidget {
  final Widget child;
  final VoidCallback onCall;
  final VoidCallback onMessage;
  final double borderRadius;

  const SwipeActionWidget({
    super.key,
    required this.child,
    required this.onCall,
    required this.onMessage,
    this.borderRadius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Dismissible(
        key: UniqueKey(),
        direction: DismissDirection.horizontal,
        confirmDismiss: (direction) async {
          if (direction == DismissDirection.startToEnd) {
            onCall();
          } else if (direction == DismissDirection.endToStart) {
            onMessage();
          }
          return false;
        },
        background: _buildActionPill(
          context,
          Icons.call,
          'Call',
          Alignment.centerLeft,
          true,
        ),
        secondaryBackground: _buildActionPill(
          context,
          Icons.message,
          'Message',
          Alignment.centerRight,
          false,
        ),
        child: child,
      ),
    );
  }

  Widget _buildActionPill(
    BuildContext context,
    IconData icon,
    String label,
    Alignment alignment,
    bool isCall,
  ) {
    final color = isCall ? Colors.green.shade600 : Colors.blue.shade600;
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children:
            alignment == Alignment.centerLeft
                ? [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ]
                : [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: Colors.white, size: 22),
                  ),
                ],
      ),
    );
  }
}
