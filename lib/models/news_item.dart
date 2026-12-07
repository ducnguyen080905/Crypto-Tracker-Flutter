/// Bài viết tin tức (RSS Cointelegraph qua rss2json).
class NewsItem {
  final String title;
  final String imageUrl;
  final String source;
  final String author;
  final String description;
  final String link;
  final DateTime? publishedAt;

  const NewsItem({
    required this.title,
    required this.imageUrl,
    required this.source,
    required this.author,
    required this.description,
    required this.link,
    required this.publishedAt,
  });

  static String stripHtml(String html) {
    return html
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&#8217;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// rss2json trả `pubDate` dạng "2026-11-17 02:00:00" theo UTC.
  static DateTime? parseDate(dynamic raw) {
    if (raw == null) return null;
    final String s = raw.toString().trim();
    if (s.isEmpty) return null;
    final DateTime? direct = DateTime.tryParse(
        s.contains('T') || s.endsWith('Z') ? s : '${s.replaceFirst(' ', 'T')}Z');
    return direct?.toLocal();
  }

  static NewsItem? tryParse(dynamic raw, {String source = 'Cointelegraph'}) {
    if (raw is! Map) return null;
    final String title = stripHtml(raw['title']?.toString() ?? '');
    if (title.isEmpty) return null;
    String image = '';
    final dynamic enclosure = raw['enclosure'];
    if (enclosure is Map && enclosure['link'] != null) {
      image = enclosure['link'].toString();
    }
    if (image.isEmpty && raw['thumbnail'] != null) {
      image = raw['thumbnail'].toString();
    }
    return NewsItem(
      title: title,
      imageUrl: image,
      source: source,
      author: raw['author']?.toString().trim() ?? '',
      description: stripHtml(raw['description']?.toString() ?? ''),
      link: raw['link']?.toString() ?? '',
      publishedAt: parseDate(raw['pubDate']),
    );
  }
}
