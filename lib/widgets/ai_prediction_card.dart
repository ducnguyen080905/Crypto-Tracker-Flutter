import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/Cryptocurrency.dart';
import 'package:crytoapp/models/GraphPoint.dart';
import 'package:crytoapp/models/ai_service.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:flutter/material.dart';

class AIPredictionCard extends StatefulWidget {
  final CryptoCurrency coin;
  final List<GraphPoint> Function() getPoints;

  const AIPredictionCard({
    super.key,
    required this.coin,
    required this.getPoints,
  });

  @override
  State<AIPredictionCard> createState() => _AIPredictionCardState();
}

class _AIPredictionCardState extends State<AIPredictionCard> {
  AIPrediction? _result;
  bool _loading = false;

  Future<void> _run() async {
    setState(() => _loading = true);
    final r = await AIService.predict(widget.coin, widget.getPoints());
    if (!mounted) return;
    setState(() {
      _result = r;
      _loading = false;
    });
  }

  Widget _probBar(BuildContext context, String label, double v, Color c) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(label, style: AppText.caption(context, size: 12.5)),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (v / 100).clamp(0.0, 1.0),
                minHeight: 7,
                backgroundColor: p.surfaceAlt,
                valueColor: AlwaysStoppedAnimation<Color>(c),
              ),
            ),
          ),
          SizedBox(
            width: 52,
            child: Text(
              '${v.toStringAsFixed(1)}%',
              textAlign: TextAlign.right,
              style: AppText.number(context, size: 12.5, color: c),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricBox(
      BuildContext context, String title, String value, Color valueColor) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.small),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppText.caption(context, size: 11.5)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppText.number(context, size: 14, color: valueColor),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final r = _result;
    final ptsCount = widget.getPoints().length;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_outlined,
                  color: AppColors.accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Kịch bản AI 24h tới (USD)',
                  style: AppText.title(context, size: 15),
                ),
              ),
              if (r != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    r.isLocal ? 'Ước lượng cục bộ' : 'Gemini AI',
                    style: AppText.caption(context, size: 11),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.s),
          if (r == null)
            Text(
              'Phân tích chuỗi giá (${ptsCount > 0 ? "$ptsCount điểm" : "dữ liệu 24h"}), '
              'biến động và thanh khoản để ước tính xác suất tăng/giảm và vùng giá USD.',
              style: AppText.caption(context, size: 13),
            )
          else ...[
            _probBar(context, 'Tăng', r.upProb, AppColors.success),
            _probBar(context, 'Đi ngang', r.sidewaysProb, AppColors.accent),
            _probBar(context, 'Giảm', r.downProb, AppColors.danger),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: _metricBox(
                    context,
                    'Mục tiêu 24h (AI)',
                    CurrencyFormatter.usd(r.targetPrice),
                    AppColors.accent,
                  ),
                ),
                const SizedBox(width: AppSpacing.s),
                Expanded(
                  child: _metricBox(
                    context,
                    'Mức rủi ro',
                    r.risk,
                    r.risk == 'Cao'
                        ? AppColors.danger
                        : (r.risk == 'Thấp'
                            ? AppColors.success
                            : AppColors.warning),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s),
            _metricBox(
              context,
              'Vùng giá dự kiến (AI)',
              '${CurrencyFormatter.usd(r.rangeLow)}  →  ${CurrencyFormatter.usd(r.rangeHigh)}',
              p.textPrimary,
            ),
            const SizedBox(height: AppSpacing.m),
            Text(r.summary, style: AppText.body(context, size: 13)),
            if (r.basis.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s),
              Text('Cơ sở phân tích:',
                  style: AppText.title(context, size: 12.5)),
              const SizedBox(height: 4),
              for (final b in r.basis)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('• ', style: AppText.caption(context, size: 12.5)),
                      Expanded(
                        child: Text(b, style: AppText.caption(context, size: 12.5)),
                      ),
                    ],
                  ),
                ),
            ],
            const SizedBox(height: AppSpacing.s),
            Text(
              'Nội dung do AI tạo từ dữ liệu thị trường, chỉ để tham khảo, không phải lời khuyên đầu tư.',
              style: AppText.caption(context, size: 11),
            ),
          ],
          const SizedBox(height: AppSpacing.m),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _loading ? null : _run,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.auto_awesome_outlined, size: 18),
              label: Text(
                _loading
                    ? 'Đang phân tích...'
                    : (r == null ? 'Chạy phân tích AI' : 'Phân tích lại'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
