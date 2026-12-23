import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

enum DateFilterPreset {
  today,
  yesterday,
  last7Days,
  thisMonth,
  customDay,
  customRange,
  all,
}

class DateFilterController extends ChangeNotifier {
  DateFilterPreset _preset = DateFilterPreset.today;
  DateTime _selectedDay = _stripTime(DateTime.now());
  DateTimeRange? _customRange;

  DateFilterPreset get preset => _preset;
  DateTime get selectedDay => _selectedDay;
  DateTimeRange? get customRange => _customRange;

  static DateTime _stripTime(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool get canStepForward {
    final today = _stripTime(DateTime.now());
    if (_preset == DateFilterPreset.today) return false;
    if (_preset == DateFilterPreset.yesterday ||
        _preset == DateFilterPreset.customDay) {
      return _selectedDay.isBefore(today);
    }
    return false;
  }

  bool get canStepBackward =>
      _preset == DateFilterPreset.today ||
      _preset == DateFilterPreset.yesterday ||
      _preset == DateFilterPreset.customDay;

  void selectPreset(DateFilterPreset preset) {
    final today = _stripTime(DateTime.now());
    _preset = preset;
    if (preset == DateFilterPreset.today) {
      _selectedDay = today;
      _customRange = null;
    } else if (preset == DateFilterPreset.yesterday) {
      _selectedDay = today.subtract(const Duration(days: 1));
      _customRange = null;
    }
    notifyListeners();
  }

  void stepDay(int delta) {
    final today = _stripTime(DateTime.now());
    final base = _preset == DateFilterPreset.today
        ? today
        : _preset == DateFilterPreset.yesterday
            ? today.subtract(const Duration(days: 1))
            : _selectedDay;

    final next = base.add(Duration(days: delta));
    if (next.isAfter(today)) return;

    _selectedDay = next;
    _customRange = null;
    if (isSameDay(next, today)) {
      _preset = DateFilterPreset.today;
    } else if (isSameDay(next, today.subtract(const Duration(days: 1)))) {
      _preset = DateFilterPreset.yesterday;
    } else {
      _preset = DateFilterPreset.customDay;
    }
    notifyListeners();
  }

  Future<void> pickSingleDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDay,
      firstDate: DateTime(2024, 1, 1),
      lastDate: now,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: AppColors.onPrimary,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;

    final clean = _stripTime(picked);
    final today = _stripTime(now);
    _selectedDay = clean;
    _customRange = null;
    if (isSameDay(clean, today)) {
      _preset = DateFilterPreset.today;
    } else if (isSameDay(clean, today.subtract(const Duration(days: 1)))) {
      _preset = DateFilterPreset.yesterday;
    } else {
      _preset = DateFilterPreset.customDay;
    }
    notifyListeners();
  }

  Future<void> pickDateRange(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      initialDateRange: _customRange ??
          DateTimeRange(
            start: _stripTime(now).subtract(const Duration(days: 6)),
            end: _stripTime(now),
          ),
      firstDate: DateTime(2024, 1, 1),
      lastDate: now,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: AppColors.onPrimary,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;

    _customRange = DateTimeRange(
      start: _stripTime(picked.start),
      end: _stripTime(picked.end),
    );
    _preset = DateFilterPreset.customRange;
    notifyListeners();
  }

  /// Returns true if [timestamp] falls inside the active date filter.
  bool matches(DateTime timestamp) {
    final d = _stripTime(timestamp);
    final today = _stripTime(DateTime.now());

    switch (_preset) {
      case DateFilterPreset.today:
        return isSameDay(d, today);
      case DateFilterPreset.yesterday:
        return isSameDay(d, today.subtract(const Duration(days: 1)));
      case DateFilterPreset.last7Days:
        final start = today.subtract(const Duration(days: 6));
        return !d.isBefore(start) && !d.isAfter(today);
      case DateFilterPreset.thisMonth:
        return d.year == today.year && d.month == today.month;
      case DateFilterPreset.customDay:
        return isSameDay(d, _selectedDay);
      case DateFilterPreset.customRange:
        if (_customRange == null) return true;
        return !d.isBefore(_customRange!.start) &&
            !d.isAfter(_customRange!.end);
      case DateFilterPreset.all:
        return true;
    }
  }

  /// Convenience helper for Firestore `Timestamp` fields.
  /// Unresolved server timestamps (`null`) are treated as `DateTime.now()`.
  bool matchesTimestamp(dynamic rawTs) {
    final dt = rawTs is Timestamp ? rawTs.toDate().toLocal() : DateTime.now();
    return matches(dt);
  }

  String get displayLabel {
    switch (_preset) {
      case DateFilterPreset.today:
        return 'Today · ${_formatShort(_selectedDay)}';
      case DateFilterPreset.yesterday:
        return 'Yesterday · ${_formatShort(_selectedDay)}';
      case DateFilterPreset.last7Days:
        return 'Last 7 days';
      case DateFilterPreset.thisMonth:
        return 'This month';
      case DateFilterPreset.customDay:
        return _formatFull(_selectedDay);
      case DateFilterPreset.customRange:
        if (_customRange == null) return 'Custom range';
        return '${_formatShort(_customRange!.start)} – '
            '${_formatShort(_customRange!.end)}';
      case DateFilterPreset.all:
        return 'All dates';
    }
  }

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static String _formatShort(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  static String _formatFull(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';
}
