import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/weather_provider.dart';
import '../../providers/theme_settings.dart';

class CitySelector extends StatelessWidget {
  const CitySelector({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WeatherProvider>();
    final theme = context.watch<ThemeSettings>().colors;
    final locations = provider.savedLocations;

    if (locations.length <= 1) return const SizedBox.shrink();

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: locations.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final isSelected = index == provider.selectedLocationIndex;
          return GestureDetector(
            onTap: () => provider.switchLocation(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isSelected
                    ? theme.primary.withAlpha(50)
                    : const Color(0x10FFFFFF),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected ? theme.primary : const Color(0x1AFFFFFF),
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    LucideIcons.mapPin,
                    size: 12,
                    color: isSelected ? theme.primary : const Color(0xB3FFFFFF),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    locations[index].name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color:
                          isSelected ? theme.primary : const Color(0xB3FFFFFF),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
