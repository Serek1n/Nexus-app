import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n.dart';
import '../../services/route_inspector.dart';
import '../../services/route_rules.dart';
import '../../state/app_state.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets.dart';

/// Свои правила маршрутизации (P2-6) и инспектор маршрутов (P2-3).
class RulesScreen extends StatefulWidget {
  const RulesScreen({super.key});

  @override
  State<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends State<RulesScreen> {
  late List<RouteRule> _rules;
  bool _changed = false;
  final _probe = TextEditingController();
  RouteVerdict? _verdict;
  String? _probeError;
  bool _probing = false;

  late final AppState _app;

  @override
  void initState() {
    super.initState();
    _app = AppScope.read(context);
    _rules = [..._app.settings.rules];
  }

  @override
  void dispose() {
    _probe.dispose();
    super.dispose();
  }

  void _set(List<RouteRule> list) {
    setState(() {
      _rules = list;
      _changed = true;
      _verdict = null;
    });
    _app.updateSettings((s) => s.setRules([...list]));
  }

  Future<void> _leave() async {
    if (_changed) {
      // Новые правила вступают в силу после переподключения.
      await _app.reconnectIfActive();
    }
  }

  Future<void> _inspect() async {
    final text = _probe.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _probing = true;
      _probeError = null;
    });
    try {
      final v = await _app.inspectRoute(text);
      if (mounted) setState(() => _verdict = v);
    } catch (e) {
      final m = '$e';
      if (mounted) setState(() => _probeError = m.startsWith('Exception: ') ? m.substring(11) : m);
    } finally {
      if (mounted) setState(() => _probing = false);
    }
  }

  Future<void> _edit({int? index}) async {
    final old = index == null ? null : _rules[index];
    var kind = old?.kind ?? RuleKind.domain;
    var action = old?.action ?? RuleAction.proxy;
    final ctl = TextEditingController(text: old?.value ?? '');
    String? err;
    final app = AppScope.read(context);
    final kinds = [
      for (final k in RuleKind.values)
        if (k != RuleKind.process || app.isDesktop) k
    ];
    final r = await showDialog<RouteRule>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(old == null ? tr('Новое правило') : tr('Правило')),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<RuleKind>(
                  initialValue: kind,
                  decoration: InputDecoration(labelText: tr('Что проверять')),
                  items: [
                    for (final k in kinds)
                      DropdownMenuItem(value: k, child: Text(k.title)),
                  ],
                  onChanged: (v) => set(() => kind = v ?? kind),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: tr('Значение'),
                    hintText: kind.example,
                    errorText: err,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(spacing: 6, children: [
                  for (final a in RuleAction.values)
                    ChoiceChip(
                      label: Text(a.title),
                      selected: action == a,
                      onSelected: (_) => set(() => action = a),
                    ),
                ]),
                if (kind == RuleKind.geosite || kind == RuleKind.geoip) ...[
                  const SizedBox(height: 10),
                  Text(
                      tr('Названия категорий — как в базах geosite/geoip: ru, cn, category-ads-all, google, telegram…'),
                      style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Отмена'))),
            FilledButton(
              onPressed: () {
                final v = normalizeRuleValue(kind, ctl.text);
                if (v == null) {
                  set(() => err = tr('Не похоже на {0}', [kind.title.toLowerCase()]));
                  return;
                }
                Navigator.pop(ctx, RouteRule(kind, v, action, enabled: old?.enabled ?? true));
              },
              child: Text(tr('Сохранить')),
            ),
          ],
        ),
      ),
    );
    ctl.dispose();
    if (r == null) return;
    final list = [..._rules];
    if (index == null) {
      list.add(r);
    } else {
      list[index] = r;
    }
    _set(list);
  }

  Future<void> _import() async {
    final ctl = TextEditingController();
    var fallback = RuleAction.proxy;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(tr('Импорт правил')),
          content: SizedBox(
            width: 460,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(
                  tr('Вставьте правила Nexus (JSON), правила Clash («DOMAIN-SUFFIX,site.com,DIRECT»), маршрутизацию v2rayN или просто список сайтов и IP.'),
                  style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
              const SizedBox(height: 10),
              TextField(controller: ctl, minLines: 5, maxLines: 10),
              const SizedBox(height: 10),
              Row(children: [
                Text(tr('Для простого списка:'),
                    style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
                const SizedBox(width: 8),
                for (final a in RuleAction.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      label: Text(a.title),
                      selected: fallback == a,
                      onSelected: (_) => set(() => fallback = a),
                    ),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Отмена'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Добавить'))),
          ],
        ),
      ),
    );
    final text = ctl.text;
    ctl.dispose();
    if (ok != true || !mounted) return;
    final add = importRules(text, fallback: fallback)
        .where((r) => !_rules.contains(r))
        .toList();
    if (add.isEmpty) {
      toast(context, tr('Правил не найдено'), error: true);
      return;
    }
    _set([..._rules, ...add]);
    toast(context, tr('Добавлено правил: {0}', [add.length]));
  }

  @override
  Widget build(BuildContext context) {
    final conflicts = findConflicts(_rules);
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: NX.bg,
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(),
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('Правило')),
        ),
        body: SafeArea(
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Row(children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: Text(tr('Свои правила'),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: NXFont.h2)),
                  ),
                  IconButton(
                    tooltip: tr('Импорт'),
                    onPressed: _import,
                    icon: Icon(Icons.download_rounded, color: NX.text2),
                  ),
                  IconButton(
                    tooltip: tr('Экспорт'),
                    onPressed: _rules.isEmpty
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(text: exportRules(_rules)));
                            toast(context, tr('Правила скопированы'));
                          },
                    icon: Icon(Icons.upload_rounded, color: NX.text2),
                  ),
                ]),
              ),
            ),
            SliverToBoxAdapter(child: _inspector()),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Text(
                  tr('Правила проверяются сверху вниз: срабатывает первое подходящее. Перетащите, чтобы изменить порядок. Свои правила важнее режима маршрутизации.'),
                  style: TextStyle(color: NX.text3, fontSize: NXFont.sub),
                ),
              ),
            ),
            if (_rules.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(tr('Правил пока нет — добавьте первое кнопкой «Правило»'),
                      textAlign: TextAlign.center, style: TextStyle(color: NX.text2)),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
              sliver: SliverReorderableList(
                itemCount: _rules.length,
                onReorder: (a, b) {
                  final list = [..._rules];
                  final r = list.removeAt(a);
                  list.insert(b > a ? b - 1 : b, r);
                  _set(list);
                },
                itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
                  key: ValueKey('${_rules[i].toJson()}#$i'),
                  index: i,
                  child: _tile(i, conflicts[i]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tile(int i, String? conflict) {
    final r = _rules[i];
    final color = switch (r.action) {
      RuleAction.proxy => NX.violet,
      RuleAction.direct => NX.mint,
      RuleAction.block => NX.red,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: NeonCard(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
        onTap: () => _edit(index: i),
        child: Row(children: [
          SizedBox(
            width: 26,
            child: Text('${i + 1}',
                style: TextStyle(color: NX.text3, fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: Opacity(
              opacity: r.enabled ? 1 : .45,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Row(children: [
                  Flexible(
                    child: Text(r.kind.title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
                  ),
                  const SizedBox(width: 8),
                  Tag(r.action.title.toUpperCase(), color: color),
                ]),
                if (conflict != null) ...[
                  const SizedBox(height: 4),
                  Text(conflict, style: TextStyle(color: NX.warn, fontSize: NXFont.caption)),
                ],
              ]),
            ),
          ),
          Switch(
            value: r.enabled,
            onChanged: (v) {
              final list = [..._rules];
              list[i] = RouteRule(r.kind, r.value, r.action, enabled: v);
              _set(list);
            },
          ),
          IconButton(
            tooltip: tr('Удалить'),
            onPressed: () {
              final list = [..._rules]..removeAt(i);
              _set(list);
            },
            icon: Icon(Icons.delete_outline_rounded, color: NX.text3),
          ),
        ]),
      ),
    );
  }

  Widget _inspector() {
    final v = _verdict;
    final app = AppScope.read(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: NeonCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(tr('Куда пойдёт адрес?'),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: NXFont.title)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _probe,
                decoration: InputDecoration(hintText: tr('youtube.com или 8.8.8.8'), isDense: true),
                onSubmitted: (_) => _inspect(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _probing ? null : _inspect,
              child: _probing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(tr('Проверить')),
            ),
          ]),
          if (_probeError != null) ...[
            const SizedBox(height: 8),
            Text(_probeError!, style: const TextStyle(color: NX.red, fontSize: NXFont.sub)),
          ],
          if (v != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              Icon(
                switch (v.outbound) {
                  'direct' => Icons.public_rounded,
                  'block' => Icons.block_rounded,
                  _ => Icons.shield_rounded,
                },
                color: switch (v.outbound) {
                  'direct' => NX.mint,
                  'block' => NX.red,
                  _ => NX.violet,
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(v.why, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 6),
            if (v.outbound == 'proxy' && app.selected != null)
              Text(tr('Сервер: {0}', [app.selected!.cleanName]),
                  style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
            if (v.outbound == 'auto' && app.autoCurrent != null)
              Text(tr('Сейчас лучший в «Авто»: {0}', [app.autoCurrent!.$1.cleanName]),
                  style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
            if (v.ips.isNotEmpty)
              Text(tr('Адреса: {0}', [v.ips.take(4).join(', ')]),
                  style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
            Text(
                v.outbound == 'direct'
                    ? tr('DNS: имя сайта ищет ядро через зашифрованный DNS (DoH), а соединение идёт напрямую')
                    : tr('DNS: зашифрованный (DoH) через VPN'),
                style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
            for (final n in v.notes)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• $n', style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
              ),
          ],
        ]),
      ),
    );
  }
}
