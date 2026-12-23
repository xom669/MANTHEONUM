/// URL source detection with honest preview-unavailable fallback.
/// Instagram frequently blocks automated link previews; always persist the
/// URL and domain cleanly so nothing is lost.
class UrlMetadata {
  const UrlMetadata({
    required this.normalizedUrl,
    required this.domain,
    required this.source,
    required this.previewStatus,
    required this.suggestedTitle,
  });

  final String normalizedUrl;
  final String domain;
  final String source;
  final String previewStatus; // 'pending' | 'unavailable'
  final String suggestedTitle;

  static UrlMetadata inspect(String rawUrl) {
    var trimmed = rawUrl.trim();
    if (!trimmed.startsWith('http://') && !trimmed.startsWith('https://')) {
      trimmed = 'https://$trimmed';
    }
    final uri = Uri.tryParse(trimmed);
    final host = (uri?.host ?? trimmed).toLowerCase().replaceFirst(RegExp(r'^www\.'), '');

    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      return UrlMetadata(
        normalizedUrl: trimmed,
        domain: host,
        source: 'youtube',
        previewStatus: 'pending',
        suggestedTitle: 'YouTube Video ($host)',
      );
    }

    if (host.contains('instagram.com')) {
      return UrlMetadata(
        normalizedUrl: trimmed,
        domain: host,
        source: 'instagram',
        previewStatus: 'unavailable',
        suggestedTitle: 'Instagram Link ($host)',
      );
    }

    if (host.contains('github.com')) {
      final path = uri?.pathSegments.take(2).join('/') ?? '';
      return UrlMetadata(
        normalizedUrl: trimmed,
        domain: host,
        source: 'github',
        previewStatus: 'pending',
        suggestedTitle: path.isNotEmpty ? path : 'GitHub ($host)',
      );
    }

    if (host == 'x.com' || host.contains('twitter.com')) {
      return UrlMetadata(
        normalizedUrl: trimmed,
        domain: host,
        source: 'x',
        previewStatus: 'unavailable',
        suggestedTitle: 'Post on $host',
      );
    }

    return UrlMetadata(
      normalizedUrl: trimmed,
      domain: host,
      source: 'web',
      previewStatus: 'pending',
      suggestedTitle: host.isNotEmpty ? host : trimmed,
    );
  }
}
