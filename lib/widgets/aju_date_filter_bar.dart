import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../state/date_filter_controller.dart';

class AjuDateFilterBar extends StatelessWidget {
  const AjuDateFilterBar({
    super.key,
    required this.controller,
    this.showRangePresets = true,
  });

  final DateFilterController controller;
  final bool showRangePresets;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _StepButton(
                  icon: Icons.chevron_left,
                  enabled: controller.canStepBackward,
                  onTap: () => controller.stepDay(-1),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: InkWell(
                    onTap: () => controller.pickSingleDate(context),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 16,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              controller.displayLabel,
                              style: AppTheme.label(13),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(
                            Icons.expand_more,
                            size: 18,
                            color: AppColors.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _StepButton(
                  icon: Icons.chevron_right,
                  enabled: controller.canStepForward,
                  onTap: () => controller.stepDay(1),
                ),
              ],
            ),
            if (showRangePresets) ...[
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _PresetChip(
                      label: 'Today',
                      active: controller.preset == DateFilterPreset.today,
                      onTap: () =>
                          controller.selectPreset(DateFilterPreset.today),
                    ),
                    const SizedBox(width: 6),
                    _PresetChip(
                      label: 'Yesterday',
                      active: controller.preset == DateFilterPreset.yesterday,
                      onTap: () =>
                          controller.selectPreset(DateFilterPreset.yesterday),
                    ),
                    const SizedBox(width: 6),
                    _PresetChip(
                      label: '7 Days',
                      active: controller.preset == DateFilterPreset.last7Days,
                      onTap: () =>
                          controller.selectPreset(DateFilterPreset.last7Days),
                    ),
                    const SizedBox(width: 6),
                    _PresetChip(
                      label: 'This Month',
                      active: controller.preset == DateFilterPreset.thisMonth,
                      onTap: () =>
                          controller.selectPreset(DateFilterPreset.thisMonth),
                    ),
                    const SizedBox(width: 6),
                    _PresetChip(
                      label: 'Range',
                      active: controller.preset == DateFilterPreset.customRange,
                      onTap: () => controller.pickDateRange(context),
                    ),
                    const SizedBox(width: 6),
                    _PresetChip(
                      label: 'All',
                      active: controller.preset == DateFilterPreset.all,
                      onTap: () =>
                          controller.selectPreset(DateFilterPreset.all),
                    ),
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(
          icon,
          size: 20,
          color: enabled
              ? AppColors.textPrimary
              : AppColors.textSecondary.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.primarySoft : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTheme.label(
            12,
            color: active ? AppColors.primary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
