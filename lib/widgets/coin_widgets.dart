import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/utils/currency_formatter.dart';
import 'package:flutter/material.dart';

/// Logo coin tròn. Tự rơi về chữ cái đầu khi không có ảnh hoặc ảnh lỗi.
class CoinAvatar extends StatelessWidget {
  final String imageUrl;
  final String fallbackText;
  final double size;

  const CoinAvatar({
    super.key,
    required this.imageUrl,
    required this.fallbackText,
    this.size = 36,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final String letter =
        fallbackText.isEmpty ? '?' : fallbackText.substring(0, 1).toUpperCase();
    final Widget fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.surfaceAlt, shape: BoxShape.circle),
      child: Text(letter,
          style: TextStyle(
              fontSize: size * 0.42,
              fontWeight: FontWeight.w600,
              color: p.textSecondary)),
    );
    if (imageUrl.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
        loadingBuilder: (context, child, progress) =>
            progress == null ? child : fallback,
      ),
    );
  }
}

/// Nhãn phần trăm biến động (xanh khi tăng, đỏ khi giảm).
class ChangeBadge extends StatelessWidget {
  final double? value;
  final double fontSize;
  final bool filled;

  const ChangeBadge(
      {super.key, required this.value, this.fontSize = 12, this.filled = true});

  @override
  Widget build(BuildContext context) {
    final Color color = value == null
        ? context.palette.textSecondary
        : AppColors.change(value);
    final Text text = Text(
      CurrencyFormatter.percent(value),
      style: AppText.number(context, size: fontSize, color: color),
    );
    if (!filled) return text;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: text,
    );
  }
}

/// Ô thống kê: nhãn nhỏ + giá trị.
class StatTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const StatTile(
      {super.key, required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.m),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: context.palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.caption(context)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: AppText.number(context,
                    size: 15, color: valueColor ?? context.palette.textPrimary)),
          ),
        ],
      ),
    );
  }
}
