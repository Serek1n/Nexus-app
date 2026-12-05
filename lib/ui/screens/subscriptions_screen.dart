import 'dart:io';

import 'package:flutter/material.dart';

import '../../models.dart';
import '../../services/account_link.dart';
import '../../platform/links.dart';
import '../add_sheet.dart';
import '../send_to_tv.dart';
import '../share_sheet.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home_screen.dart' show TrafficBar;
import '../../l10n.dart';
import '../../platform/secure_clipboard.dart';

class SubscriptionsScreen extends StatelessWidget {
  const SubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return SafeArea(
      bottom: false,
      // Потянуть список вниз — обновить все подписки.
      child: RefreshIndicator(
        color: NX.violet,
        backgroundColor: NX.surface2,
        onRefresh: () => app.subscriptions.isEmpty
            ? Future<void>.value()
            : app.refreshAll(),
        child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          PageHeader(
            title: tr('Подписки'),
            subtitle: app.subscriptions.isEmpty
                ? null
                : tr('Обновляются автоматически при запуске'),
            actions: [
              // На телефоне общее обновление — жестом «потянуть вниз»;
              // кнопка нужна только мыши.
              if (app.subscriptions.isNotEmpty &&
                  (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) ...[
                NxIconButton(
                  icon: Icons.sync_rounded,
                  tooltip: tr('Обновить все'),
                  spinning: app.refreshing.isNotEmpty,
                  onPressed: () => app.refreshAll(),
                ),
                const SizedBox(width: 8),
              ],
              NxIconButton(
                icon: Icons.add_rounded,
                tooltip: tr('Добавить'),
                onPressed: () => showAddSheet(context),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (app.subscriptions.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 60),
              child: EmptyState(
                icon: Icons.workspace_premium_rounded,
                title: tr('Нет подписок'),
                text:
                    tr('Получите ссылку на подписку в Discord-боте NEXUS_VPN\nи вставьте её сюда'),
                action: NeonButton(
                  label: tr('Вставить ссылку'),
                  icon: Icons.content_paste_rounded,
                  onPressed: () => showAddSheet(context),
                ),
              ),
            )
          else
            ...[
              for (final sub in app.subscriptions) ...[
                _SubCard(sub: sub),
                const SizedBox(height: 12),
              ],
              // Под списком — понятное действие вместо пустоты.
              TextButton.icon(
                onPressed: () => showAddSheet(context),
                icon: Icon(Icons.add_rounded, color: NX.violet),
                label: Text(tr('Добавить подписку'),
                    style: TextStyle(
                        color: NX.violet, fontWeight: FontWeight.w700)),
              ),
              if (!(Platform.isWindows || Platform.isLinux || Platform.isMacOS))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(tr('Потяните список вниз, чтобы обновить все'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
                ),
            ],
        ],
      ),
      ),
    );
  }
}

class _SubCard extends StatelessWidget {
  const _SubCard({required this.sub});
  final Subscription sub;

  String _ago(DateTime? t) {
    if (t == null) return tr('ещё не обновлялась');
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return tr('только что');
    if (d.inHours < 1) {
      return tr('{0} {1} назад', [d.inMinutes, plural(d.inMinutes, tr('минуту'), tr('минуты'), tr('минут'))]);
    }
    if (d.inDays < 1) {
      return tr('{0} {1} назад', [d.inHours, plural(d.inHours, tr('час'), tr('часа'), tr('часов'))]);
    }
    return tr('{0} {1} назад', [d.inDays, plural(d.inDays, tr('день'), tr('дня'), tr('дней'))]);
  }

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final count = app.serversOf(sub.id).length;
    final unlimited = sub.total <= 0;
    final frac = unlimited ? null : (sub.used / sub.total).clamp(0.0, 1.0);
    final days = sub.expire?.difference(DateTime.now()).inDays;
    final busy = app.refreshing.contains(sub.id);

    return NeonCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: NX.violet.withValues(alpha: 0.14),
                ),
                child: Icon(Icons.workspace_premium_rounded,
                    color: NX.violet, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sub.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: NXFont.h3)),
                    const SizedBox(height: 2),
                    Text(
                        '${count} ${plural(count, tr('сервер'), tr('сервера'), tr('серверов'))} · ${_ago(sub.updatedAt)}',
                        style:
                            TextStyle(color: NX.text2, fontSize: NXFont.sub)),
                    if (sub.linked) ...[
                      const SizedBox(height: 6),
                      Tooltip(
                        message: tr('Ссылку Nexus сверяет с ботом: после перевыпуска она обновится сама'),
                        child: Tag(
                            sub.linkAccount == null
                                ? (LinkKindName.parse(sub.linkKind)?.title ?? tr('Аккаунт'))
                                : '${LinkKindName.parse(sub.linkKind)?.title ?? ''} · ${sub.linkAccount}',
                            color: NX.cyan),
                      ),
                    ],
                    if (sub.error != null) ...[
                      const SizedBox(height: 6),
                      Tooltip(
                        message: sub.error!,
                        child: Tag(tr('Не обновляется'),
                            color: NX.red),
                      ),
                    ],
                    if (sub.url.startsWith('http://')) ...[
                      const SizedBox(height: 6),
                      Tooltip(
                        message:
                            tr('Подписка загружается без шифрования: её могут подменить или подсмотреть ключи. Попросите https-ссылку.'),
                        child: Tag(tr('HTTP · без шифрования'), color: NX.warn),
                      ),
                    ],
                  ],
                ),
              ),
              NxIconButton(
                icon: Icons.sync_rounded,
                tooltip: tr('Обновить'),
                spinning: busy,
                onPressed: () => app.refresh(sub),
              ),
              PopupMenuButton<String>(
                icon: Icon(Icons.more_vert_rounded, color: NX.text3),
                color: NX.surface2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: NX.stroke),
                ),
                onSelected: (v) async {
                  switch (v) {
                    case 'share':
                      await showShareSheet(
                        context,
                        title: tr('Подписка «{0}»', [sub.title]),
                        text: sub.url,
                        warning: tr('По этой ссылке получают все серверы подписки и тратят её трафик. Делитесь только с теми, кому доверяете, и если владелец подписки не против.'),
                      );
                    case 'tv':
                      await scanAndSendToTv(context, sub: sub);
                    case 'copy':
                      await copySecret(sub.url);
                      if (context.mounted) toast(context, tr('Ссылка скопирована · буфер очистится через 2 мин'));
                    case 'rename':
                      await _rename(context);
                    case 'mirrors':
                      await _mirrors(context);
                    case 'unlink':
                      await app.unlinkAccount(sub);
                      if (context.mounted) {
                        toast(context, tr('Устройство отключено от аккаунта · подписка осталась'));
                      }
                    case 'delete':
                      await _delete(context);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'share', child: Text(tr('Поделиться (QR)'))),
                  // Телефон Android: сканер QR-кода телевизора.
                  if (Platform.isAndroid && !app.isTv)
                    PopupMenuItem(value: 'tv', child: Text(tr('Отправить на телевизор'))),
                  PopupMenuItem(value: 'copy', child: Text(tr('Скопировать ссылку'))),
                  PopupMenuItem(value: 'rename', child: Text(tr('Переименовать'))),
                  PopupMenuItem(
                      value: 'mirrors',
                      child: Text(sub.mirrors.isEmpty
                          ? tr('Запасные адреса')
                          : tr('Запасные адреса ({0})', [sub.mirrors.length]))),
                  if (sub.linked)
                    PopupMenuItem(
                        value: 'unlink',
                        child: Text(tr('Отключить от {0}',
                            [LinkKindName.parse(sub.linkKind)?.title ?? tr('аккаунта')]))),
                  PopupMenuItem(
                      value: 'delete',
                      child: Text(tr('Удалить'), style: TextStyle(color: NX.red))),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(fmtBytes(sub.used),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: NXFont.title)),
                    Text(
                        unlimited ? tr('  · безлимит') : tr('  из {0}', [fmtBytes(sub.total)]),
                        style:
                            TextStyle(color: NX.text2, fontSize: NXFont.body)),
                    const Spacer(),
                    if (frac != null)
                      Text('${(frac * 100).round()}%',
                          style: TextStyle(
                              color: NX.text2,
                              fontWeight: FontWeight.w700,
                              fontSize: NXFont.sub)),
                  ],
                ),
                const SizedBox(height: 8),
                TrafficBar(fraction: frac),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.event_rounded, size: 15, color: NX.text3),
                    const SizedBox(width: 6),
                    Text(
                      sub.expire == null
                          ? tr('Бессрочно')
                          : tr('До {0}', [_date(sub.expire!)]),
                      style: TextStyle(color: NX.text2, fontSize: NXFont.sub),
                    ),
                    const SizedBox(width: 8),
                    if (days != null)
                      Tag(
                        days < 0
                            ? tr('ИСТЕКЛА')
                            : tr('ОСТАЛОСЬ {0} {1}', [days, plural(days, tr('ДЕНЬ'), tr('ДНЯ'), tr('ДНЕЙ'))]),
                        color: days < 0
                            ? NX.red
                            : days <= 3
                                ? NX.warn
                                : NX.mint,
                      ),
                  ],
                ),
                if (sub.announce != null && sub.announce!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: NX.cyan.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border:
                          Border.all(color: NX.cyan.withValues(alpha: 0.3)),
                    ),
                    child: Text(sub.announce!,
                        style:
                            TextStyle(fontSize: NXFont.sub, color: NX.text)),
                  ),
                ],
                // Продлить и ссылки от панели: поддержка, личный кабинет.
                if (renewUrlFor(sub.webPageUrl, sub.supportUrl) != null) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                          backgroundColor: NX.violet.withValues(
                              alpha: (days != null && days <= 7) ? 0.22 : 0.10),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          visualDensity: VisualDensity.compact),
                      onPressed: () => openWebLink(
                          renewUrlFor(sub.webPageUrl, sub.supportUrl)!),
                      icon: Icon(Icons.autorenew_rounded,
                          size: 17, color: NX.violet),
                      label: Text(tr('Продлить'),
                          style: TextStyle(
                              color: NX.text, fontWeight: FontWeight.w700, fontSize: NXFont.body)),
                    ),
                    for (final (url, icon, label) in [
                      (sub.supportUrl, Icons.support_agent_rounded, tr('Поддержка')),
                      (sub.webPageUrl, Icons.open_in_new_rounded, tr('Личный кабинет')),
                    ])
                      if (url != null && isSafeWebLink(url))
                        TextButton.icon(
                          style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              visualDensity: VisualDensity.compact),
                          onPressed: () => openWebLink(url),
                          icon: Icon(icon, size: 17, color: NX.violet),
                          label: Text(label,
                              style: TextStyle(color: NX.text2, fontSize: NXFont.body)),
                        ),
                  ]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final ctrl = TextEditingController(text: sub.title);
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Название подписки')),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(tr('Отмена'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(tr('Сохранить'))),
        ],
      ),
    );
    if (res != null && context.mounted) {
      AppScope.read(context).renameSubscription(sub, res);
    }
  }

  Future<void> _mirrors(BuildContext context) async {
    final ctrl = TextEditingController(text: sub.mirrors.join('\n'));
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Запасные адреса')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
              tr('Если основной адрес подписки заблокируют, Nexus обновит её с запасного. По одному https-адресу в строке — их даёт ваш VPN-сервис.'),
              style: TextStyle(color: NX.text2, fontSize: NXFont.body)),
          const SizedBox(height: 12),
          TextField(
            controller: ctrl,
            minLines: 2,
            maxLines: 5,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(hintText: 'https://…'),
          ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: Text(tr('Отмена'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(tr('Сохранить'))),
        ],
      ),
    );
    if (res != null && context.mounted) {
      AppScope.read(context).setMirrors(sub, res.split(RegExp(r'[\s,]+')));
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Удалить подписку?')),
        content: Text(tr('«{0}» и все её серверы будут удалены.', [sub.title]),
            style: TextStyle(color: NX.text2)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(tr('Отмена'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('Удалить'), style: TextStyle(color: NX.red))),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      AppScope.read(context).removeSubscription(sub);
    }
  }
}
