import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/services/mock_market_feed.dart';

/// Modal bottom sheet allowing real-time adjustment of the mock market tick
/// frequency from 1 to 100 ticks/sec, including Stress Test presets.
class TickRateSheet extends ConsumerWidget {
  const TickRateSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const TickRateSheet(),
    );
  }

  static const List<({String label, int rate, String subtitle})> _presets = [
    (label: 'Normal', rate: 2, subtitle: '2/s'),
    (label: 'Active', rate: 10, subtitle: '10/s'),
    (label: 'Stress Test', rate: 60, subtitle: '60/s'),
    (label: 'Max', rate: 100, subtitle: '100/s'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feed = ref.watch(marketFeedProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: ValueListenableBuilder<int>(
          valueListenable: feed.ticksPerSecondListenable,
          builder: (context, currentRate, _) {
            final bool isStress = currentRate >= 50;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.borderSubtle,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Market Tick Rate',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Control live feed throughput for performance stress testing',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: (isStress
                                ? AppTheme.profitGreen
                                : AppTheme.primaryAccent)
                            .withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isStress
                              ? AppTheme.profitGreen
                              : AppTheme.primaryAccent,
                        ),
                      ),
                      child: Text(
                        '$currentRate ticks/s',
                        style: AppTheme.tabularStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isStress
                              ? AppTheme.profitGreen
                              : AppTheme.primaryAccent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: isStress
                        ? AppTheme.profitGreen
                        : AppTheme.primaryAccent,
                    thumbColor: isStress
                        ? AppTheme.profitGreen
                        : AppTheme.primaryAccent,
                    inactiveTrackColor: AppTheme.borderSubtle,
                  ),
                  child: Slider(
                    value: currentRate.toDouble(),
                    min: 1,
                    max: 100,
                    divisions: 99,
                    onChanged: (value) {
                      feed.setTicksPerSecond(value.round());
                    },
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '1/s',
                      style: AppTheme.tabularStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    Text(
                      isStress
                          ? 'HIGH-FREQUENCY STRESS MODE (50+ ticks/s)'
                          : 'Standard Market Cadence',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isStress
                            ? AppTheme.profitGreen
                            : AppTheme.textSecondary,
                      ),
                    ),
                    Text(
                      '100/s',
                      style: AppTheme.tabularStyle(
                        fontSize: 11,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text(
                  'Quick Presets',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _presets.map((preset) {
                    final selected = currentRate == preset.rate;
                    return ChoiceChip(
                      label: Text('${preset.label} (${preset.subtitle})'),
                      selected: selected,
                      onSelected: (_) => feed.setTicksPerSecond(preset.rate),
                      selectedColor: AppTheme.primaryAccent.withValues(alpha: 0.2),
                      backgroundColor: AppTheme.scaffoldBackground,
                      side: BorderSide(
                        color: selected
                            ? AppTheme.primaryAccent
                            : AppTheme.borderSubtle,
                      ),
                      labelStyle: AppTheme.tabularStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? AppTheme.primaryAccent
                            : AppTheme.textPrimary,
                      ),
                    );
                  }).toList(),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
