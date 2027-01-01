"""Download and verify the official NaiveProxy binary for desktop packages."""
import argparse
import hashlib
import io
import pathlib
import tarfile
import time
import urllib.error
import urllib.request
import zipfile

VERSION = 'v154.0.8037.49-5'
ASSETS = {
    'linux-x64': ('tar.xz', '80214dfea1767f6ecf63a3a79dc9f48b203460f51abc609357fff48dd5844c7d'),
    'win-x64': ('zip', '36d14c117ed052c8d04d10a30db083423ad4e423c012c2ef2ca7286ec06afbbc'),
    'mac-x64-x64': ('tar.xz', 'a3904193bd8d099eb034366c19a019f22573171aeece34e8d0206a92f0b8141d'),
    'mac-arm64-arm64': ('tar.xz', '8b330140e0fed15fae71732cefee16f052325c30352ae3e5638a1e9f9d54d542'),
}


def download(url):
    for attempt in range(3):
        try:
            with urllib.request.urlopen(url, timeout=60) as result:
                return result.read()
        except (urllib.error.URLError, TimeoutError):
            if attempt == 2:
                raise
            time.sleep(2 ** attempt)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('platform', choices=ASSETS)
    parser.add_argument('destination', type=pathlib.Path)
    args = parser.parse_args()
    extension, expected = ASSETS[args.platform]
    stem = f'naiveproxy-{VERSION}-{args.platform}'
    url = f'https://github.com/klzgrad/naiveproxy/releases/download/{VERSION}/{stem}.{extension}'
    package = download(url)
    if hashlib.sha256(package).hexdigest() != expected:
        raise SystemExit('NaiveProxy archive checksum mismatch')

    binary = 'naive.exe' if extension == 'zip' else 'naive'
    files = (binary, 'LICENSE')
    if extension == 'zip':
        with zipfile.ZipFile(io.BytesIO(package)) as archive:
            selected = {
                name: archive.read(next(n for n in archive.namelist()
                                        if pathlib.PurePosixPath(n).name == name))
                for name in files
            }
    else:
        with tarfile.open(fileobj=io.BytesIO(package), mode='r:xz') as archive:
            selected = {}
            for name in files:
                with archive.extractfile(f'{stem}/{name}') as member:
                    selected[name] = member.read()

    args.destination.mkdir(parents=True, exist_ok=True)
    target = args.destination / f'nexus-{binary}'
    target.write_bytes(selected[binary])
    target.chmod(0o755)
    (args.destination / 'LICENSE-NaiveProxy.txt').write_bytes(selected['LICENSE'])
    print(f'NaiveProxy {VERSION} verified for {args.platform}')


if __name__ == '__main__':
    main()
