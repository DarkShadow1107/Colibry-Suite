class CalcHistoryEntry {
  final String id;
  final String expression;
  final String result;
  final DateTime timestamp;

  CalcHistoryEntry({
    required this.id,
    required this.expression,
    required this.result,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'expression': expression,
    'result': result,
    'timestamp': timestamp.toIso8601String(),
  };

  factory CalcHistoryEntry.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final expression = json['expression'];
    final result = json['result'];
    final rawTimestamp = json['timestamp'];
    final timestamp = rawTimestamp is String
        ? DateTime.tryParse(rawTimestamp)
        : null;

    if (id is! String ||
        expression is! String ||
        result is! String ||
        timestamp == null) {
      throw const FormatException('Invalid calculation history entry');
    }

    return CalcHistoryEntry(
      id: id,
      expression: expression,
      result: result,
      timestamp: timestamp,
    );
  }
}
