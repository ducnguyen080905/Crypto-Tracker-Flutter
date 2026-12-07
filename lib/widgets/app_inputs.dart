import 'package:crytoapp/constants/Themes.dart';
import 'package:flutter/material.dart';

/// Ô tìm kiếm dùng thống nhất. Nếu [onTap] khác null, nó hoạt động như một
/// nút mở màn hình tìm kiếm (chỉ đọc).
class AppSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onTap;
  final bool autofocus;

  const AppSearchField({
    super.key,
    this.controller,
    this.hint = 'Tìm theo tên hoặc ký hiệu (BTC, ETH...)',
    this.onChanged,
    this.onTap,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      onTap: onTap,
      readOnly: onTap != null,
      autofocus: autofocus,
      textInputAction: TextInputAction.search,
      style: AppText.body(context),
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        prefixIcon: Icon(Icons.search_rounded, size: 20, color: p.textSecondary),
        suffixIcon: (controller != null && onTap == null)
            ? ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller!,
                builder: (_, v, __) => v.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Xoá',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          controller!.clear();
                          onChanged?.call('');
                        },
                      ),
              )
            : null,
      ),
    );
  }
}

/// Bộ lọc dạng chip cuộn ngang (Market Filter).
class FilterChips<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onChanged;

  const FilterChips({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: values.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.s),
        itemBuilder: (_, i) {
          final v = values[i];
          final bool active = v == selected;
          return ChoiceChip(
            label: Text(labelOf(v)),
            selected: active,
            showCheckmark: false,
            onSelected: (_) => onChanged(v),
            backgroundColor: p.surface,
            selectedColor: AppColors.accent,
            side: BorderSide(color: active ? AppColors.accent : p.border),
            labelStyle: TextStyle(
              fontSize: 13,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              color: active ? Colors.white : p.textPrimary,
            ),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill)),
            visualDensity: VisualDensity.compact,
          );
        },
      ),
    );
  }
}
