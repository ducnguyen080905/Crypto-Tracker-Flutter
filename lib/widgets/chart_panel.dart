import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/chart_timeframe.dart';
import 'package:crytoapp/providers/graph_provider.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/widgets/charts/time_series_chart.dart';
import 'package:crytoapp/widgets/coin_widgets.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:flutter/material.dart';

/// Thanh chọn khung thời gian (1H, 24H, 7D, ...). Co giãn đều theo chiều rộng.
class TimeframeSelector extends StatelessWidget {
  final List<ChartTimeframe> frames;
  final ChartTimeframe selected;
  final ValueChanged<ChartTimeframe> onChanged;

  const TimeframeSelector({
    super.key,
    required this.frames,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.small + 2),
      ),
      child: Row(
        children: [
          for (final f in frames)
            Expanded(
              child: Semantics(
                button: true,
                selected: f == selected,
                label: 'Khung ${f.label}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(f),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: f == selected ? p.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(AppRadius.small),
                    ),
                    child: Text(
                      f.label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            f == selected ? FontWeight.w600 : FontWeight.w400,
                        color: f == selected
                            ? AppColors.accent
                            : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Khung biểu đồ: chọn khung thời gian + biểu đồ + các trạng thái
/// loading / lỗi / trống. Dùng chung cho biểu đồ giá coin và biểu đồ danh mục.
class ChartPanel extends StatelessWidget {
  final ChartState state;
  final List<ChartTimeframe> frames;
  final ChartTimeframe selected;
  final ValueChanged<ChartTimeframe> onTimeframeChanged;
  final VoidCallback onRetry;
  final double height;
  final String? footnote;

  /// Chuỗi lỗi riêng (vd. thiếu dữ liệu một số coin của danh mục).
  final String? customError;

  const ChartPanel({
    super.key,
    required this.state,
    required this.frames,
    required this.selected,
    required this.onTimeframeChanged,
    required this.onRetry,
    this.height = 240,
    this.footnote,
    this.customError,
  });

  @override
  Widget build(BuildContext context) {
    final bool hasData = state.hasData;
    final bool loadingNoData =
        state.status == ChartStatus.loading && !hasData && customError == null;
    final bool failedNoData =
        (customError != null || state.status == ChartStatus.error) && !hasData;

    Widget body;
    if (loadingNoData) {
      body = const InlineLoading(label: 'Đang tải biểu đồ...');
    } else if (failedNoData) {
      body = ErrorState(
        title: 'Không tải được biểu đồ',
        message: customError ?? state.error?.userMessage ?? 'Đã xảy ra lỗi.',
        onRetry: onRetry,
      );
    } else if (!hasData) {
      body = const EmptyState(
        icon: Icons.show_chart_rounded,
        title: 'Chưa có dữ liệu biểu đồ',
      );
    } else {
      final first = state.points.first.price;
      final last = state.points.last.price;
      final double? pct = first > 0 ? (last - first) / first * 100 : null;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Thay đổi ${selected.label}',
                  style: AppText.caption(context)),
              const SizedBox(width: 8),
              ChangeBadge(value: pct, fontSize: 12),
              const Spacer(),
              if (state.status == ChartStatus.loading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(child: TimeSeriesChart(points: state.points, height: height)),
          if (state.status == ChartStatus.error) ...[
            const SizedBox(height: 6),
            InfoBanner(
              message:
                  '${state.error?.userMessage ?? 'Lỗi tải dữ liệu'} Đang hiển thị dữ liệu đã lưu.',
            ),
          ],
          if (footnote != null) ...[
            const SizedBox(height: 6),
            Text(footnote!, style: AppText.caption(context, size: 11)),
          ],
        ],
      );
    }

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.m),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TimeframeSelector(
            frames: frames,
            selected: selected,
            onChanged: onTimeframeChanged,
          ),
          const SizedBox(height: AppSpacing.m),
          SizedBox(
            height: height + 64,
            child: body,
          ),
        ],
      ),
    );
  }
}

/// Giá trị đơn lẻ dùng cho phần đầu biểu đồ ở các màn hình khác.
String chartLastPrice(ChartState s) => s.hasData
    ? CurrencyFormatter.usd(s.points.last.price)
    : CurrencyFormatter.placeholder;
