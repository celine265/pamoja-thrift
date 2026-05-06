import 'package:flutter/material.dart';
import '../../providers/seller_dashboard_provider.dart';
import '../../theme/app_theme.dart';

class FilterChips extends StatelessWidget {
  final TimeFilter selectedTimeFilter;
  final StatusFilter selectedStatusFilter;
  final String? customDateRangeLabel;
  final ValueChanged<TimeFilter> onTimeFilterChanged;
  final ValueChanged<StatusFilter> onStatusFilterChanged;
  final VoidCallback? onCustomDateTap;

  const FilterChips({
    super.key,
    required this.selectedTimeFilter,
    required this.selectedStatusFilter,
    this.customDateRangeLabel,
    required this.onTimeFilterChanged,
    required this.onStatusFilterChanged,
    this.onCustomDateTap,
  });

  @override
  Widget build(BuildContext context) {
    final timeFilters = [TimeFilter.today, TimeFilter.thisWeek, TimeFilter.thisMonth];
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ...timeFilters.map((filter) {
                final isSelected = filter == selectedTimeFilter;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: ChoiceChip(
                    label: Text(_getTimeFilterLabel(filter)),
                    selected: isSelected,
                    onSelected: (_) => onTimeFilterChanged(filter),
                    backgroundColor: AppColors.surface,
                    selectedColor: AppColors.primary.withValues(alpha: 0.15),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? AppColors.primary : AppColors.textSecondary,
                    ),
                    side: BorderSide(
                      color: isSelected ? AppColors.primary : AppColors.divider,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                );
              }),
              Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  avatar: Icon(
                    Icons.calendar_today,
                    size: 16,
                    color: selectedTimeFilter == TimeFilter.custom
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                  label: Text(
                    customDateRangeLabel ?? 'Custom',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: selectedTimeFilter == TimeFilter.custom
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                  ),
                  selected: selectedTimeFilter == TimeFilter.custom,
                  onSelected: (_) => onCustomDateTap?.call(),
                  backgroundColor: AppColors.surface,
                  selectedColor: AppColors.primary.withValues(alpha: 0.15),
                  side: BorderSide(
                    color: selectedTimeFilter == TimeFilter.custom
                        ? AppColors.primary
                        : AppColors.divider,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: StatusFilter.values.map((filter) {
              final isSelected = filter == selectedStatusFilter;
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.sm),
                child: ChoiceChip(
                  label: Text(_getStatusFilterLabel(filter)),
                  selected: isSelected,
                  onSelected: (_) => onStatusFilterChanged(filter),
                  backgroundColor: AppColors.surface,
                  selectedColor: _getStatusFilterColor(filter).withValues(alpha: 0.15),
                  labelStyle: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isSelected 
                        ? _getStatusFilterColor(filter) 
                        : AppColors.textSecondary,
                  ),
                  side: BorderSide(
                    color: isSelected 
                        ? _getStatusFilterColor(filter) 
                        : AppColors.divider,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  String _getTimeFilterLabel(TimeFilter filter) {
    switch (filter) {
      case TimeFilter.today:
        return 'Today';
      case TimeFilter.thisWeek:
        return 'This Week';
      case TimeFilter.thisMonth:
        return 'This Month';
      case TimeFilter.custom:
        return 'Custom';
    }
  }

  String _getStatusFilterLabel(StatusFilter filter) {
    switch (filter) {
      case StatusFilter.all:
        return 'All';
      case StatusFilter.completed:
        return 'Completed';
      case StatusFilter.pending:
        return 'Pending';
      case StatusFilter.cancelled:
        return 'Cancelled';
    }
  }

  Color _getStatusFilterColor(StatusFilter filter) {
    switch (filter) {
      case StatusFilter.all:
        return AppColors.primary;
      case StatusFilter.completed:
        return AppColors.success;
      case StatusFilter.pending:
        return AppColors.warning;
      case StatusFilter.cancelled:
        return AppColors.error;
    }
  }
}