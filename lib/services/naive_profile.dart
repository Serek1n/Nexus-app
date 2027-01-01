/// Ссылки NaiveProxy используют TLS (HTTPS) или QUIC.
const naiveSchemes = ['naive', 'naive+https', 'naive+quic'];

const naiveOutboundProtocol = 'nexus-naive';

final _naivePrefix =
    RegExp(r'^naive(?:\+https|\+quic)?://', caseSensitive: false);

bool isNaiveLink(String link) => _naivePrefix.hasMatch(link.trimLeft());

/// Разбирает ссылку и отбрасывает настройки, которые клиент не применяет.
({Uri endpoint, String name})? parseNaiveLink(String link) {
  final input = link.trim();
  final prefix = _naivePrefix.matchAsPrefix(input);
  if (prefix == null) return null;
  final quic = prefix.group(0)!.toLowerCase().startsWith('naive+quic');
  // Parse as HTTPS, so an explicit port 0 is not normalized as the
  // default of an unknown URI scheme.
  final uri = Uri.tryParse('https://${input.substring(prefix.end)}');
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      (uri.path.isNotEmpty && uri.path != '/') ||
      uri.hasQuery ||
      uri.host.contains(',') ||
      uri.port > 65535 ||
      (uri.hasPort && uri.port == 0)) {
    return null;
  }

  try {
    final parts = uri.userInfo.split(':');
    if (uri.userInfo.isNotEmpty && (parts.length < 2 || parts.first.isEmpty)) {
      return null;
    }
    // Запятые в NaiveProxy разделяют цепочку прокси. Кодируем компоненты
    // авторизации по отдельности, чтобы они всегда оставались частью URI.
    final userInfo = uri.userInfo.isEmpty
        ? ''
        : '${Uri.encodeComponent(Uri.decodeComponent(parts.first))}:'
            '${Uri.encodeComponent(Uri.decodeComponent(parts.skip(1).join(':')))}';
    final endpoint = Uri(
      scheme: quic ? 'quic' : 'https',
      userInfo: userInfo,
      host: uri.host,
      port: uri.hasPort ? uri.port : 443,
    );
    final label = Uri.decodeComponent(uri.fragment).trim();
    return (endpoint: endpoint, name: label.isEmpty ? uri.host : label);
  } on FormatException {
    return null;
  }
}
