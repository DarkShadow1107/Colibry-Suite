enum UnitCategory {
  length,
  weight,
  temperature,
  currency,
  area,
  volume,
  speed,
  time,
  data,
}

class UnitInfo {
  final String name;
  final String symbol;
  final double toBase;

  const UnitInfo(this.name, this.symbol, this.toBase);
}

class UnitConversionData {
  static const Map<UnitCategory, List<UnitInfo>> units = {
    UnitCategory.length: [
      UnitInfo('Micrometers', 'µm', 0.000001),
      UnitInfo('Millimeters', 'mm', 0.001),
      UnitInfo('Centimeters', 'cm', 0.01),
      UnitInfo('Decimeters', 'dm', 0.1),
      UnitInfo('Meters', 'm', 1.0),
      UnitInfo('Kilometers', 'km', 1000.0),
      UnitInfo('Inches', 'in', 0.0254),
      UnitInfo('Feet', 'ft', 0.3048),
      UnitInfo('Yards', 'yd', 0.9144),
      UnitInfo('Miles', 'mi', 1609.344),
      UnitInfo('Nautical Miles', 'nmi', 1852.0),
      UnitInfo('Light Years', 'ly', 9.461e15),
    ],
    UnitCategory.weight: [
      UnitInfo('Micrograms', 'µg', 0.000000001),
      UnitInfo('Milligrams', 'mg', 0.000001),
      UnitInfo('Grams', 'g', 0.001),
      UnitInfo('Kilograms', 'kg', 1.0),
      UnitInfo('Metric Tons', 't', 1000.0),
      UnitInfo('Ounces', 'oz', 0.0283495),
      UnitInfo('Pounds', 'lbs', 0.453592),
      UnitInfo('Stone', 'st', 6.35029),
      UnitInfo('US Tons (short)', 'ton(US)', 907.185),
      UnitInfo('UK Tons (long)', 'ton(UK)', 1016.05),
      UnitInfo('Carats', 'ct', 0.0002),
    ],
    UnitCategory.temperature: [
      UnitInfo('Celsius', 'C', 0),
      UnitInfo('Fahrenheit', 'F', 0),
      UnitInfo('Kelvin', 'K', 0),
      UnitInfo('Rankine', 'R', 0),
    ],
    UnitCategory.currency: [
      UnitInfo('Euro', 'EUR', 1.0),
      UnitInfo('US Dollar', 'USD', 1.08),
      UnitInfo('British Pound', 'GBP', 0.85),
      UnitInfo('Japanese Yen', 'JPY', 162.0),
      UnitInfo('Swiss Franc', 'CHF', 0.96),
      UnitInfo('Canadian Dollar', 'CAD', 1.48),
      UnitInfo('Australian Dollar', 'AUD', 1.66),
      UnitInfo('Chinese Yuan', 'CNY', 7.83),
      UnitInfo('Romanian Leu', 'RON', 4.97),
      UnitInfo('Indian Rupee', 'INR', 91.5),
      UnitInfo('Brazilian Real', 'BRL', 6.05),
      UnitInfo('Mexican Peso', 'MXN', 21.7),
      UnitInfo('South Korean Won', 'KRW', 1495.0),
      UnitInfo('Singapore Dollar', 'SGD', 1.45),
      UnitInfo('Hong Kong Dollar', 'HKD', 8.46),
      UnitInfo('New Zealand Dollar', 'NZD', 1.83),
      UnitInfo('Swedish Krona', 'SEK', 11.42),
      UnitInfo('Norwegian Krone', 'NOK', 11.78),
      UnitInfo('Turkish Lira', 'TRY', 35.8),
      UnitInfo('South African Rand', 'ZAR', 20.6),
    ],
    UnitCategory.area: [
      UnitInfo('Square Micrometers', 'µm²', 1e-12),
      UnitInfo('Square Millimeters', 'mm²', 0.000001),
      UnitInfo('Square Centimeters', 'cm²', 0.0001),
      UnitInfo('Square Meters', 'm²', 1.0),
      UnitInfo('Square Kilometers', 'km²', 1000000.0),
      UnitInfo('Hectares', 'ha', 10000.0),
      UnitInfo('Acres', 'ac', 4046.86),
      UnitInfo('Square Inches', 'in²', 0.00064516),
      UnitInfo('Square Feet', 'ft²', 0.092903),
      UnitInfo('Square Yards', 'yd²', 0.836127),
      UnitInfo('Square Miles', 'mi²', 2589988.0),
    ],
    UnitCategory.volume: [
      UnitInfo('Cubic Millimeters', 'mm³', 1e-9),
      UnitInfo('Milliliters', 'mL', 0.000001),
      UnitInfo('Centiliters', 'cL', 0.00001),
      UnitInfo('Deciliters', 'dL', 0.0001),
      UnitInfo('Liters', 'L', 0.001),
      UnitInfo('Cubic Meters', 'm³', 1.0),
      UnitInfo('Cubic Inches', 'in³', 0.0000163871),
      UnitInfo('Cubic Feet', 'ft³', 0.0283168),
      UnitInfo('Cubic Yards', 'yd³', 0.764555),
      UnitInfo('US Teaspoons', 'tsp', 0.00000492892),
      UnitInfo('US Tablespoons', 'tbsp', 0.0000147868),
      UnitInfo('US Cups', 'cup', 0.000236588),
      UnitInfo('US Pints', 'pt', 0.000473176),
      UnitInfo('US Quarts', 'qt', 0.000946353),
      UnitInfo('US Gallons', 'gal', 0.00378541),
      UnitInfo('UK Gallons', 'gal(UK)', 0.00454609),
    ],
    UnitCategory.speed: [
      UnitInfo('Meters per second', 'm/s', 1.0),
      UnitInfo('Kilometers per hour', 'km/h', 0.277778),
      UnitInfo('Miles per hour', 'mph', 0.44704),
      UnitInfo('Knots', 'kn', 0.514444),
      UnitInfo('Feet per second', 'ft/s', 0.3048),
      UnitInfo('Mach', 'Ma', 343.0),
    ],
    UnitCategory.time: [
      UnitInfo('Nanoseconds', 'ns', 1e-9),
      UnitInfo('Microseconds', 'µs', 1e-6),
      UnitInfo('Milliseconds', 'ms', 0.001),
      UnitInfo('Seconds', 's', 1.0),
      UnitInfo('Minutes', 'min', 60.0),
      UnitInfo('Hours', 'h', 3600.0),
      UnitInfo('Days', 'd', 86400.0),
      UnitInfo('Weeks', 'wk', 604800.0),
      UnitInfo('Months (30d)', 'mo', 2592000.0),
      UnitInfo('Years (365d)', 'yr', 31536000.0),
      UnitInfo('Decades', 'dec', 315360000.0),
    ],
    UnitCategory.data: [
      UnitInfo('Bits', 'b', 0.125),
      UnitInfo('Nibbles', 'nib', 0.5),
      UnitInfo('Bytes', 'B', 1.0),
      UnitInfo('Kilobytes', 'KB', 1024.0),
      UnitInfo('Megabytes', 'MB', 1048576.0),
      UnitInfo('Gigabytes', 'GB', 1073741824.0),
      UnitInfo('Terabytes', 'TB', 1099511627776.0),
      UnitInfo('Petabytes', 'PB', 1125899906842624.0),
      UnitInfo('Kibibytes', 'KiB', 1024.0),
      UnitInfo('Mebibytes', 'MiB', 1048576.0),
      UnitInfo('Gibibytes', 'GiB', 1073741824.0),
    ],
  };

  static const Map<UnitCategory, String> categoryNames = {
    UnitCategory.length: 'LENGTH',
    UnitCategory.weight: 'WEIGHT',
    UnitCategory.temperature: 'TEMPERATURE',
    UnitCategory.currency: 'CURRENCY',
    UnitCategory.area: 'AREA',
    UnitCategory.volume: 'VOLUME',
    UnitCategory.speed: 'SPEED',
    UnitCategory.time: 'TIME',
    UnitCategory.data: 'DATA',
  };

  static double convert(
    UnitCategory category,
    double value,
    String fromSymbol,
    String toSymbol,
  ) {
    if (!value.isFinite) return 0.0;
    if (category == UnitCategory.temperature) {
      return _convertTemperature(value, fromSymbol, toSymbol);
    }
    final unitList = UnitConversionData.units[category]!;
    final from = unitList.firstWhere(
      (u) => u.symbol == fromSymbol,
      orElse: () => unitList.first,
    );
    final to = unitList.firstWhere(
      (u) => u.symbol == toSymbol,
      orElse: () => unitList.first,
    );
    if (category == UnitCategory.currency) {
      // Currency rates are expressed as units per EUR, so conversion is
      // source-rate divided by destination-rate rather than a physical
      // unit's value-to-base multiplication.
      return value * from.toBase / to.toBase;
    }
    final baseValue = value * from.toBase;
    return baseValue / to.toBase;
  }

  static double _convertTemperature(double value, String from, String to) {
    double celsius;
    switch (from) {
      case 'C':
        celsius = value;
        break;
      case 'F':
        celsius = (value - 32) * 5 / 9;
        break;
      case 'K':
        celsius = value - 273.15;
        break;
      case 'R':
        celsius = (value - 491.67) * 5 / 9;
        break;
      default:
        celsius = value;
    }
    switch (to) {
      case 'C':
        return celsius;
      case 'F':
        return celsius * 9 / 5 + 32;
      case 'K':
        return celsius + 273.15;
      case 'R':
        return (celsius + 273.15) * 9 / 5;
      default:
        return celsius;
    }
  }
}
