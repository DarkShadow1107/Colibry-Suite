import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

class WeatherIconHelper {
  static IconData getIcon(int code, bool isDay) {
    switch (code) {
      case 0:
        return isDay ? LucideIcons.sun : LucideIcons.moon;
      case 1:
      case 2:
        return isDay ? LucideIcons.cloudSun : LucideIcons.cloudMoon;
      case 3:
        return LucideIcons.cloud;
      case 45:
      case 48:
        return LucideIcons.cloudFog;
      case 51:
      case 53:
      case 55:
        return LucideIcons.cloudDrizzle;
      case 61:
      case 63:
      case 65:
      case 80:
      case 81:
      case 82:
        return LucideIcons.cloudRain;
      case 71:
      case 73:
      case 75:
      case 77:
      case 85:
      case 86:
        return LucideIcons.cloudSnow;
      case 95:
      case 96:
      case 99:
        return LucideIcons.cloudLightning;
      default:
        return isDay ? LucideIcons.sun : LucideIcons.moon;
    }
  }
}
