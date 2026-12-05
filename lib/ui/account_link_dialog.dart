import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n.dart';
import '../platform/links.dart';
import '../services/account_link.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// «Войти через Discord / Telegram»: код, подтверждение в боте, подписка.
/// true — подписка добавлена.
Future<bool> showAccountLinkDialog(BuildContext context, LinkKind kind) async {
  final api = AccountLink.bots[kind];
  if (api == null) return false;
  final ok = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: 0.6),
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: _LinkFlow(kind: kind, api: api),
      ),
    ),
  );
  return ok == true;
}

class _LinkFlow extends StatefulWidget {
  const _LinkFlow({required this.kind, required this.api});
  final LinkKind kind;
  final String api;

  @override
  State<_LinkFlow> createState() => _LinkFlowState();
}

class _LinkFlowState extends State<_LinkFlow> {
  LinkStart? _start;
  String? _error;
  bool _expired = false;
  bool _finishing = false;
  Timer? _timer;
  Timer? _tick;
  bool _polling = false;

  @override
  void initState() {
    super.initState();
    _begin();
    // Обратный отсчёт срока кода.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _begin() async {
    _timer?.cancel();
    setState(() {
      _start = null;
      _error = null;
      _expired = false;
    });
    try {
      final s = await AccountLink.start(widget.api);
      if (!mounted) return;
      setState(() => _start = s);
      _timer = Timer.periodic(s.interval, (_) => _poll());
    } catch (e) {
      if (mounted) setState(() => _error = _text(e));
    }
  }

  String _text(Object e) {
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.substring(11) : s;
  }

  Future<void> _poll() async {
    final s = _start;
    if (s == null || _polling || _finishing) return;
    if (DateTime.now().isAfter(s.until)) {
      _timer?.cancel();
      setState(() => _expired = true);
      return;
    }
    _polling = true;
    try {
      final r = await AccountLink.poll(widget.api, s);
      if (r == null || !mounted) return;
      _timer?.cancel();
      setState(() => _finishing = true);
      final app = AppScope.read(context);
      final sub = await app.addLinkedSubscription(widget.kind, r);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      toast(
          context,
          r.account.isEmpty
              ? tr('Подписка «{0}» добавлена', [sub.title])
              : tr('Подписка «{0}» добавлена · {1} {2}',
                  [sub.title, widget.kind.title, r.account]));
    } on LinkExpired {
      _timer?.cancel();
      if (mounted) setState(() => _expired = true);
    } catch (e) {
      // Сеть моргнула — следующий опрос попробует ещё раз. Ошибка уже
      // после подтверждения (подписка не загрузилась) — показываем.
      if (_finishing && mounted) {
        setState(() {
          _finishing = false;
          _error = _text(e);
        });
      }
    } finally {
      _polling = false;
    }
  }

  String get _command => '/nexus ${_start?.code ?? ''}';

  String get _how => switch (widget.kind) {
        LinkKind.discord =>
          tr('Откройте Discord и отправьте боту команду /nexus с этим кодом, затем нажмите «Подключить»'),
        LinkKind.telegram =>
          tr('Откройте бота в Telegram, отправьте ему этот код и нажмите «Подключить»'),
      };

  @override
  Widget build(BuildContext context) {
    final s = _start;
    final left = s == null ? Duration.zero : s.until.difference(DateTime.now());
    final title = tr('Вход через {0}', [widget.kind.title]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(
                widget.kind == LinkKind.discord ? Icons.discord : Icons.telegram,
                color: NX.violet),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  style: TextStyle(
                      fontFamily: NX.display,
                      fontWeight: FontWeight.w700,
                      fontSize: NXFont.h3)),
            ),
          ]),
          const SizedBox(height: 14),
          if (_error != null) ...[
            Text(_error!, style: const TextStyle(color: NX.red, fontSize: NXFont.body)),
            const SizedBox(height: 14),
            NeonButton(
                label: tr('Попробовать снова'),
                icon: Icons.refresh_rounded,
                expand: true,
                onPressed: _begin),
          ] else if (s == null || _finishing) ...[
            const SizedBox(height: 18),
            const Center(
                child: SizedBox(
                    width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.4))),
            const SizedBox(height: 12),
            Text(
                _finishing ? tr('Загружаю подписку…') : tr('Получаю код…'),
                textAlign: TextAlign.center,
                style: TextStyle(color: NX.text2, fontSize: NXFont.body)),
            const SizedBox(height: 18),
          ] else if (_expired) ...[
            Text(tr('Код истёк — получите новый'),
                style: TextStyle(color: NX.text2, fontSize: NXFont.body)),
            const SizedBox(height: 14),
            NeonButton(
                label: tr('Новый код'),
                icon: Icons.refresh_rounded,
                expand: true,
                onPressed: _begin),
          ] else ...[
            Text(_how, style: TextStyle(color: NX.text2, fontSize: NXFont.body, height: 1.4)),
            const SizedBox(height: 16),
            // Код крупно: его переписывают с экрана (в том числе с телевизора).
            Semantics(
              label: tr('Код {0}', [s.code.split('').join(' ')]),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: NX.violet.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: NX.violet.withValues(alpha: 0.35)),
                ),
                child: SelectableText(
                  '${s.code.substring(0, s.code.length ~/ 2)} ${s.code.substring(s.code.length ~/ 2)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w800,
                      fontSize: NXFont.display + 6,
                      letterSpacing: 4),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const SizedBox(
                  width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(tr('Ждём подтверждения в боте'),
                    style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
              ),
              Text('${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}',
                  style: TextStyle(
                      color: NX.text3,
                      fontSize: NXFont.sub,
                      fontFeatures: const [FontFeature.tabularFigures()])),
            ]),
            const SizedBox(height: 16),
            if (s.openUrl != null && isSafeWebLink(s.openUrl!))
              NeonButton(
                label: tr('Открыть {0}', [widget.kind.title]),
                icon: Icons.open_in_new_rounded,
                expand: true,
                onPressed: () async {
                  // Discord: команду удобнее вставить, чем набирать.
                  if (widget.kind == LinkKind.discord) {
                    await Clipboard.setData(ClipboardData(text: _command));
                  }
                  final ok = await openWebLink(s.openUrl!);
                  if (!ok && context.mounted) {
                    toast(context, tr('Не удалось открыть — откройте {0} вручную', [widget.kind.title]));
                  } else if (widget.kind == LinkKind.discord && context.mounted) {
                    toast(context, tr('Команда скопирована — вставьте её в чат с ботом'));
                  }
                },
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(
                    text: widget.kind == LinkKind.discord ? _command : s.code));
                if (context.mounted) toast(context, tr('Скопировано'));
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(widget.kind == LinkKind.discord
                  ? tr('Скопировать команду')
                  : tr('Скопировать код')),
            ),
          ],
          const SizedBox(height: 4),
          TextButton(
            onPressed: _finishing ? null : () => Navigator.of(context).pop(false),
            child: Text(tr('Отмена')),
          ),
        ],
      ),
    );
  }
}
