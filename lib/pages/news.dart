import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/news_item.dart';
import 'package:crytoapp/services/coingecko_service.dart';
import 'package:crytoapp/widgets/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class CryptoNewsList extends StatefulWidget {
  const CryptoNewsList({super.key});

  @override
  State<CryptoNewsList> createState() => _CryptoNewsListState();
}

class _CryptoNewsListState extends State<CryptoNewsList> {
  static List<NewsItem> _cache = [];
  final NewsService _service = NewsService();
  bool _loading = _cache.isEmpty;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_cache.isEmpty) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = _cache.isEmpty;
      _error = null;
    });
    try {
      final items = await _service.fetchNews();
      if (!mounted) return;
      if (items.isNotEmpty) _cache = items;
      setState(() {
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.userMessage;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Không thể tải tin tức lúc này.';
        _loading = false;
      });
    }
  }

  String _formatRelative(DateTime? d) {
    if (d == null) return '';
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'Vừa xong';
    if (diff.inMinutes < 60) return '${diff.inMinutes} phút trước';
    if (diff.inHours < 24) return '${diff.inHours} giờ trước';
    if (diff.inDays < 7) return '${diff.inDays} ngày trước';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _openUrl(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được liên kết bài viết.')),
      );
    }
  }

  void _openDetail(NewsItem item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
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
                Text(
                  '${item.source}${item.publishedAt != null ? " · ${_formatRelative(item.publishedAt)}" : ""}',
                  style: AppText.caption(context, size: 12),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            if (item.imageUrl.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.s),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.network(
                    item.imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.m),
            Text(item.title, style: AppText.title(context, size: 18)),
            if (item.author.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Tác giả: ${item.author}',
                  style: AppText.caption(context, size: 12)),
            ],
            const SizedBox(height: AppSpacing.m),
            Text(
              item.description.isEmpty
                  ? 'Nhấn nút bên dưới để đọc nội dung đầy đủ tại nguồn.'
                  : item.description,
              style: AppText.body(context, size: 14.5),
            ),
            if (item.link.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _openUrl(item.link),
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: const Text('Đọc bài viết gốc'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _cache.isEmpty) {
      return const LoadingState(itemCount: 5);
    }

    if (_cache.isEmpty) {
      return ErrorState(
        title: 'Không tải được tin tức',
        message: _error ?? 'Không có bài viết nào.',
        onRetry: _load,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.l),
        itemCount: _cache.length + (_error != null ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.m),
        itemBuilder: (context, index) {
          if (_error != null && index == 0) {
            return InfoBanner(
              message: '$_error Đang hiển thị tin đã tải trước đó.',
            );
          }
          final item = _cache[_error != null ? index - 1 : index];
          return _NewsCard(
            item: item,
            timeLabel: _formatRelative(item.publishedAt),
            onTap: () => _openDetail(item),
          );
        },
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  final NewsItem item;
  final String timeLabel;
  final VoidCallback onTap;

  const _NewsCard({
    required this.item,
    required this.timeLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return AppCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (item.imageUrl.isNotEmpty)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                item.imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: p.surfaceAlt,
                  alignment: Alignment.center,
                  child: Icon(Icons.article_outlined,
                      size: 32, color: p.textSecondary),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.m),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      item.source,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accent,
                      ),
                    ),
                    if (timeLabel.isNotEmpty) ...[
                      Text(' · ', style: AppText.caption(context, size: 11.5)),
                      Text(timeLabel,
                          style: AppText.caption(context, size: 11.5)),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title(context, size: 15.5),
                ),
                if (item.description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    item.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.caption(context, size: 13),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
