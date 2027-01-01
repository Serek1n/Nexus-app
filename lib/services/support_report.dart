/// Убирает из текста всё, что даёт доступ к серверам: ключи-ссылки,
/// UUID, пароли и пути ссылок подписок (в них токен). Адреса серверов
/// остаются — по ним поддержка поймёт, с каким сервером беда.
String redactSecrets(String text) {
  var t = text;
  t = t.replaceAll(
      RegExp(r'\b(vless|vmess|trojan|ss|ssr|socks|hysteria2?|hy2?|tuic|anytls|wireguard|wg|naive(?:\+https|\+quic)?)://\S+',
          caseSensitive: false),
      '<ключ скрыт>');
  t = t.replaceAllMapped(RegExp(r'\bhttps?://([^/\s:]+)(:\d+)?\S*'),
      (m) => 'https://${m[1]}${m[2] ?? ''}/…');
  t = t.replaceAll(
      RegExp(r'\b[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\b'),
      '<uuid>');
  t = t.replaceAllMapped(
      RegExp(r'\b(password|pass|auth|pbk|sid|obfs-password|token|publickey|presharedkey|private_key|secretkey)=([^&\s;,]+)',
          caseSensitive: false),
      (m) => '${m[1]}=<скрыто>');
  // То же в JSON-форме: кусок конфига ядра в тексте ошибки
  // («"password":"…"», «"secretKey": "…"»).
  t = t.replaceAllMapped(
      RegExp(
          r'"(password|pass|auth|id|user|secretKey|privateKey|preSharedKey|publicKey|shortId|token|seed)"\s*:\s*"[^"]*"',
          caseSensitive: false),
      (m) => '"${m[1]}":"<скрыто>"');
  // Ключи WireGuard и Reality — base64 на 43–44 символа.
  t = t.replaceAll(RegExp(r'(?<![A-Za-z0-9+/_-])[A-Za-z0-9+/_-]{43}={0,1}(?![A-Za-z0-9+/_=-])'),
      '<ключ>');
  // Bearer-токены (вход через бота) и Authorization.
  t = t.replaceAllMapped(
      RegExp(r'(Bearer|Basic)\s+[A-Za-z0-9._~+/=-]{8,}', caseSensitive: false),
      (m) => '${m[1]} <скрыто>');
  return t;
}
