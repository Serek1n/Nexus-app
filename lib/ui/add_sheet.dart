import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../platform/android_system.dart';
import '../services/account_link.dart';
import '../services/backup.dart';
import '../services/deep_links.dart';
import '../services/phone_link.dart';
import '../services/qr.dart';
import 'account_link_dialog.dart';
import 'app_scope.dart';
import 'backup_sheet.dart';
import 'send_to_tv.dart';
import 'share_sheet.dart' show QrPainter;
import 'theme.dart';
import 'widgets.dart';
import '../l10n.dart';

/// Для снимков экрана: QR-код с этим адресом, без настоящей страницы.
@visibleForTesting
String? debugPhoneLinkUrl;

/// Окно добавления подписки / сервера.
Future<void> showAddSheet(BuildContext context) async {
  final wide = MediaQuery.sizeOf(context).width >= 760;
  if (AppScope.read(context).isTv) {
    // Телевизор: QR-код для отправки с телефона + ввод вручную.
    await showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => const Dialog(
        insetPadding: EdgeInsets.all(24),
        child: SizedBox(width: 760, child: _AddForm(tv: true)),
      ),
    );
  } else if (wide) {
    await showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => const Dialog(
        insetPadding: EdgeInsets.all(24),
        child: SizedBox(width: 480, child: _AddForm()),
      ),
    );
  } else {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Container(
          decoration: BoxDecoration(
            color: NX.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
            border: Border(top: BorderSide(color: NX.strokeStrong)),
          ),
          child: const SafeArea(top: false, child: _AddForm(sheet: true)),
        ),
      ),
    );
  }
}

class _AddForm extends StatefulWidget {
  const _AddForm({this.sheet = false, this.tv = false});
  final bool sheet;
  final bool tv;

  @override
  State<_AddForm> createState() => _AddFormState();
}

class _AddFormState extends State<_AddForm> {
  final _ctrl = TextEditingController();
  bool _loading = false;
  String? _error;

  // ── Android TV: приём ссылки с телефона ──
  PhoneLink? _link;
  QrCode? _linkQr;
  bool _linkFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.tv) _startLink();
  }

  Future<void> _startLink() async {
    _link?.stop();
    final demo = debugPhoneLinkUrl;
    if (demo != null) {
      setState(() => _linkQr = QrCode.text(demo));
      return;
    }
    final l = await PhoneLink.start();
    if (!mounted) {
      l?.stop();
      return;
    }
    QrCode? qr;
    if (l != null) {
      try {
        qr = QrCode.text(l.url);
      } catch (_) {}
    }
    setState(() {
      _link = l;
      _linkQr = qr;
      _linkFailed = l == null || qr == null;
    });
    if (l == null) return;
    var text = await l.received;
    if (!mounted || _link != l) return;
    // С телефона подписка с запасными адресами приходит как nexus://add.
    if (text.toLowerCase().startsWith('nexus://')) {
      final p = DeepLinks.parse(text);
      text = (p == null || PhoneLink.parseTarget(p) != null) ? '' : p;
    }
    _ctrl.text = text;
    await _submit();
    // Не подошло (ошибка показана) — новый QR-код для следующей попытки.
    if (mounted && _error != null) unawaited(_startLink());
  }

  @override
  void dispose() {
    _link?.stop();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final t = data?.text?.trim() ?? '';
    if (t.isEmpty) {
      setState(() => _error = tr('Буфер обмена пуст'));
      return;
    }
    _ctrl.text = t;
    await _submit();
  }

  Future<void> _scan() async {
    setState(() => _error = null);
    try {
      final code = (await AndroidSystem.scanQr())?.trim();
      if (code == null) return; // пользователь закрыл сканер
      if (code.isEmpty) {
        setState(() => _error = tr('В QR-коде нет текста'));
        return;
      }
      _ctrl.text = code;
      await _submit();
    } catch (e) {
      final s = e.toString();
      setState(() =>
          _error = s.startsWith('Exception: ') ? s.substring(11) : s);
    }
  }

  Future<void> _submit() async {
    // QR-код телевизора (сканер или вставка) — это не подписка, а
    // предложение отправить подписку с этого телефона на телевизор.
    final tv = widget.tv ? null : PhoneLink.parseTarget(_ctrl.text);
    if (tv != null) {
      _ctrl.clear();
      final sent = await sendToTv(context, tv);
      if (sent && mounted) Navigator.of(context).pop();
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final app = AppScope.read(context);
      final String msg;
      if (Backup.looksLike(_ctrl.text)) {
        final r = await restoreBackup(context, _ctrl.text);
        if (r == null) return;
        msg = r;
      } else {
        msg = await app.importText(_ctrl.text);
      }
      // Ключи и ссылки подписок не оставляем в буфере обмена.
      if (app.settings.clearClipboard) {
        final clip = await Clipboard.getData(Clipboard.kTextPlain);
        if (clip?.text?.trim() == _ctrl.text.trim()) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop();
      toast(context, msg);
    } catch (e) {
      final s = e.toString();
      setState(() =>
          _error = s.startsWith('Exception: ') ? s.substring(11) : s);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _step(String n, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: NX.violet.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Text(n,
                style: TextStyle(
                    color: NX.violet, fontWeight: FontWeight.w800, fontSize: NXFont.sub)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text,
                style: TextStyle(color: NX.text2, fontSize: NXFont.title, height: 1.35)),
          ),
        ]),
      );

  /// Телевизор: QR-код страницы, куда с телефона вставляют ссылку.
  Widget _phoneBlock() {
    final qr = _linkQr;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(
        width: 196,
        height: 196,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: qr != null
            ? CustomPaint(painter: QrPainter(qr))
            : Center(
                child: _linkFailed
                    ? const Icon(Icons.wifi_off_rounded,
                        color: Color(0xFF8E8E9C), size: 40)
                    : const SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
              ),
      ),
      const SizedBox(width: 22),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr('С телефона'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: NXFont.h3)),
          const SizedBox(height: 12),
          if (_linkFailed)
            Text(
              tr('Телевизор не подключён к домашней сети по Wi-Fi или кабелю — введите ссылку вручную.'),
              style: TextStyle(color: NX.text2, fontSize: NXFont.title, height: 1.35),
            )
          else ...[
            _step('1', tr('Отсканируйте QR-код камерой телефона')),
            _step('2', tr('На открывшейся странице нажмите «Выбрать подписку в Nexus» — или вставьте ссылку из бота')),
            _step('3', tr('Нажмите «Отправить» — подписка появится здесь')),
            const SizedBox(height: 2),
            Text(tr('Телефон должен быть в той же сети Wi-Fi'),
                style: TextStyle(color: NX.text3, fontSize: NXFont.sub)),
          ],
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final body = _body(context);
    // Экран телевизора невысокий — окно прокручивается пультом.
    return widget.tv ? SingleChildScrollView(child: body) : body;
  }

  Widget _body(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(22, widget.sheet ? 12 : 24, 22, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.sheet)
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                    color: NX.strokeStrong,
                    borderRadius: BorderRadius.circular(4)),
              ),
            ),
          Text(tr('Добавить'),
              style: TextStyle(
                  fontFamily: NX.display,
                  fontWeight: FontWeight.w700,
                  fontSize: NXFont.h2)),
          const SizedBox(height: 6),
          Text(
            tr('Ссылка на подписку (https://…) или ключ сервера (vless://, vmess://, trojan://, ss://)'),
            style: TextStyle(color: NX.text2, fontSize: NXFont.body, height: 1.4),
          ),
          const SizedBox(height: 18),
          if (widget.tv) _phoneBlock(),
          // Большая кнопка «из буфера» — основной сценарий.
          if (!widget.tv) NeonCard(
            onTap: _loading ? null : _paste,
            active: true,
            accent: NX.violet,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                Icon(Icons.content_paste_go_rounded, color: NX.violet),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tr('Вставить из буфера обмена'),
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: NXFont.title)),
                      SizedBox(height: 2),
                      Text(tr('Скопируйте ссылку из бота и нажмите сюда'),
                          style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: NX.text3),
              ],
            ),
          ),
          if (Platform.isAndroid && !widget.tv) ...[
            const SizedBox(height: 10),
            NeonCard(
              onTap: _loading ? null : _scan,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  Icon(Icons.qr_code_scanner_rounded, color: NX.violet),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Сканировать QR-код'),
                            style: TextStyle(
                                fontWeight: FontWeight.w700, fontSize: NXFont.title)),
                        SizedBox(height: 2),
                        Text(tr('Наведите камеру на QR подписки или ключа'),
                            style:
                                TextStyle(color: NX.text2, fontSize: NXFont.sub)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: NX.text3),
                ],
              ),
            ),
          ],
          // Вход через бота: подписка приходит сама и потом обновляется.
          if (AccountLink.bots.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(children: [
              for (final k in AccountLink.bots.keys) ...[
                if (k != AccountLink.bots.keys.first) const SizedBox(width: 10),
                Expanded(
                  child: NeonCard(
                    onTap: _loading
                        ? null
                        : () async {
                            final ok = await showAccountLinkDialog(context, k);
                            if (ok && context.mounted) Navigator.of(context).pop();
                          },
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                    child: Row(children: [
                      Icon(k == LinkKind.discord ? Icons.discord : Icons.telegram,
                          color: NX.violet),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(tr('Войти через {0}', [k.title]),
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: NXFont.body)),
                      ),
                    ]),
                  ),
                ),
              ],
            ]),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: Divider()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text(tr('или вручную'),
                  style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
            ),
            Expanded(child: Divider()),
          ]),
          const SizedBox(height: 16),
          TextField(
            controller: _ctrl,
            minLines: 1,
            maxLines: 4,
            style: const TextStyle(fontSize: NXFont.title),
            decoration: InputDecoration(
              hintText: tr('https://… или vless://…'),
              prefixIcon: Icon(Icons.link_rounded, color: NX.text3),
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: NX.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: NX.red.withValues(alpha: 0.4)),
              ),
              child: Text(_error!,
                  style: const TextStyle(color: NX.red, fontSize: NXFont.body)),
            ),
          ],
          const SizedBox(height: 18),
          NeonButton(
            label: tr('Добавить'),
            icon: Icons.add_rounded,
            expand: true,
            loading: _loading,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
