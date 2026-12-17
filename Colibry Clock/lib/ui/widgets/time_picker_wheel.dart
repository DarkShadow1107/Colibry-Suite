import 'package:flutter/material.dart';
import '../theme/colors.dart';

class TimePickerWheel extends StatefulWidget {
  final int initialHour;
  final int initialMinute;
  final bool initialIsPm;
  final ValueChanged<int> onHourChanged;
  final ValueChanged<int> onMinuteChanged;
  final ValueChanged<bool> onIsPmChanged;

  const TimePickerWheel({
    super.key,
    required this.initialHour,
    required this.initialMinute,
    required this.initialIsPm,
    required this.onHourChanged,
    required this.onMinuteChanged,
    required this.onIsPmChanged,
  });

  @override
  State<TimePickerWheel> createState() => _TimePickerWheelState();
}

class _TimePickerWheelState extends State<TimePickerWheel> {
  late FixedExtentScrollController _hourController;
  late FixedExtentScrollController _minuteController;
  late FixedExtentScrollController _ampmController;

  @override
  void initState() {
    super.initState();
    _hourController =
        FixedExtentScrollController(initialItem: widget.initialHour - 1);
    _minuteController =
        FixedExtentScrollController(initialItem: widget.initialMinute);
    _ampmController =
        FixedExtentScrollController(initialItem: widget.initialIsPm ? 1 : 0);
  }

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    _ampmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 200,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildWheel(
            controller: _hourController,
            itemCount: 12,
            itemBuilder: (index) => Text(
              (index + 1).toString().padLeft(2, '0'),
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
            ),
            onChanged: (index) => widget.onHourChanged(index + 1),
            width: 70,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 2),
            child: Text(':',
                style: TextStyle(
                    fontSize: 28,
                    color: GlassColors.textSecondary,
                    fontWeight: FontWeight.w300)),
          ),
          _buildWheel(
            controller: _minuteController,
            itemCount: 60,
            itemBuilder: (index) => Text(
              index.toString().padLeft(2, '0'),
              style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
            ),
            onChanged: (index) => widget.onMinuteChanged(index),
            width: 70,
          ),
          const SizedBox(width: 8),
          _buildWheel(
            controller: _ampmController,
            itemCount: 2,
            itemBuilder: (index) => Text(
              index == 0 ? 'AM' : 'PM',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white),
            ),
            onChanged: (index) => widget.onIsPmChanged(index == 1),
            width: 55,
          ),
        ],
      ),
    );
  }

  Widget _buildWheel({
    required FixedExtentScrollController controller,
    required int itemCount,
    required Widget Function(int) itemBuilder,
    required ValueChanged<int> onChanged,
    required double width,
  }) {
    return SizedBox(
      width: width,
      child: ListWheelScrollView.useDelegate(
        controller: controller,
        itemExtent: 52,
        diameterRatio: 1.5,
        perspective: 0.004,
        onSelectedItemChanged: onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          builder: (context, index) => SizedBox(
            height: 52,
            child: Center(child: itemBuilder(index)),
          ),
          childCount: itemCount,
        ),
      ),
    );
  }
}
