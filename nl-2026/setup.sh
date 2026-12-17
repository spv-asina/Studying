#!/usr/bin/env bash
set -euo pipefail

usage() {
    cat <<'HELP'
Установка языков для заданий (Ubuntu 22.04 / 24.04, x86_64).

  bash setup.sh
  NL_TOOLCHAINS_DIR="$HOME/nl_toolchains" bash setup.sh

sudo используется только для apt-get. Portable-среды устанавливаются
в ~/.local/share/nl-2026/toolchains либо в NL_TOOLCHAINS_DIR.
Чужие существующие каталоги и файлы не перезаписываются.
После установки: bash show.sh 1.1
HELP
}
die() { printf 'Ошибка: %s\n' "$*" >&2; exit 1; }
if [[ ${1:-} == --help || ${1:-} == -h ]]; then usage; exit 0; fi
[[ $# == 0 ]] || die 'Неизвестный аргумент; см. --help.'
[[ $EUID -ne 0 ]] || die 'Запустите скрипт обычным пользователем, без sudo.'
[[ -r /etc/os-release ]] || die 'Не найден /etc/os-release.'
source /etc/os-release
[[ ${ID:-} == ubuntu ]] || die 'Этот скрипт предназначен для Ubuntu.'
case ${VERSION_ID:-} in
    22.04) swift_platform=ubuntu2204; gcc_version=11 ;;
    24.04) swift_platform=ubuntu2404; gcc_version=13 ;;
    *) die 'Поддерживаются только Ubuntu 22.04 и 24.04.' ;;
esac
[[ $(uname -m) == x86_64 ]] || die 'Нужен компьютер x86_64 / amd64.'
command -v sudo >/dev/null || die 'Команда sudo не найдена.'

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
toolchains_dir="${NL_TOOLCHAINS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nl-2026/toolchains}"
mkdir -p -- "$toolchains_dir"
toolchains_dir="$(cd -- "$toolchains_dir" && pwd)"
[[ -w $toolchains_dir ]] || die "Нет права записи: $toolchains_dir"
[[ $toolchains_dir != / && $toolchains_dir != "$project_dir" ]] || die 'Выберите отдельный каталог для сред.'

names=(swift dotnet julia nim zig)
versions=("6.0.3-ubuntu${VERSION_ID}" 8.0.428 1.10.10 2.4.4 0.13.0)
executables=(usr/bin/swift dotnet bin/julia bin/nim zig)
for index in "${!names[@]}"; do
    target="$toolchains_dir/${names[index]}"
    if [[ -e $target || -L $target ]]; then
        [[ -d $target && ! -L $target && -f $target/.nl-install-id ]] ||
            die "Каталог $target создан не этим скриптом. Выберите другой NL_TOOLCHAINS_DIR."
        [[ $(cat -- "$target/.nl-install-id") == "${versions[index]}" && -x "$target/${executables[index]}" ]] ||
            die "В $target другая или неполная версия. Сохраните её отдельно либо выберите другой NL_TOOLCHAINS_DIR."
    fi
done

packages=(
    ca-certificates curl gnupg2 python3 tar xz-utils unzip zip
    coreutils diffutils binutils build-essential git pkg-config tzdata gnome-terminal gedit
    rustc kotlin ldc gnat ghc swi-prolog-nox ocaml guile-3.0
    lua5.4 perl ruby erlang-base erlang-crypto erlang-dev elixir groovy clojure
    openjdk-17-jdk
    libc6-dev libcurl4-openssl-dev libedit2 libncurses-dev libpython3-dev
    libsqlite3-0 libxml2-dev libz3-dev zlib1g-dev
    libicu-dev libssl-dev libgssapi-krb5-2 libunwind8 openssl
    "libgcc-${gcc_version}-dev" "libstdc++-${gcc_version}-dev"
)
if [[ $VERSION_ID == 22.04 ]]; then packages+=(python3-lldb-13); fi
printf 'Ubuntu %s, x86_64. Среды: %s\n' "$VERSION_ID" "$toolchains_dir"
printf 'Установка системных пакетов из настроенных репозиториев Ubuntu.\n'
sudo apt-get update
sudo apt-get install -y --no-install-recommends "${packages[@]}"

rust_version="$(/usr/bin/rustc --version | awk '{print $2}')"
dpkg --compare-versions "$rust_version" ge 1.63 ||
    die 'Нужен rustc >= 1.63. Включите официальные обновления Ubuntu (jammy-updates / noble-updates), затем повторите установку.'

downloads="$toolchains_dir/downloads"
mkdir -p -- "$downloads" "$toolchains_dir/bin"
stage="$(mktemp -d "$toolchains_dir/.nl-install.XXXXXXXX")"
cleanup() { rm -rf -- "$stage"; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

fetch() {
    local url=$1 output=$2
    printf 'Загрузка: %s\n' "$url"
    curl --fail --location --show-error --retry 3 --connect-timeout 30 \
        --proto '=https' --proto-redir '=https' --tlsv1.2 \
        --output "$output.part" "$url"
    mv -- "$output.part" "$output"
}
check_hash() {
    local algorithm=$1 expected=$2 archive=$3 actual
    actual="$("${algorithm}sum" "$archive")"
    actual=${actual%% *}
    [[ $actual == "$expected" ]]
}

fetch 'https://dotnetcli.blob.core.windows.net/dotnet/release-metadata/8.0/releases.json' "$stage/dotnet.json"
fetch 'https://julialang-s3.julialang.org/bin/versions.json' "$stage/julia.json"
fetch 'https://ziglang.org/download/index.json' "$stage/zig.json"
fetch 'https://nim-lang.org/download/nim-2.4.4-linux_x64.tar.xz.sha256' "$stage/nim.sha256"

python3 - "$stage" > "$stage/archives.tsv" <<'PY'
import json
import pathlib
import re
import sys
from urllib.parse import urlparse

base = pathlib.Path(sys.argv[1])
data = json.loads((base / 'dotnet.json').read_text())
sdk = next(
    sdk for release in data['releases']
    for sdk in release.get('sdks', []) + ([release['sdk']] if 'sdk' in release else [])
    if sdk['version'] == '8.0.428'
)
dotnet = next(f for f in sdk['files'] if f.get('rid') == 'linux-x64' and f['name'].endswith('.tar.gz'))
julia_data = json.loads((base / 'julia.json').read_text())
julia = next(f for f in julia_data['1.10.10']['files']
             if f.get('triplet') == 'x86_64-linux-gnu' and f['url'].endswith('.tar.gz'))
zig = json.loads((base / 'zig.json').read_text())['0.13.0']['x86_64-linux']
nim_line = (base / 'nim.sha256').read_text().split()
if len(nim_line) != 2 or nim_line[1].lstrip('*') != 'nim-2.4.4-linux_x64.tar.xz':
    raise SystemExit('Неожиданный формат официальной контрольной суммы Nim.')
rows = [
    ('dotnet', '8.0.428', dotnet['url'], 'sha512', dotnet['hash'], '0', 'dotnet'),
    ('julia', '1.10.10', julia['url'], 'sha256', julia['sha256'], '1', 'bin/julia'),
    ('nim', '2.4.4', 'https://nim-lang.org/download/nim-2.4.4-linux_x64.tar.xz', 'sha256', nim_line[0], '1', 'bin/nim'),
    ('zig', '0.13.0', zig['tarball'], 'sha256', zig['shasum'], '1', 'zig'),
]
hosts = {'builds.dotnet.microsoft.com', 'dotnetcli.blob.core.windows.net',
         'ci.dot.net', 'julialang-s3.julialang.org', 'nim-lang.org', 'ziglang.org'}
for row in rows:
    parsed = urlparse(row[2])
    length = 128 if row[3] == 'sha512' else 64
    if parsed.scheme != 'https' or parsed.hostname not in hosts:
        raise SystemExit('Неожиданный адрес архива: ' + row[2])
    if not re.fullmatch('[0-9a-fA-F]{' + str(length) + '}', row[4]):
        raise SystemExit('Некорректная контрольная сумма: ' + row[0])
    print('\t'.join(row[:4] + (row[4].lower(),) + row[5:]))
PY

unpack() {
    local name=$1 version=$2 archive=$3 strip=$4 executable=$5
    mkdir -- "$stage/$name"
    tar --extract --file "$archive" --directory "$stage/$name" \
        --strip-components="$strip" --no-same-owner
    [[ -x "$stage/$name/$executable" ]] || die "В архиве отсутствует исполняемый файл $name/$executable."
    printf '%s\n' "$version" > "$stage/$name/.nl-install-id"
    mv -- "$stage/$name" "$toolchains_dir/$name"
}

while IFS=$'\t' read -r name version url algorithm checksum strip executable; do
    if [[ -d $toolchains_dir/$name ]]; then
        printf 'Уже установлен: %s %s\n' "$name" "$version"
        continue
    fi
    archive="$downloads/${url##*/}"
    if [[ ! -f $archive ]] || ! check_hash "$algorithm" "$checksum" "$archive"; then
        fetch "$url" "$archive"
    fi
    check_hash "$algorithm" "$checksum" "$archive" || die "Контрольная сумма $name не совпала."
    printf 'Контрольная сумма %s: OK\n' "$name"
    unpack "$name" "$version" "$archive" "$strip" "$executable"
done < "$stage/archives.tsv"

if [[ ! -d $toolchains_dir/swift ]]; then
    swift_url="https://download.swift.org/swift-6.0.3-release/$swift_platform/swift-6.0.3-RELEASE/swift-6.0.3-RELEASE-ubuntu${VERSION_ID}.tar.gz"
    archive="$downloads/${swift_url##*/}"
    fetch 'https://www.swift.org/keys/all-keys.asc' "$stage/swift-keys.asc"
    fetch "$swift_url.sig" "$stage/swift.sig"
    mkdir -- "$stage/gnupg"
    chmod 700 "$stage/gnupg"
    gpg --homedir "$stage/gnupg" --batch --import "$stage/swift-keys.asc"
    if [[ ! -f $archive ]] || ! gpg --homedir "$stage/gnupg" --batch --verify "$stage/swift.sig" "$archive"; then
        fetch "$swift_url" "$archive"
    fi
    gpg --homedir "$stage/gnupg" --batch --verify "$stage/swift.sig" "$archive" || die 'Подпись Swift не прошла проверку.'
    unpack swift "6.0.3-ubuntu${VERSION_ID}" "$archive" 1 usr/bin/swift
else
    printf 'Уже установлен: Swift 6.0.3 для Ubuntu %s\n' "$VERSION_ID"
fi

link_tool() {
    local target=$1 link="$toolchains_dir/bin/$2"
    if [[ -L $link && $(readlink -- "$link") == "$target" ]]; then return; fi
    [[ ! -e $link && ! -L $link ]] || die "Файл $link уже существует. Выберите другой NL_TOOLCHAINS_DIR."
    ln -s -- "$target" "$link"
}
link_tool ../swift/usr/bin/swift swift
link_tool ../swift/usr/bin/swiftc swiftc
link_tool ../dotnet/dotnet dotnet
link_tool ../julia/bin/julia julia
link_tool ../nim/bin/nim nim
link_tool ../zig/zig zig
link_tool /usr/bin/lua5.4 lua
cp -- "$stage/archives.tsv" "$toolchains_dir/ubuntu-archives.tsv"
printf 'Ubuntu %s x86_64\n' "$VERSION_ID" > "$toolchains_dir/.nl-ubuntu-native"

export DOTNET_ROOT="$toolchains_dir/dotnet"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
swift_version="$("$toolchains_dir/swift/usr/bin/swift" --version)"
[[ $swift_version == *'Swift version 6.0.3'* ]] || die 'Неожиданная версия Swift.'
[[ $("$toolchains_dir/dotnet/dotnet" --version) == 8.0.428 ]] || die 'Неожиданная версия .NET SDK.'
[[ $("$toolchains_dir/julia/bin/julia" --startup-file=no -e 'print(VERSION)') == 1.10.10 ]] || die 'Неожиданная версия Julia.'
nim_version="$("$toolchains_dir/nim/bin/nim" --version)"
[[ $nim_version == *'Version 2.4.4'* ]] || die 'Неожиданная версия Nim.'
[[ $("$toolchains_dir/zig/zig" version) == 0.13.0 ]] || die 'Неожиданная версия Zig.'
printf '\nУстановка завершена. Закреплённые версии подтверждены.\n'
printf 'Каталог сред: %s\n' "$toolchains_dir"
printf 'В каталоге проекта выполните:\n'
printf '  export NL_TOOLCHAINS_DIR=%q\n' "$toolchains_dir"
printf '  bash show.sh 1.1\n'
