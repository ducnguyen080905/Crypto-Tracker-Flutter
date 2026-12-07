import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/utils/signal_analyzer.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:flutter/material.dart';

/// Màu và nhãn trạng thái theo kết luận của [SignalAnalyzer].
Color verdictColor(SignalVerdict v) {
  switch (v) {
    case SignalVerdict.buy:
      return AppColors.success;
    case SignalVerdict.caution:
      return AppColors.danger;
    case SignalVerdict.watch:
      return AppColors.warning;
  }
}

/// Thẻ hiển thị minh bạch toàn bộ cơ sở tại sao AI / hệ thống định lượng
/// đánh giá Nghiêng về MUA / QUAN SÁT / THẬN TRỌNG cho một đồng coin.
class SignalBasisCard extends StatefulWidget {
  final CryptoCurrency coin;
  final SignalAnalysis analysis;
  final bool initiallyExpanded;

  const SignalBasisCard({
    super.key,
    required this.coin,
    required this.analysis,
    this.initiallyExpanded = true,
  });

  @override
  State<SignalBasisCard> createState() => _SignalBasisCardState();
}

class _SignalBasisCardState extends State<SignalBasisCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = widget.analysis;
    final Color vc = verdictColor(a.verdict);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Cơ sở đánh giá tín hiệu',
                        style: AppText.title(context, size: 15)),
                    const SizedBox(height: 2),
                    Text(
                      'Tính từ dữ liệu thị trường USD thực tế',
                      style: AppText.caption(context, size: 11.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: vc.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.small),
                ),
                child: Text(
                  '${a.verdictLabel} (${a.score >= 0 ? '+${a.score}' : '${a.score}'})',
                  style: AppText.number(context, size: 12, color: vc),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.m),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.small),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.summary, style: AppText.body(context, size: 13.5)),
                const SizedBox(height: 4),
                Text(
                  'Quy tắc chấm điểm: mỗi chỉ báo +1 (ủng hộ), 0 (trung tính), -1 (cảnh báo). '
                  'Tổng điểm ≥ +${SignalAnalyzer.buyThreshold} → Nghiêng về MUA; '
                  '≤ ${SignalAnalyzer.cautionThreshold} → THẬN TRỌNG.',
                  style: AppText.caption(context, size: 11.5),
                ),
              ],
            ),
          ),
          if (a.factors.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.s),
            InkWell(
              borderRadius: BorderRadius.circular(AppRadius.small),
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Text(
                      _expanded
                          ? 'Ẩn chi tiết ${a.factors.length} chỉ báo'
                          : 'Xem chi tiết ${a.factors.length} chỉ báo',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: AppColors.accent,
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded) ...[
              const Divider(height: 12),
              for (int i = 0; i < a.factors.length; i++) ...[
                _FactorRow(factor: a.factors[i]),
                if (i < a.factors.length - 1) const Divider(height: 14),
              ],
            ],
          ],
          const SizedBox(height: AppSpacing.s),
          Text(
            'Lưu ý: Phân tích định lượng chỉ mang tính tham khảo từ biến động giá, không phải lời khuyên đầu tư.',
            style: AppText.caption(context, size: 11),
          ),
        ],
      ),
    );
  }
}

class _FactorRow extends StatelessWidget {
  final SignalFactor factor;

  const _FactorRow({required this.factor});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final Color badgeColor = factor.score > 0
        ? AppColors.success
        : (factor.score < 0 ? AppColors.danger : p.textSecondary);
    final String badgeText = factor.score > 0
        ? '+1 Ủng hộ'
        : (factor.score < 0 ? '-1 Cảnh báo' : 'Tham khảo');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(factor.name,
                  style: AppText.title(context, size: 13.5)),
            ),
            Text(factor.value, style: AppText.number(context, size: 13)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: badgeColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(factor.reason, style: AppText.caption(context, size: 12)),
      ],
    );
  }
}

/// Mở bottom sheet giải thích cơ sở đề xuất cho [coin].
void showSignalBasisSheet(BuildContext context, CryptoCurrency coin) {
  final analysis = SignalAnalyzer.analyze(coin);
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.all(AppSpacing.l),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${coin.name} (${coin.symbolUpper})',
                  style: AppText.title(context, size: 18),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          SignalBasisCard(
            coin: coin,
            analysis: analysis,
            initiallyExpanded: true,
          ),
        ],
      ),
    ),
  );
}
