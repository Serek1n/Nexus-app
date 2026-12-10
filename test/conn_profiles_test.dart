// Профили подключения (P3-2).
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus/models.dart';
import 'package:nexus/services/conn_profiles.dart';
import 'package:nexus/services/route_rules.dart';

void main() {
  test('снимок, применение и «изменён»', () {
    final s = AppSettings()..setRules([RouteRule(RuleKind.domain, 'a.ru', RuleAction.direct)]);
    final p = ConnProfile.capture(s, id: 'x', name: 'Мой');
    expect(p.differsFrom(s), isFalse);
    s.blockAds = !s.blockAds;
    expect(p.differsFrom(s), isTrue);
    p.applyTo(s);
    expect(p.differsFrom(s), isFalse);
    expect(s.rules.single.value, 'a.ru');
  });

  test('шаблоны: игры без маскировки, приватность — весь трафик', () {
    final s = AppSettings()..antiBlock = true;
    final t = {for (final p in profileTemplates(s)) p.id: p};
    expect(t['gaming']!.antiBlock, isFalse);
    expect(t['gaming']!.pickProfile, 'gaming');
    expect(t['privacy']!.routing, RoutingMode.global);
    expect(t['work']!.routing, RoutingMode.blocked);
  });

  test('профили сохраняются в настройках', () {
    final s = AppSettings();
    s.profiles.add(ConnProfile.capture(s, id: 'a', name: 'A'));
    s.activeProfile = 'a';
    final back = AppSettings.fromJsonString(s.toJsonString());
    expect(back.profiles.single.name, 'A');
    expect(back.activeProfile, 'a');
  });
}
