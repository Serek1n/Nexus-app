import 'package:flutter/material.dart';

import '../l10n.dart';
import '../models.dart';
import '../services/server_score.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'widgets.dart';

/// «Почему этот сервер?»: оценка, её составляющие и пояснения.
Future<void> showServerScore(BuildContext context, ServerProfile s, {ServerScore? score}) {
  final app = AppScope.read(context);
  final sc = score ?? app.scoreOf(s);
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Container(
      decoration: BoxDecoration(
        color: NX.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: NX.strokeStrong)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                ServerAvatar(server: s, size: 36),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(s.cleanName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: NXFont.title)),
                ),
                Text('${sc.total}',
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: NXFont.h2,
                        color: sc.total >= 70
                            ? NX.mint
                            : sc.total >= 40
                                ? NX.warn
                                : NX.red)),
                Text(' / 100', style: TextStyle(color: NX.text3, fontSize: NXFont.sub)),
              ]),
              const SizedBox(height: 4),
              Text(tr('Профиль выбора: {0}', [app.pickProfile.title]),
                  style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
              const SizedBox(height: 14),
              for (final e in sc.parts.entries)
                if (e.value.$2 > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      SizedBox(
                          width: 110,
                          child: Text(e.key,
                              style: TextStyle(color: NX.text2, fontSize: NXFont.body))),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: e.value.$1 / 100,
                            minHeight: 8,
                            backgroundColor: NX.surface2,
                            color: NX.violet,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 70,
                        child: Text('${e.value.$1} · ${(e.value.$2 * 100).round()}%',
                            textAlign: TextAlign.right,
                            style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
                      ),
                    ]),
                  ),
              const SizedBox(height: 4),
              for (final n in sc.notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $n', style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
                ),
              const SizedBox(height: 8),
              Text(
                tr('Справа — оценка составляющей и её вес в профиле. История хранится только на этом устройстве, 30 дней.'),
                style: TextStyle(color: NX.text3, fontSize: NXFont.caption),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
