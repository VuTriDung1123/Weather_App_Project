import 'dart:async';
import 'package:flutter/material.dart';
import '../utils/weather_formatter.dart';

/// Displays the live wall-clock time of the viewed city using its UTC offset.
///
/// Rebuilds ONLY itself and ONLY when the `HH:mm` minute actually changes,
/// preventing full-screen rebuilds and PageController leaks every second.
class LiveCityClock extends StatefulWidget {
  final int timezoneOffsetSeconds;
  final TextStyle? timeStyle;
  final TextStyle? offsetStyle;
  final bool showUtcOffset;

  const LiveCityClock({
    super.key,
    required this.timezoneOffsetSeconds,
    this.timeStyle,
    this.offsetStyle,
    this.showUtcOffset = true,
  });

  @override
  State<LiveCityClock> createState() => _LiveCityClockState();
}

class _LiveCityClockState extends State<LiveCityClock> {
  Timer? _timer;
  late String _formattedTime;

  @override
  void initState() {
    super.initState();
    _formattedTime = _computeTime();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(covariant LiveCityClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.timezoneOffsetSeconds != widget.timezoneOffsetSeconds) {
      _formattedTime = _computeTime();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _computeTime() {
    final cityNow = DateTime.now()
        .toUtc()
        .add(Duration(seconds: widget.timezoneOffsetSeconds));
    return WeatherFormatter.formatHourMinute(cityNow);
  }

  void _tick() {
    final next = _computeTime();
    if (next != _formattedTime && mounted) {
      setState(() => _formattedTime = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final offsetLabel =
        WeatherFormatter.formatUtcOffset(widget.timezoneOffsetSeconds);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _formattedTime,
          style: widget.timeStyle ??
              const TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w300,
                color: Colors.white,
                letterSpacing: 1.5,
              ),
        ),
        if (widget.showUtcOffset)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              offsetLabel,
              style: widget.offsetStyle ??
                  const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
            ),
          ),
      ],
    );
  }
}
