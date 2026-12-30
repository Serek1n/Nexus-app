#!/usr/bin/env bash
# Проверка настоящим ядром конфигов из test/xray_validate_test.dart.
# Запуск: tool/xray_validate.sh <папка с конфигами> [версия Xray].
set -euo pipefail
DIR=${1:?папка с конфигами}
shopt -s nullglob
configs=("$DIR"/*.json)
if [ "${#configs[@]}" -eq 0 ]; then
  echo "Нет JSON-конфигов в $DIR" >&2
  exit 1
fi

VER=${2:-$(bash "$(dirname "${BASH_SOURCE[0]}")/xray_version.sh")}
if [[ ! "$VER" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "Некорректная версия Xray: $VER" >&2
  exit 1
fi
WORK=$(mktemp -d)
trap 'rm -rf -- "$WORK"' EXIT
base="https://github.com/XTLS/Xray-core/releases/download/$VER"
curl -fsSL --retry 4 --retry-all-errors -o "$WORK/x.zip" "$base/Xray-linux-64.zip"
curl -fsSL --retry 4 --retry-all-errors -o "$WORK/x.dgst" "$base/Xray-linux-64.zip.dgst"
want=$(sed -nE 's/^SHA2-256=[[:space:]]*([[:xdigit:]]{64})[[:space:]]*$/\1/p' "$WORK/x.dgst")
printf '%s  %s\n' "${want,,}" "$WORK/x.zip" | sha256sum --check --status
unzip -q "$WORK/x.zip" xray geoip.dat geosite.dat -d "$WORK"
chmod +x "$WORK/xray"
"$WORK/xray" version

fail=0
for f in "${configs[@]}"; do
  if ! out=$(XRAY_LOCATION_ASSET="$WORK" "$WORK/xray" run -test -c "$f" 2>&1); then
    echo "::error::$(basename "$f"): $(printf '%s' "$out" | tr '\n' ' ')"
    fail=$((fail+1))
  fi
done
echo "Проверено конфигов: ${#configs[@]}, ошибок: $fail"
[ "$fail" -eq 0 ]
