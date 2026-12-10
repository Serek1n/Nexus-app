"""Проверка патчей плагина после `python3 tool/patch_plugin.py` (CI).

Главное — DNS (NET-10): правило плагина «53/853 и 1.1.1.1/8.8.8.8 → direct»
не должно попадать в конфиг. Проверяем по исходнику Utilities.ensureTunInbound.
"""
import re
import sys

sys.path.insert(0, __import__('os').path.dirname(__file__))
import patch_plugin as p  # noqa: E402

base = p.plugin_dir() / 'android/src/main/java/dev/amirzr/flutter_v2ray_client'
errors = p.verify(base)
src = (base / 'v2ray/utils/Utilities.java').read_text(encoding='utf-8')
m = re.search(r'if \(([^)]*)hasDnsRule\)', src)
if not m or 'false &&' not in m.group(0):
    errors.append('Utilities.java: правило «DNS напрямую» плагина всё ещё включено')
# Повторный запуск ничего не ломает.
if p.main() != 0:
    errors.append('повторный запуск patch_plugin.py завершился ошибкой')
if errors:
    print('ОШИБКИ:\n  ' + '\n  '.join(errors))
    sys.exit(1)
print('ok: патчи плагина на месте, DNS через туннель')
