import 'package:flutter/material.dart';

import '../l10n.dart';
import '../services/conn_profiles.dart';
import 'app_scope.dart';
import 'theme.dart';

/// Профили подключения: выбрать, сохранить текущие настройки, добавить
/// шаблон, переименовать, удалить (P3-2).
Future<void> showProfilesSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ProfilesSheet(),
    );

class _ProfilesSheet extends StatelessWidget {
  const _ProfilesSheet();

  Future<String?> _askName(BuildContext context, {String initial = ''}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Название профиля')),
        content: TextField(controller: c, autofocus: true, maxLength: 30),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Отмена'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('Сохранить'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final st = app.settings;
    final active = app.activeProfile;
    final templates = profileTemplates(st)
        .where((t) => !st.profiles.any((p) => p.name == t.name))
        .toList();
    return Container(
      decoration: BoxDecoration(
        color: NX.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: NX.strokeStrong)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(tr('Профили подключения'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: NXFont.h3)),
              const SizedBox(height: 4),
              Text(
                  tr('Профиль запоминает режим маршрутизации, свои правила, DNS, блокировку рекламы, маскировку и выбор сервера. Сервер не меняется.'),
                  style: TextStyle(color: NX.text2, fontSize: NXFont.sub)),
              const SizedBox(height: 10),
              for (final p in st.profiles)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                      p.id == active?.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: p.id == active?.id ? NX.violet : NX.text3),
                  title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                      p.id == active?.id && app.profileModified
                          ? tr('выбран · настройки изменены')
                          : _summary(p),
                      style: TextStyle(color: NX.text3, fontSize: NXFont.caption)),
                  onTap: () async {
                    Navigator.pop(context);
                    await app.applyProfile(p);
                  },
                  trailing: PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: NX.text3),
                    onSelected: (v) async {
                      switch (v) {
                        case 'update':
                          app.saveProfile(p.name, id: p.id);
                        case 'rename':
                          final n = await _askName(context, initial: p.name);
                          if (n != null) app.renameProfile(p, n);
                        case 'delete':
                          app.deleteProfile(p);
                      }
                    },
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'update', child: Text(tr('Записать текущие настройки'))),
                      PopupMenuItem(value: 'rename', child: Text(tr('Переименовать'))),
                      PopupMenuItem(value: 'delete', child: Text(tr('Удалить'), style: const TextStyle(color: NX.red))),
                    ],
                  ),
                ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.save_outlined, color: NX.text2),
                title: Text(tr('Сохранить текущие настройки как профиль')),
                onTap: () async {
                  final n = await _askName(context);
                  if (n != null) app.saveProfile(n);
                },
              ),
              if (templates.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(tr('Шаблоны'), style: TextStyle(color: NX.text3, fontSize: NXFont.sub)),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final t in templates)
                    ActionChip(
                      avatar: const Icon(Icons.add_rounded, size: 16),
                      label: Text(t.name),
                      onPressed: () => app.addProfileTemplate(t),
                    ),
                ]),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _summary(ConnProfile p) => [
        switch (p.routing.name) {
          'global' => tr('весь трафик'),
          'blocked' => tr('только заблокированное'),
          _ => tr('умный режим'),
        },
        if (p.blockAds) tr('без рекламы'),
        if (p.antiBlock) tr('маскировка'),
        if (p.rules.isNotEmpty) tr('правил: {0}', [p.rules.length]),
      ].join(' · ');
}
