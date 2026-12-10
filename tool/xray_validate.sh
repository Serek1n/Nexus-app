#!/usr/bin/env bash
# Проверка настоящим ядром всех конфигов из test/xray_validate_test.dart.
# Запуск (CI): XRAY_CONFIG_DIR=… flutter test test/xray_validate_test.dart,
# затем tool/xray_validate.sh <папка с конфигами> [версия Xray].
set -euo pipefail
DIR=${1:?папка с конфигами}
VER=${2:-$(grep -oE 'XRAY: *v[0-9.]+' .github/workflows/build.yml | head -1 | grep -oE 'v[0-9.]+' || true)}
WORK=$(mktemp -d)
base=https://github.com/XTLS/Xray-core/releases
ok=false
if [ -n "$VER" ]; then
  curl -fsSL --retry 3 --retry-all-errors -o "$WORK/x.zip" "$base/download/$VER/Xray-linux-64.zip" && ok=true
fi
$ok || curl -fsSL --retry 4 --retry-all-errors -o "$WORK/x.zip" "$base/latest/download/Xray-linux-64.zip"
unzip -q "$WORK/x.zip" xray geoip.dat geosite.dat -d "$WORK"
chmod +x "$WORK/xray"
"$WORK/xray" version | head -1
fail=0; n=0
for f in "$DIR"/*.json; do
  n=$((n+1))
  if ! out=$(XRAY_LOCATION_ASSET="$WORK" "$WORK/xray" run -test -c "$f" 2>&1); then
    echo "::error::$(basename "$f"): $(echo "$out" | grep -iE 'failed|error|invalid' | head -2 | tr '\n' ' ')"
    fail=$((fail+1))
  fi
done
echo "Проверено конфигов: $n, ошибок: $fail"
[ "$n" -gt 0 ] && [ "$fail" -eq 0 ]
