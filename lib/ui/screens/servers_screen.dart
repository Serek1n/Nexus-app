import 'package:flutter/material.dart';

import '../../models.dart';
import '../add_sheet.dart';
import '../share_sheet.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets.dart';
import '../server_score_sheet.dart';
import '../../l10n.dart';
import '../../platform/secure_clipboard.dart';

class ServersScreen extends StatefulWidget {
  const ServersScreen({super.key, this.onSelected});
  final VoidCallback? onSelected;

  @override
  State<ServersScreen> createState() => _ServersScreenState();
}

class _ServersScreenState extends State<ServersScreen> {
  String _q = '';
  bool _byPing = false;

  /// Фильтр по подписке: null — все, '★' — избранное, '' — добавленные вручную.
  String? _filter;

  /// Свёрнутые группы (id подписки, '' — вручную).
  final Set<String> _collapsed = {};
  bool _collapseInit = false;

  /// Скрыть серверы, которые не ответили на проверку.
  bool _onlyAlive = false;

  /// Избранные — всегда сверху; внутри — по задержке, если выбрано.
  void _sort(List<ServerProfile> list, Set<String> favorites) {
    int fav(ServerProfile s) => favorites.contains(s.favKey) ? 0 : 1;
    int key(ServerProfile s) =>
        (s.ping == null || s.ping! < 0) ? 1 << 30 : s.ping!;
    list.sort((a, b) {
      final f = fav(a).compareTo(fav(b));
      if (f != 0 || !_byPing) return f;
      return key(a).compareTo(key(b));
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final favorites = app.settings.favorites.toSet();
    final bySubscription = <String?, List<ServerProfile>>{};
    final favs = <ServerProfile>[];
    var dead = 0;
    for (final server in app.servers) {
      (bySubscription[server.subscriptionId] ??= []).add(server);
      if (favorites.contains(server.favKey)) favs.add(server);
      if ((server.ping ?? 0) < 0) dead++;
    }

    // Группы: (ключ, название, серверы).
    final manual = bySubscription[null];
    final all = <(String, String, List<ServerProfile>)>[
      for (final sub in app.subscriptions)
        (sub.id, sub.title, bySubscription[sub.id] ?? []),
      if (manual != null) ('', tr('Добавлены вручную'), manual),
    ];

    // При большом числе подписок сразу сворачиваем всё, кроме группы
    // с выбранным сервером, — список не превращается в простыню.
    if (!_collapseInit && all.isNotEmpty) {
      _collapseInit = true;
      if (all.length >= 3) {
        final sel = app.selected?.subscriptionId ?? '';
        for (final g in all) {
          if (g.$1 != sel) _collapsed.add(g.$1);
        }
      }
    }

    bool match(ServerProfile s) =>
        (!_onlyAlive || (s.ping ?? 0) >= 0 || s.id == app.selectedId) &&
        (_q.isEmpty ||
            s.name.toLowerCase().contains(_q) ||
            s.cleanName.toLowerCase().contains(_q) ||
            s.host.toLowerCase().contains(_q));

    final List<(String, String, List<ServerProfile>)> groups = switch (_filter) {
      null => all,
      '★' => [('★', tr('Избранное'), favs)],
      final f => all.where((g) => g.$1 == f).toList(),
    };
    for (final (_, _, servers) in groups) {
      _sort(servers, favorites);
    }
    // Поиск или фильтр — показываем группы развёрнутыми.
    final forceOpen = _q.isNotEmpty || _filter != null;
    final sp = app.speedAllProgress;
    final prog = app.pingProgress ?? sp;

    final listView = SafeArea(
      bottom: false,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            sliver: SliverToBoxAdapter(
              child: PageHeader(
                title: tr('Серверы'),
                subtitle: app.servers.isEmpty
                    ? null
                    : sp != null
                        ? tr('Скорость: {0} из {1}', [sp.$1, sp.$2])
                        : prog != null
                        ? tr('Проверка: {0} из {1}', [prog.$1, prog.$2])
                        : '${app.servers.length} ${plural(app.servers.length, tr('локация'), tr('локации'), tr('локаций'))}' '${dead > 0 ? tr(' · {0} не отвечают', [dead]) : ''}',
                actions: [
                  NxIconButton(
                    icon: Icons.speed_rounded,
                    tooltip: tr('Проверить задержку'),
                    spinning: app.pingingAll || app.speedAllProgress != null,
                    onPressed: app.servers.isEmpty ? null : app.pingAll,
                  ),
                  const SizedBox(width: 8),
                  NxIconButton(
                    icon: Icons.add_rounded,
                    tooltip: tr('Добавить'),
                    onPressed: () => showAddSheet(context),
                  ),
                  // Редкие действия — в меню с подписями: на телефоне
                  // подсказки у значков не видны.
                  if (app.servers.isNotEmpty)
                    PopupMenuButton<String>(
                      tooltip: tr('Ещё'),
                      icon: Icon(Icons.more_vert_rounded, color: NX.text2),
                      onSelected: (v) {
                        switch (v) {
                          case 'sort':
                            setState(() => _byPing = !_byPing);
                          case 'speed':
                            app.speedTestAll();
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'sort',
                          child: ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(_byPing
                                ? Icons.format_list_bulleted_rounded
                                : Icons.sort_rounded),
                            title: Text(_byPing
                                ? tr('Как в подписке')
                                : tr('Сортировать по задержке')),
                          ),
                        ),
                        if (app.canSpeedAll)
                          PopupMenuItem(
                            value: 'speed',
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.download_rounded),
                              title: Text(app.speedAllProgress != null
                                  ? tr('Остановить проверку скорости')
                                  : tr('Проверить скорость всех серверов')),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (prog != null)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              sliver: SliverToBoxAdapter(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: prog.$2 == 0 ? null : prog.$1 / prog.$2,
                    minHeight: 3,
                    color: NX.violet,
                    backgroundColor: NX.surface2,
                  ),
                ),
              ),
            ),
          if (all.length > 1 || favs.isNotEmpty || dead > 0)
            SliverPadding(
              padding: const EdgeInsets.only(top: 14),
              sliver: SliverToBoxAdapter(
                child: SizedBox(
                  height: 36,
                  // Край ленты затухает — видно, что фильтры листаются.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(
                      colors: [Colors.white, Colors.white, Colors.transparent],
                      stops: [0, 0.9, 1],
                    ).createShader(r),
                    child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      _Chip(
                        label: tr('Все'),
                        count: app.servers.length,
                        selected: _filter == null,
                        onTap: () => setState(() => _filter = null),
                      ),
                      if (favs.isNotEmpty)
                        _Chip(
                          label: tr('Избранное'),
                          icon: Icons.star_rounded,
                          count: favs.length,
                          selected: _filter == '★',
                          onTap: () => setState(() => _filter = '★'),
                        ),
                      if (dead > 0)
                        _Chip(
                          label: tr('Только рабочие'),
                          icon: Icons.wifi_tethering_rounded,
                          count: app.servers.length - dead,
                          selected: _onlyAlive,
                          onTap: () => setState(() => _onlyAlive = !_onlyAlive),
                        ),
                      for (final g in all)
                        _Chip(
                          label: g.$2,
                          count: g.$3.length,
                          selected: _filter == g.$1,
                          onTap: () => setState(() => _filter = g.$1),
                        ),
                      const SizedBox(width: 24),
                    ],
                  ),
                  ),
                ),
              ),
            ),
          if (app.servers.length > 6)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              sliver: SliverToBoxAdapter(
                child: TextField(
                  onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: tr('Поиск сервера'),
                    prefixIcon: Icon(Icons.search_rounded, color: NX.text3),
                  ),
                ),
              ),
            ),
          if (app.servers.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.dns_rounded,
                title: tr('Пока нет серверов'),
                text: tr('Добавьте подписку из бота — серверы появятся здесь'),
                action: NeonButton(
                  label: tr('Добавить подписку'),
                  icon: Icons.add_rounded,
                  onPressed: () => showAddSheet(context),
                ),
              ),
            )
          else
            for (final (key, title, list) in groups)
              if (list.any(match)) ...[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  sliver: SliverToBoxAdapter(
                    child: _GroupHeader(
                      title: title,
                      servers: list,
                      collapsed: !forceOpen && _collapsed.contains(key),
                      // Один фильтр — сворачивать незачем.
                      onPing: () => app.pingMany(list),
                      onToggle: forceOpen || groups.length == 1
                          ? null
                          : () => setState(() => _collapsed.contains(key)
                              ? _collapsed.remove(key)
                              : _collapsed.add(key)),
                    ),
                  ),
                ),
                if (forceOpen || !_collapsed.contains(key))
                  Builder(builder: (_) {
                    // Ленивый список: подписка на сотни серверов не тормозит.
                    final items = list.where(match).toList();
                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _ServerTile(
                          server: items[i],
                          onSelected: widget.onSelected,
                        ),
                      ),
                    );
                  }),
              ],
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
    // Большое окно: список слева, сведения о выбранном сервере справа.
    return LayoutBuilder(
      builder: (_, c) => c.maxWidth < 880
          ? listView
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: listView),
                const SizedBox(width: 320, child: _ServerDetails()),
              ],
            ),
    );
  }
}

/// Правая панель на компьютере: выбранный сервер, задержка, скорость,
/// протокол и действия.
class _ServerDetails extends StatelessWidget {
  const _ServerDetails();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.selected;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            SizedBox(
                width: 110,
                child: Text(k,
                    style: TextStyle(color: NX.text3, fontSize: NXFont.body))),
            Expanded(
              child: Text(v,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: NXFont.body, fontWeight: FontWeight.w600)),
            ),
          ]),
        );
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 8, 16, 16),
        child: NeonCard(
          child: s == null
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(tr('Выберите сервер в списке'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: NX.text2)),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(children: [
                      ServerAvatar(server: s, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(s.cleanName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: NXFont.h3, fontWeight: FontWeight.w800)),
                      ),
                      IconButton(
                        tooltip: app.isFavorite(s)
                            ? tr('Убрать из избранного')
                            : tr('В избранное'),
                        onPressed: () => app.toggleFavorite(s),
                        icon: Icon(
                            app.isFavorite(s)
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: NX.warn),
                      ),
                    ]),
                    const SizedBox(height: 12),
                    row(tr('Протокол'), s.protocol),
                    if (s.transport.isNotEmpty) row(tr('Транспорт'), s.transport),
                    row(
                        tr('Задержка'),
                        app.state == ConnState.connected &&
                                (app.liveLatency ?? 0) > 0
                            ? tr('{0} мс через туннель', [app.liveLatency])
                            : s.ping == null
                                ? '—'
                                : s.ping! < 0
                                    ? tr('не отвечает')
                                    : tr('{0} мс', [s.ping])),
                    if (s.mbps != null)
                      row(
                          tr('Скорость'),
                          s.mbps! > 0
                              ? tr('{0} Мбит/с', [s.mbps!.round()])
                              : '—'),
                    if (app.subscriptionOf(s) case final sub?)
                      row(tr('Подписка'), sub.title),
                    InkWell(
                      onTap: () => showServerScore(context, s),
                      child: row(tr('Оценка'),
                          tr('{0} из 100 · почему', [app.scoreOf(s).total])),
                    ),
                    const SizedBox(height: 14),
                    NeonButton(
                      label: app.state == ConnState.connected
                          ? tr('Отключить')
                          : tr('Подключить'),
                      icon: Icons.power_settings_new_rounded,
                      onPressed: app.state == ConnState.connecting ||
                              app.state == ConnState.disconnecting
                          ? null
                          : app.toggle,
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: app.pinging.contains(s.id)
                          ? null
                          : () => app.pingOne(s),
                      icon: const Icon(Icons.speed_rounded, size: 18),
                      label: Text(tr('Проверить задержку')),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Фильтр-«таблетка» над списком.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.icon,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: selected ? NX.violet.withValues(alpha: 0.16) : NX.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
                color: selected
                    ? NX.violet.withValues(alpha: 0.5)
                    : NX.stroke),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: NX.warn),
                    const SizedBox(width: 5),
                  ],
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: NXFont.body,
                            fontWeight: FontWeight.w600,
                            color: selected ? NX.text : NX.text2)),
                  ),
                  const SizedBox(width: 6),
                  Text('$count',
                      style: TextStyle(
                          fontSize: NXFont.caption,
                          fontWeight: FontWeight.w700,
                          color: selected ? NX.violet : NX.text3)),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Заголовок группы: название подписки, число серверов, лучшая задержка.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    required this.servers,
    required this.collapsed,
    this.onToggle,
    this.onPing,
  });
  final String title;
  final List<ServerProfile> servers;
  final bool collapsed;
  final VoidCallback? onToggle;
  final VoidCallback? onPing;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final pings = servers
        .map((s) => s.ping)
        .whereType<int>()
        .where((p) => p > 0)
        .toList()
      ..sort();
    final hasActive = servers.any((s) => s.id == app.selectedId);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            if (onToggle != null) ...[
              AnimatedRotation(
                turns: collapsed ? -0.25 : 0,
                duration: const Duration(milliseconds: 200),
                child: Icon(Icons.expand_more_rounded,
                    size: 20, color: NX.text3),
              ),
              const SizedBox(width: 4),
            ],
            // Название с точкой занимает всё свободное место — счётчик и
            // кнопка всегда прижаты к правому краю (раньше Flexible + Spacer
            // делили место пополам, и на ПК справа оставалась дыра).
            Expanded(
              child: Row(children: [
                Flexible(
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: NX.text,
                          fontSize: NXFont.title,
                          fontWeight: FontWeight.w700)),
                ),
                if (hasActive) ...[
                  const SizedBox(width: 8),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: app.state == ConnState.connected
                          ? NX.mint
                          : NX.violet,
                    ),
                  ),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            Text(
              '${servers.length} ' '${plural(servers.length, tr('сервер'), tr('сервера'), tr('серверов'))}' '${pings.isEmpty ? '' : tr(' · от {0} мс', [pings.first])}',
              style: TextStyle(color: NX.text3, fontSize: NXFont.caption),
            ),
            if (onPing != null)
              Tooltip(
                message: tr('Проверить задержку группы'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: servers.any((s) => app.pinging.contains(s.id))
                      ? null
                      : onPing,
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: servers.any((s) => app.pinging.contains(s.id))
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                                strokeWidth: 1.6, color: NX.text3))
                        : Icon(Icons.speed_rounded,
                            size: 16, color: NX.text3),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ServerTile extends StatelessWidget {
  const _ServerTile({required this.server, this.onSelected});
  final ServerProfile server;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final active = app.selected?.id == server.id;
    final live = active && app.state == ConnState.connected;
    // Не ответившие серверы приглушены — рабочие видно сразу.
    final dim = !active && (server.ping ?? 0) < 0;
    return Opacity(
      opacity: dim ? 0.55 : 1,
      child: NeonCard(
      active: active,
      accent: live ? NX.mint : NX.violet,
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      onTap: () async {
        final wasAuto = await app.select(server);
        if (wasAuto && context.mounted) {
          toast(context, tr('Режим «Авто» выключен — выбран «{0}»', [server.cleanName]));
        }
        onSelected?.call();
      },
      onLongPress: () => _menu(context),
      child: Row(
        children: [
          ServerAvatar(server: server, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (app.isFavorite(server)) ...[
                    Icon(Icons.star_rounded, size: 16, color: NX.warn),
                    const SizedBox(width: 4),
                  ],
                  // Исключён из режима «Авто».
                  if (app.settings.autoMode && app.isAutoExcluded(server)) ...[
                    Icon(Icons.do_not_disturb_on_outlined,
                        size: 15, color: NX.text3),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(server.cleanName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: NXFont.title)),
                  ),
                  // «Активен» — в строке названия: строка ниже (протокол,
                  // транспорт) остаётся читаемой целиком.
                  if (live) ...[
                    const SizedBox(width: 8),
                    Tag(tr('АКТИВЕН'), color: NX.mint),
                  ],
                ]),
                const SizedBox(height: 5),
                Row(children: [
                  Tag(server.protocol, color: NX.cyan),
                  if (server.mbps != null) ...[
                    const SizedBox(width: 6),
                    Tag(
                        server.mbps! > 0
                            ? tr('{0} Мбит/с', [server.mbps!.round()])
                            : tr('скорость —'),
                        color: server.mbps! >= 50
                            ? NX.mint
                            : server.mbps! >= 10
                                ? NX.warn
                                : NX.red),
                  ],
                  const SizedBox(width: 8),
                  // Транспорт, а у безымянных серверов — ещё и адрес.
                  Flexible(
                    child: Text(
                      [
                        if (server.transport.isNotEmpty) server.transport,
                        if (server.nameIsBare) server.host,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: NX.text3, fontSize: NXFont.caption),
                    ),
                  ),
                ]),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => app.pingOne(server),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: PingBadge(
                ping: server.ping,
                loading: app.pinging.contains(server.id),
              ),
            ),
          ),
          IconButton(
            onPressed: () => _menu(context),
            icon: Icon(Icons.more_vert_rounded,
                color: NX.text3, size: 20),
          ),
        ],
      ),
    ),
    );
  }

  Future<void> _rename(BuildContext context) async {
    final app = AppScope.read(context);
    final ctrl = TextEditingController(text: server.alias ?? server.cleanName);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Название сервера')),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 40,
          decoration: InputDecoration(hintText: server.name),
          onSubmitted: (v) => Navigator.pop(c, v),
        ),
        actions: [
          if (server.alias != null)
            TextButton(
                onPressed: () => Navigator.pop(c, ''),
                child: Text(tr('Вернуть исходное'))),
          TextButton(
              onPressed: () => Navigator.pop(c),
              child: Text(tr('Отмена'))),
          FilledButton(
              onPressed: () => Navigator.pop(c, ctrl.text),
              child: Text(tr('Сохранить'))),
        ],
      ),
    );
    ctrl.dispose();
    if (name != null) app.renameServer(server, name);
  }

  void _menu(BuildContext context) {
    final app = AppScope.read(context);
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: NX.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: NX.strokeStrong)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Row(children: [
                  ServerAvatar(server: server, size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(server.cleanName,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: NXFont.title)),
                  ),
                ]),
              ),
              ListTile(
                leading: Icon(
                    app.isFavorite(server)
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: NX.warn),
                title: Text(app.isFavorite(server)
                    ? tr('Убрать из избранного')
                    : tr('В избранное')),
                onTap: () {
                  Navigator.pop(ctx);
                  app.toggleFavorite(server);
                },
              ),
              ListTile(
                leading: Icon(
                    app.isAutoExcluded(server)
                        ? Icons.bolt_rounded
                        : Icons.do_not_disturb_on_outlined,
                    color: NX.text2),
                title: Text(app.isAutoExcluded(server)
                    ? tr('Вернуть в режим «Авто»')
                    : tr('Не использовать в режиме «Авто»')),
                onTap: () {
                  Navigator.pop(ctx);
                  app.toggleAutoExclude(server);
                },
              ),
              ListTile(
                leading: Icon(Icons.insights_rounded, color: NX.text2),
                title: Text(tr('Оценка сервера')),
                subtitle: Text(tr('{0} из 100 · почему', [app.scoreOf(server).total])),
                onTap: () {
                  Navigator.pop(ctx);
                  showServerScore(context, server);
                },
              ),
              ListTile(
                leading: Icon(Icons.edit_rounded, color: NX.text2),
                title: Text(tr('Переименовать')),
                onTap: () {
                  Navigator.pop(ctx);
                  _rename(context);
                },
              ),
              ListTile(
                leading: Icon(Icons.speed_rounded, color: NX.cyan),
                title: Text(tr('Проверить задержку')),
                onTap: () {
                  Navigator.pop(ctx);
                  app.pingOne(server);
                },
              ),
              ListTile(
                leading: Icon(Icons.qr_code_2_rounded, color: NX.violet),
                title: Text(tr('Поделиться (QR)')),
                onTap: () {
                  Navigator.pop(ctx);
                  showShareSheet(
                    context,
                    title: tr('Сервер «{0}»', [server.cleanName]),
                    text: server.link,
                    warning: tr('Это ключ доступа к серверу: с ним можно подключаться от вашего имени. Делитесь только с теми, кому доверяете.'),
                  );
                },
              ),
              ListTile(
                leading: Icon(Icons.copy_rounded, color: NX.violet),
                title: Text(tr('Скопировать ключ')),
                onTap: () {
                  copySecret(server.link);
                  Navigator.pop(ctx);
                  toast(context, tr('Ключ скопирован · буфер очистится через 2 мин'));
                },
              ),
              if (server.subscriptionId == null)
                ListTile(
                  leading:
                      const Icon(Icons.delete_outline_rounded, color: NX.red),
                  title: Text(tr('Удалить'),
                      style: TextStyle(color: NX.red)),
                  onTap: () {
                    Navigator.pop(ctx);
                    app.removeServer(server);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
