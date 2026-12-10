import 'package:flutter/material.dart';

import '../../services/session_log.dart';
import '../../services/traffic_log.dart';
import '../app_scope.dart';
import '../theme.dart';
import '../widgets.dart';
import '../../l10n.dart';

List<String> get _months => [
  tr('январь'), tr('февраль'), tr('март'), tr('апрель'), tr('май'), tr('июнь'), tr('июль'), tr('август'),
  tr('сентябрь'), tr('октябрь'), tr('ноябрь'), tr('декабрь'),
];

/// Трафик через VPN по дням и месяцам.
class TrafficScreen extends StatefulWidget {
  const TrafficScreen({super.key});

  @override
  State<TrafficScreen> createState() => _TrafficScreenState();
}

class _TrafficScreenState extends State<TrafficScreen> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final log = app.traffic;
    final now = DateTime.now();
    String month(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}';
    final prev = DateTime(now.year, now.month - 1);
    final days = log.lastDays(14);
    final maxDay = days.fold<int>(1, (m, e) => e.$2 + e.$3 > m ? e.$2 + e.$3 : m);
    final pick = _picked ?? days.length - 1;
    final (pd, pu, pdn) = days[pick];

    Widget stat(String label, int bytes) => Expanded(
          child: NeonCard(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(color: NX.text3, fontSize: NXFont.sub)),
                const SizedBox(height: 4),
                Text(fmtBytes(bytes),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: NXFont.h3)),
              ],
            ),
          ),
        );

    return Scaffold(
      backgroundColor: NX.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 32),
          children: [
            Row(children: [
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(tr('Статистика трафика'),
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: NXFont.h2)),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Row(children: [
                    stat(tr('Сегодня'), log.total(TrafficLog.dayKey(now))),
                    const SizedBox(width: 10),
                    stat(_months[now.month - 1], log.total(month(now))),
                    const SizedBox(width: 10),
                    stat(_months[prev.month - 1], log.total(month(prev))),
                  ]),
                  SectionTitle(tr('Последние 14 дней')),
                  NeonCard(
                    padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 150,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (var i = 0; i < days.length; i++)
                                Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () => setState(() => _picked = i),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 3),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          _Bar(
                                            down: days[i].$3 / maxDay,
                                            up: days[i].$2 / maxDay,
                                            active: i == pick,
                                          ),
                                          const SizedBox(height: 6),
                                          Text('${days[i].$1.day}',
                                              style: TextStyle(
                                                  fontSize: NXFont.micro,
                                                  color: i == pick
                                                      ? NX.text
                                                      : NX.text3,
                                                  fontWeight: i == pick
                                                      ? FontWeight.w800
                                                      : FontWeight.w500)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(children: [
                          Text(
                              '${pd.day} ${_months[pd.month - 1].substring(0, 3)}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: NXFont.title)),
                          const Spacer(),
                          _Dot(NX.violet),
                          Text(' ↓ ${fmtBytes(pdn)}',
                              style: TextStyle(
                                  color: NX.text2, fontSize: NXFont.body)),
                          const SizedBox(width: 12),
                          const _Dot(NX.mint),
                          Text(' ↑ ${fmtBytes(pu)}',
                              style: TextStyle(
                                  color: NX.text2, fontSize: NXFont.body)),
                        ]),
                      ],
                    ),
                  ),
                  ..._periods(log, now),
                  ..._sessions(app.sessions, now),
                  const SizedBox(height: 10),
                  Text(
                    tr('Считается только трафик через VPN, данные хранятся на этом устройстве. Оператор и провайдер могут считать иначе.'),
                    style: TextStyle(color: NX.text3, fontSize: NXFont.sub, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: log.days.isEmpty
                          ? null
                          : () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(tr('Сбросить статистику?')),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, false),
                                        child: Text(tr('Отмена'))),
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(ctx, true),
                                        child: Text(tr('Сбросить'),
                                            style: TextStyle(color: NX.red))),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                log.clear();
                                app.clearSessions();
                                setState(() => _picked = null);
                              }
                            },
                      icon: Icon(Icons.delete_outline_rounded,
                          color: NX.text3),
                      label: Text(tr('Сбросить статистику'),
                          style: TextStyle(color: NX.text2)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Сравнение периодов: эта неделя и прошлая, этот месяц и прошлый (до
/// того же дня, чтобы сравнение было честным).
List<Widget> _periods(TrafficLog log, DateTime now) {
  int sum(DateTime from, DateTime to) {
    var t = 0;
    for (var d = from; !d.isAfter(to); d = DateTime(d.year, d.month, d.day + 1)) {
      final v = log.days[TrafficLog.dayKey(d)];
      if (v != null) t += v.$1 + v.$2;
    }
    return t;
  }

  final today = DateTime(now.year, now.month, now.day);
  final weekStart = today.subtract(Duration(days: today.weekday - 1));
  final thisWeek = sum(weekStart, today);
  final lastWeek = sum(weekStart.subtract(const Duration(days: 7)),
      today.subtract(const Duration(days: 7)));
  final monthStart = DateTime(now.year, now.month);
  final prevMonth = DateTime(now.year, now.month - 1);
  final prevEnd = DateTime(prevMonth.year, prevMonth.month,
      today.day.clamp(1, DateTime(now.year, now.month, 0).day));
  final thisMonth = sum(monthStart, today);
  final lastMonth = sum(prevMonth, prevEnd);

  Widget row(String label, int cur, int prev) {
    final diff = prev == 0 ? null : ((cur - prev) * 100 / prev).round();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(child: Text(label, style: TextStyle(color: NX.text2))),
        Text(fmtBytes(cur), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(width: 10),
        SizedBox(
          width: 86,
          child: Text(
            diff == null
                ? tr('нет данных')
                : '${diff >= 0 ? '+' : ''}$diff% ${tr('к прошлому')}',
            textAlign: TextAlign.right,
            style: TextStyle(color: NX.text3, fontSize: NXFont.caption),
          ),
        ),
      ]),
    );
  }

  return [
    SectionTitle(tr('Сравнение')),
    NeonCard(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(children: [
        row(tr('Эта неделя'), thisWeek, lastWeek),
        const Divider(height: 1),
        row(tr('Этот месяц (по {0}-е)', [today.day]), thisMonth, lastMonth),
      ]),
    ),
  ];
}

String _dur(Duration d) => d.inHours > 0
    ? tr('{0} ч {1} мин', [d.inHours, d.inMinutes % 60])
    : tr('{0} мин', [d.inMinutes]);

/// История подключений, причины разрывов и серверы за 30 дней.
List<Widget> _sessions(SessionLog log, DateTime now) {
  final from = now.subtract(const Duration(days: 30));
  final reasons = log.reasons(from);
  final servers = log.servers(from);
  final recent = log.sessions.reversed.take(15).toList();
  if (recent.isEmpty) {
    return [
      SectionTitle(tr('История подключений')),
      Text(tr('Пока пусто — сессии появятся после первого подключения'),
          style: TextStyle(color: NX.text3, fontSize: NXFont.sub)),
    ];
  }
  final totalReasons = reasons.values.fold(0, (a, b) => a + b);
  return [
    SectionTitle(tr('Серверы за 30 дней')),
    NeonCard(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(children: [
        for (final (name, bytes, time) in servers.take(8))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(
                  child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
              Text(fmtBytes(bytes), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              SizedBox(
                width: 80,
                child: Text(_dur(time),
                    textAlign: TextAlign.right,
                    style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
              ),
            ]),
          ),
      ]),
    ),
    SectionTitle(tr('Почему заканчивались сессии')),
    NeonCard(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Column(children: [
        for (final e in (reasons.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [
              Expanded(child: Text(e.key.title)),
              Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                child: Text('${(e.value * 100 / totalReasons).round()}%',
                    textAlign: TextAlign.right,
                    style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
              ),
            ]),
          ),
      ]),
    ),
    SectionTitle(tr('История подключений')),
    NeonCard(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      child: Column(children: [
        for (var i = 0; i < recent.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(recent[i].server,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                      '${recent[i].start.day}.${recent[i].start.month.toString().padLeft(2, '0')} '
                      '${recent[i].start.hour.toString().padLeft(2, '0')}:${recent[i].start.minute.toString().padLeft(2, '0')}'
                      ' · ${_dur(recent[i].length)} · ${recent[i].reason.title}',
                      style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('↓ ${fmtBytes(recent[i].down)}',
                    style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
                if (recent[i].avgPing != null)
                  Text(tr('{0} мс в среднем', [recent[i].avgPing]),
                      style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
              ]),
            ]),
          ),
        ],
      ]),
    ),
  ];
}

class _Bar extends StatelessWidget {
  const _Bar({required this.down, required this.up, required this.active});
  final double down, up;
  final bool active;

  @override
  Widget build(BuildContext context) {
    const h = 118.0;
    final d = (down * h).clamp(0.0, h), u = (up * h).clamp(0.0, h);
    final empty = d + u < 2;
    return ClipRRect(
      borderRadius: BorderRadius.circular(5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
              height: u,
              color: NX.mint.withValues(alpha: active ? 1 : 0.55)),
          Container(
              height: empty ? 2 : d,
              color: empty
                  ? NX.stroke
                  : NX.violet.withValues(alpha: active ? 1 : 0.55)),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
