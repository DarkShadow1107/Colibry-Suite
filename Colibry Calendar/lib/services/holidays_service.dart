import 'package:flutter/material.dart';

class Holiday {
  final String name;
  final DateTime date;
  final String country;
  const Holiday(
      {required this.name, required this.date, required this.country});
}

class HolidaysService {
  static DateTime _fixed(int year, int month, int day) =>
      DateTime(year, month, day);
  static DateTime _easterSunday(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(year, month, day);
  }

  static List<Holiday> forYear(int year, {String country = 'US'}) {
    final list = <Holiday>[];
    switch (country) {
      case 'US':
        list.addAll([
          Holiday(
              name: "New Year's Day", date: _fixed(year, 1, 1), country: 'US'),
          Holiday(
              name: 'MLK Jr. Day',
              date: _nthWeekday(year, 1, 3, 1),
              country: 'US'),
          Holiday(
              name: 'Presidents Day',
              date: _nthWeekday(year, 2, 3, 1),
              country: 'US'),
          Holiday(
              name: 'Memorial Day',
              date: _lastWeekday(year, 5, 1),
              country: 'US'),
          Holiday(
              name: 'Independence Day',
              date: _fixed(year, 7, 4),
              country: 'US'),
          Holiday(
              name: 'Labor Day',
              date: _nthWeekday(year, 9, 1, 1),
              country: 'US'),
          Holiday(
              name: 'Thanksgiving',
              date: _nthWeekday(year, 11, 4, 4),
              country: 'US'),
          Holiday(
              name: 'Christmas Day', date: _fixed(year, 12, 25), country: 'US'),
        ]);
        break;
      case 'GB':
        list.addAll([
          Holiday(
              name: "New Year's Day", date: _fixed(year, 1, 1), country: 'GB'),
          Holiday(
              name: 'Good Friday',
              date: _easterSunday(year).subtract(const Duration(days: 2)),
              country: 'GB'),
          Holiday(
              name: 'Easter Monday',
              date: _easterSunday(year).add(const Duration(days: 1)),
              country: 'GB'),
          Holiday(
              name: 'Early May Bank Holiday',
              date: _nthWeekday(year, 5, 1, 1),
              country: 'GB'),
          Holiday(
              name: 'Spring Bank Holiday',
              date: _lastWeekday(year, 5, 1),
              country: 'GB'),
          Holiday(
              name: 'Summer Bank Holiday',
              date: _lastWeekday(year, 8, 1),
              country: 'GB'),
          Holiday(
              name: 'Christmas Day', date: _fixed(year, 12, 25), country: 'GB'),
          Holiday(
              name: 'Boxing Day', date: _fixed(year, 12, 26), country: 'GB'),
        ]);
        break;
      case 'RO':
        list.addAll([
          Holiday(
              name: "New Year's Day", date: _fixed(year, 1, 1), country: 'RO'),
          Holiday(name: 'Epiphany', date: _fixed(year, 1, 6), country: 'RO'),
          Holiday(
              name: 'Good Friday',
              date: _easterSunday(year).subtract(const Duration(days: 2)),
              country: 'RO'),
          Holiday(
              name: 'Easter Sunday', date: _easterSunday(year), country: 'RO'),
          Holiday(
              name: 'Easter Monday',
              date: _easterSunday(year).add(const Duration(days: 1)),
              country: 'RO'),
          Holiday(name: 'Labour Day', date: _fixed(year, 5, 1), country: 'RO'),
          Holiday(
              name: 'National Day', date: _fixed(year, 12, 1), country: 'RO'),
          Holiday(
              name: 'Christmas Day', date: _fixed(year, 12, 25), country: 'RO'),
          Holiday(
              name: 'Boxing Day', date: _fixed(year, 12, 26), country: 'RO'),
        ]);
        break;
      default:
        list.addAll([
          Holiday(
              name: "New Year's Day",
              date: _fixed(year, 1, 1),
              country: country),
          Holiday(
              name: 'Labour Day', date: _fixed(year, 5, 1), country: country),
          Holiday(
              name: 'Christmas Day',
              date: _fixed(year, 12, 25),
              country: country),
        ]);
    }
    return list;
  }

  static DateTime _nthWeekday(int year, int month, int n, int weekday) {
    final first = DateTime(year, month, 1);
    final diff = (weekday - first.weekday) % 7;
    return DateTime(year, month, 1 + diff + 7 * (n - 1));
  }

  static DateTime _lastWeekday(int year, int month, int weekday) {
    final last = DateTime(year, month + 1, 0);
    final diff = (last.weekday - weekday) % 7;
    return DateTime(year, month, last.day - diff);
  }

  static const List<({String code, String name, Color color})>
      availableCountries = [
    (code: 'US', name: 'United States', color: Color(0xFF1E88E5)),
    (code: 'GB', name: 'United Kingdom', color: Color(0xFF8A2BE2)),
    (code: 'RO', name: 'Romania', color: Color(0xFFFFCC00)),
  ];
}
