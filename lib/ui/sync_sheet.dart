import 'package:flutter/material.dart';

import '../l10n.dart';
import 'app_scope.dart';
import 'theme.dart';

/// Синхронизация настроек между устройствами через бота (P3-3).
Future<void> showSyncSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _SyncSheet(),
    );

class _SyncSheet extends StatefulWidget {
  const _SyncSheet();

  @override
  State<_SyncSheet> createState() => _SyncSheetState();
}

class _SyncSheetState extends State<_SyncSheet> {
  final _pass = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      _error = '$e'.replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<bool> _confirmWipe() async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Стереть данные синхронизации?')),
          content: Text(tr('Зашифрованная копия настроек будет удалена у бота. На этом и других устройствах всё останется как есть.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Отмена'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Стереть'))),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final acc = app.syncAccount;
    final on = app.syncOn;
    return Container(
      decoration: BoxDecoration(
        color: NX.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: NX.strokeStrong)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 12 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('Синхронизация между устройствами'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: NXFont.h3)),
              const SizedBox(height: 6),
              Text(
                tr('Подписки, избранное, свои правила, профили, названия серверов и оформление. Данные шифруются на устройстве паролем синхронизации — бот хранит только шифротекст и прочитать его не может. Ключи серверов, PIN-код и токены устройств не передаются.'),
                style: TextStyle(color: NX.text2, fontSize: NXFont.sub),
              ),
              const SizedBox(height: 14),
              if (acc == null)
                Text(
                  tr('Сначала войдите через Discord или Telegram (кнопка на экране добавления подписки) — синхронизация идёт через бота.'),
                  style: TextStyle(color: NX.warn),
                )
              else if (!on) ...[
                TextField(
                  controller: _pass,
                  obscureText: _hide,
                  enabled: !_busy,
                  decoration: InputDecoration(
                    labelText: tr('Пароль синхронизации'),
                    helperText: tr('Одинаковый на всех устройствах. Забудете — данные у бота не восстановить, только стереть.'),
                    helperMaxLines: 3,
                    suffixIcon: IconButton(
                      icon: Icon(_hide ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _run(() => app.enableSync(_pass.text)),
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.sync_rounded),
                  label: Text(tr('Включить синхронизацию')),
                ),
              ] else ...[
                Row(children: [
                  Icon(Icons.cloud_done_rounded, color: NX.ok),
                  const SizedBox(width: 8),
                  Expanded(child: Text(app.syncStatus ?? tr('Включена'))),
                ]),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy || app.syncBusy ? null : () => _run(app.syncNow),
                  icon: const Icon(Icons.sync_rounded),
                  label: Text(tr('Синхронизировать сейчас')),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: _busy ? null : () => _run(() => app.disableSync()),
                  child: Text(tr('Выключить на этом устройстве')),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await _confirmWipe()) await _run(() => app.disableSync(wipe: true));
                        },
                  child: Text(tr('Выключить и стереть у бота'), style: TextStyle(color: NX.ink(NX.red))),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: NX.ink(NX.red))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
