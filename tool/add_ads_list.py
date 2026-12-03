"""Добавляет компактный список рекламы в nexus-blocked.dat.

Берёт категорию category-ads-all из базы v2fly (dlc.dat, ~30 КБ: крупные
рекламные сети и трекеры) и дописывает её в файл под именем NEXUS-ADS.
Правило «Блокировать рекламу» ссылается на ext:nexus-blocked.dat:nexus-ads.

Раньше блокировка брала category-ads-all из базы Loyalsoldier — это
~150 000 доменов (5 МБ). Ядро на загрузке такого списка занимает ~20 МБ
сверху, и VPN-расширение iPhone (предел ~50 МБ) закрывалось системой:
соединение падало сразу после включения блокировки.

Запуск: python3 tool/add_ads_list.py dlc.dat nexus-blocked.dat
(файла назначения может не быть — тогда он создаётся).
"""
import os
import sys

try:
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except AttributeError:
    pass

SRC_CODE = b"CATEGORY-ADS-ALL"
NEW_CODE = b"NEXUS-ADS"


def varint(buf, i):
    shift = n = 0
    while True:
        b = buf[i]
        i += 1
        n |= (b & 0x7F) << shift
        if b < 0x80:
            return n, i
        shift += 7


def enc(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def entries(data):
    i = 0
    while i < len(data):
        key, i = varint(data, i)
        if key != 0x0A:
            raise SystemExit(f"неожиданный формат (ключ {key})")
        ln, i = varint(data, i)
        yield data[i:i + ln]
        i += ln


def code_of(entry):
    if entry[:1] != b"\x0a":
        return b"", 0
    cl, j = varint(entry, 1)
    return bytes(entry[j:j + cl]).upper(), j + cl


def main():
    src, dst = sys.argv[1], sys.argv[2]
    found = None
    for e in entries(open(src, "rb").read()):
        code, end = code_of(e)
        if code == SRC_CODE:
            found = e[end:]
            break
    if found is None:
        raise SystemExit(f"в {src} нет категории {SRC_CODE.decode()}")
    entry = b"\x0a" + enc(len(NEW_CODE)) + NEW_CODE + found
    old = open(dst, "rb").read() if os.path.exists(dst) else b""
    # Повторный запуск не дублирует категорию.
    kept = bytearray()
    for e in entries(old):
        if code_of(e)[0] != NEW_CODE:
            kept += b"\x0a" + enc(len(e)) + e
    kept += b"\x0a" + enc(len(entry)) + entry
    open(dst, "wb").write(kept)
    print(f"{dst}: + {NEW_CODE.decode()} ({len(entry)} байт), всего {len(kept)} байт")


if __name__ == "__main__":
    main()
