#!/usr/bin/env bash
# Последний общий тег ядра, Android-обёртки и библиотеки iOS.
set -euo pipefail
export LC_ALL=C

tags() {
  git ls-remote --tags --refs "https://github.com/$1.git" |
    awk -F/ '$3 ~ /^v[0-9]+\.[0-9]+\.[0-9]+$/ { print $3 }' |
    sort -u
}

core=$(tags XTLS/Xray-core)
android=$(tags 2dust/AndroidLibXrayLite)
ios=$(tags XTLS/libXray)
version=$(comm -12 <(printf '%s\n' "$core") <(printf '%s\n' "$android") |
  comm -12 - <(printf '%s\n' "$ios") | sort -V | tail -1)
if [[ ! "$version" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo 'Не найден общий тег Xray для desktop, Android и iOS' >&2
  exit 1
fi
printf '%s\n' "$version"
