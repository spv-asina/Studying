#!/usr/bin/env bash
set -euo pipefail

usage() {
    printf '%s\n' \
        'bash setup.sh 1.1        установить среду одного задания' \
        'bash setup.sh            установить среды всех 20 заданий' \
        'bash setup.sh --plan 1.1  показать план без изменений' \
        'Portable-среды: ~/.local/share/nl-2026/toolchains либо NL_TOOLCHAINS_DIR.'
}
die() { printf 'Ошибка: %s\n' "$*" >&2; exit 1; }
plan=false
if [[ ${1:-} == --help || ${1:-} == -h ]]; then usage; exit 0; fi
if [[ ${1:-} == --plan ]]; then plan=true; shift; fi
[[ $# -le 1 ]] || die 'Укажите один номер задания; см. --help.'
selected=${1:-all}
[[ $selected == all || $selected =~ ^[1-5]\.[1-4]$ ]] || die "Неизвестное задание: $selected"
[[ -r /etc/os-release ]] || die 'Не найден /etc/os-release.'
source /etc/os-release
[[ ${ID:-} == ubuntu ]] || die 'Этот скрипт предназначен для Ubuntu.'
[[ $(uname -m) == x86_64 ]] || die 'Нужен компьютер x86_64 / amd64.'
project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
toolchains_dir="${NL_TOOLCHAINS_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/nl-2026/toolchains}"
if [[ -f $project_dir/env.sh ]]; then source "$project_dir/env.sh"; fi
if [[ -d $toolchains_dir/bin ]]; then export PATH="$toolchains_dir/bin:$PATH"; fi

want() { [[ $selected == all || $selected == "$1" ]]; }
packages=()
names=()
versions=()
executables=()
portable() { names+=("$1"); versions+=("$2"); executables+=("$3"); }
swift_mode=none
swift_compiler=''
swift_release=''
swift_platform=''
gcc_version=''
if want 3.4; then
    case ${VERSION_ID:-unknown} in
        22.04) swift_mode=native; swift_release=6.0.3; swift_platform=ubuntu2204; gcc_version=11 ;;
        24.04) swift_mode=native; swift_release=6.0.3; swift_platform=ubuntu2404; gcc_version=13 ;;
        26.04) swift_mode=native; swift_release=6.4.4; swift_platform=ubuntu2604; gcc_version=15 ;;
        *)
            if command -v swiftc >/dev/null 2>&1; then
                swift_mode=existing
                swift_compiler="$(command -v swiftc)"
            else
                swift_mode=unsupported
            fi
            ;;
    esac
fi

for section in 1 2 3 4 5; do
    for number in 1 2 3 4; do
        task="$section.$number"
        want "$task" || continue
        case "$task" in
            1.1) packages+=(rustc build-essential) ;;
            1.2) packages+=(kotlin openjdk-17-jdk) ;;
            1.3) packages+=(ldc build-essential) ;;
            1.4) packages+=(gnat build-essential) ;;
            2.1) packages+=(ghc build-essential) ;;
            2.2) packages+=(swi-prolog-nox) ;;
            2.3) packages+=(ocaml) ;;
            2.4) packages+=(guile-3.0) ;;
            3.1) packages+=(lua5.4) ;;
            3.2) packages+=(perl) ;;
            3.3) packages+=(ruby) ;;
            3.4)
                if [[ $swift_mode == native ]]; then
                    portable swift "$swift_release-ubuntu$VERSION_ID" usr/bin/swiftc
                    packages+=(build-essential binutils git gnupg2 libc6-dev libcurl4-openssl-dev
                        libedit2 "libgcc-$gcc_version-dev" libncurses-dev libpython3-dev
                        libsqlite3-0 "libstdc++-$gcc_version-dev" libxml2-dev libz3-dev
                        pkg-config tzdata zip unzip zlib1g-dev)
                    if [[ $VERSION_ID == 22.04 ]]; then packages+=(python3-lldb-13); fi
                    if [[ $VERSION_ID == 26.04 ]]; then packages+=(binutils-gold); fi
                elif [[ $swift_mode == existing ]]; then
                    packages+=(build-essential)
                fi
                ;;
            4.1) packages+=(erlang-base erlang-crypto erlang-dev) ;;
            4.2) packages+=(elixir) ;;
            4.3) packages+=(groovy openjdk-17-jdk) ;;
            4.4) portable nim 2.4.4 bin/nim; packages+=(build-essential) ;;
            5.1) packages+=(clojure openjdk-17-jdk) ;;
            5.2)
                portable dotnet 8.0.428 dotnet
                packages+=(libicu-dev libssl-dev libgssapi-krb5-2 libstdc++6 libunwind8 zlib1g tzdata)
                ;;
            5.3) portable julia 1.10.10 bin/julia; packages+=(libatomic1) ;;
            5.4) portable zig 0.13.0 zig; packages+=(binutils) ;;
        esac
    done
done
if [[ ${#names[@]} -gt 0 ]]; then
    packages+=(ca-certificates curl python3 tar xz-utils)
fi
declare -A seen=()
unique=()
for package in "${packages[@]}"; do
    if [[ -z ${seen[$package]:-} ]]; then unique+=("$package"); seen[$package]=1; fi
done
packages=("${unique[@]}")

editor_needed=true
for editor in code gedit gnome-text-editor; do
    if command -v "$editor" >/dev/null 2>&1; then editor_needed=false; break; fi
done
choose_editor() {
    local package candidate
    for package in gnome-text-editor gedit; do
        candidate="$(LC_ALL=C apt-cache policy "$package" 2>/dev/null | awk '/Candidate:/ {print $2; exit}')"
        if [[ -n $candidate && $candidate != '(none)' ]]; then
            printf '%s\n' "$package"
            return 0
        fi
    done
    return 1
}
swift_hint() {
    printf 'Swift 3.4: для Ubuntu %s нативная сборка автоматически не выбрана.\n' "${VERSION_ID:-unknown}" >&2
    printf '%s\n' \
        'Остальные задания устанавливаются отдельно: bash setup.sh 1.1' \
        'Официальная установка Swift: https://www.swift.org/install/linux/' \
        'Контейнер с компиляцией и запуском внутри: https://www.swift.org/install/linux/docker/' >&2
}
if $plan; then
    printf 'Ubuntu %s, x86_64; задания: %s\n' "${VERSION_ID:-unknown}" "$selected"
    printf 'apt:'
    if [[ ${#packages[@]} -gt 0 ]]; then printf ' %s' "${packages[@]}"; fi
    printf '\n'
    if $editor_needed; then
        if editor_package="$(choose_editor)"; then
            printf 'Редактор apt: %s\n' "$editor_package"
        else
            printf 'Редактор: выбрать gnome-text-editor или gedit после apt-get update.\n'
        fi
    else
        printf 'Редактор: уже установлен, дополнительный пакет не нужен.\n'
    fi
    for index in "${!names[@]}"; do
        printf 'Portable: %s %s -> %s/%s\n' "${names[index]}" "${versions[index]}" "$toolchains_dir" "${names[index]}"
    done
    if [[ $swift_mode == existing ]]; then printf 'Swift: проверить Foundation/Data через %s\n' "$swift_compiler"; fi
    if [[ $swift_mode == unsupported ]]; then swift_hint; fi
    exit 0
fi
if [[ $selected == 3.4 && $swift_mode == unsupported ]]; then swift_hint; exit 1; fi
[[ $EUID -ne 0 ]] || die 'Запустите скрипт обычным пользователем, без sudo.'
command -v sudo >/dev/null || die 'Команда sudo не найдена.'

if [[ ${#names[@]} -gt 0 ]] || want 3.1; then
    mkdir -p -- "$toolchains_dir"
    toolchains_dir="$(cd -- "$toolchains_dir" && pwd)"
    [[ -O $toolchains_dir && -w $toolchains_dir ]] || die "Нужен собственный доступный каталог: $toolchains_dir"
    [[ $toolchains_dir != / && $toolchains_dir != "$project_dir" ]] || die 'Выберите отдельный каталог для сред.'
    [[ ! -L $toolchains_dir/bin ]] || die "Каталог $toolchains_dir/bin не должен быть ссылкой."
    mkdir -p -- "$toolchains_dir/bin"
    [[ -O $toolchains_dir/bin ]] || die "Каталог $toolchains_dir/bin принадлежит другому пользователю."
fi
for index in "${!names[@]}"; do
    target="$toolchains_dir/${names[index]}"
    if [[ -e $target || -L $target ]]; then
        [[ -d $target && ! -L $target && -O $target && -f $target/.nl-install-id ]] ||
            die "Каталог $target создан не этим скриптом. Выберите другой NL_TOOLCHAINS_DIR."
        [[ $(cat -- "$target/.nl-install-id") == "${versions[index]}" && -x "$target/${executables[index]}" ]] ||
            die "В $target другая или неполная версия. Сохраните её отдельно либо выберите другой NL_TOOLCHAINS_DIR."
    fi
done

printf 'Ubuntu %s, x86_64; установка: %s\n' "${VERSION_ID:-unknown}" "$selected"
sudo apt-get update
if $editor_needed; then
    editor_package="$(choose_editor)" || die 'В apt не найдены gnome-text-editor и gedit. Проверьте стандартные репозитории Ubuntu.'
    packages+=("$editor_package")
fi
if [[ ${#packages[@]} -gt 0 ]]; then
    sudo apt-get install -y --no-install-recommends "${packages[@]}"
fi

stage=''
cleanup() { if [[ -n $stage ]]; then rm -rf -- "$stage"; fi; }
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
if [[ ${#names[@]} -gt 0 ]]; then
    downloads="$toolchains_dir/downloads"
    mkdir -p -- "$downloads"
    stage="$(mktemp -d "$toolchains_dir/.nl-install.XXXXXXXX")"
elif [[ $swift_mode == existing ]]; then
    stage="$(mktemp -d)"
fi

fetch() {
    local url=$1 output=$2
    printf 'Загрузка: %s\n' "$url"
    curl --fail --location --show-error --retry 3 --connect-timeout 30 \
        --proto '=https' --proto-redir '=https' --tlsv1.2 --output "$output.part" "$url"
    mv -- "$output.part" "$output"
}
check_hash() {
    local algorithm=$1 expected=$2 archive=$3 actual
    actual="$("${algorithm}sum" "$archive")"
    actual=${actual%% *}
    [[ $actual == "$expected" ]]
}
unpack() {
    local name=$1 version=$2 archive=$3 strip=$4 executable=$5
    mkdir -- "$stage/$name"
    tar --extract --file "$archive" --directory "$stage/$name" --strip-components="$strip" --no-same-owner
    [[ -x "$stage/$name/$executable" ]] || die "В архиве отсутствует исполняемый файл $name/$executable."
    printf '%s\n' "$version" > "$stage/$name/.nl-install-id"
    mv -- "$stage/$name" "$toolchains_dir/$name"
}
link_tool() {
    local target=$1 link="$toolchains_dir/bin/$2"
    if [[ -L $link && $(readlink -- "$link") == "$target" ]]; then return; fi
    [[ ! -e $link && ! -L $link ]] || die "Файл $link уже существует. Выберите другой NL_TOOLCHAINS_DIR."
    ln -s -- "$target" "$link"
}

missing=()
for name in "${names[@]}"; do
    if [[ -d $toolchains_dir/$name || $name == swift ]]; then continue; fi
    missing+=("$name")
    case "$name" in
        dotnet) fetch 'https://dotnetcli.blob.core.windows.net/dotnet/release-metadata/8.0/releases.json' "$stage/dotnet.json" ;;
        julia) fetch 'https://julialang-s3.julialang.org/bin/versions.json' "$stage/julia.json" ;;
        nim) fetch 'https://nim-lang.org/download/nim-2.4.4-linux_x64.tar.xz.sha256' "$stage/nim.sha256" ;;
        zig) fetch 'https://ziglang.org/download/index.json' "$stage/zig.json" ;;
    esac
done
if [[ ${#missing[@]} -gt 0 ]]; then
    python3 - "$stage" "${missing[@]}" > "$stage/archives.tsv" <<'PY'
import json
import pathlib
import re
import sys
from urllib.parse import urlparse

base = pathlib.Path(sys.argv[1])
rows = []
for name in sys.argv[2:]:
    if name == 'dotnet':
        data = json.loads((base / 'dotnet.json').read_text())
        sdk = next(sdk for release in data['releases']
                   for sdk in release.get('sdks', []) + ([release['sdk']] if 'sdk' in release else [])
                   if sdk['version'] == '8.0.428')
        file = next(f for f in sdk['files'] if f.get('rid') == 'linux-x64' and f['name'].endswith('.tar.gz'))
        rows.append((name, '8.0.428', file['url'], 'sha512', file['hash'], '0', 'dotnet'))
    elif name == 'julia':
        data = json.loads((base / 'julia.json').read_text())
        file = next(f for f in data['1.10.10']['files'] if f.get('triplet') == 'x86_64-linux-gnu' and f['url'].endswith('.tar.gz'))
        rows.append((name, '1.10.10', file['url'], 'sha256', file['sha256'], '1', 'bin/julia'))
    elif name == 'nim':
        fields = (base / 'nim.sha256').read_text().split()
        if len(fields) != 2 or fields[1].lstrip('*') != 'nim-2.4.4-linux_x64.tar.xz':
            raise SystemExit('Неожиданный формат официальной контрольной суммы Nim.')
        rows.append((name, '2.4.4', 'https://nim-lang.org/download/nim-2.4.4-linux_x64.tar.xz', 'sha256', fields[0], '1', 'bin/nim'))
    elif name == 'zig':
        file = json.loads((base / 'zig.json').read_text())['0.13.0']['x86_64-linux']
        rows.append((name, '0.13.0', file['tarball'], 'sha256', file['shasum'], '1', 'zig'))
hosts = {'builds.dotnet.microsoft.com', 'dotnetcli.blob.core.windows.net', 'ci.dot.net',
         'julialang-s3.julialang.org', 'nim-lang.org', 'ziglang.org'}
for row in rows:
    parsed = urlparse(row[2])
    length = 128 if row[3] == 'sha512' else 64
    if parsed.scheme != 'https' or parsed.hostname not in hosts:
        raise SystemExit('Неожиданный адрес архива: ' + row[2])
    if not re.fullmatch('[0-9a-fA-F]{' + str(length) + '}', row[4]):
        raise SystemExit('Некорректная контрольная сумма: ' + row[0])
    print('\t'.join(row[:4] + (row[4].lower(),) + row[5:]))
PY
    while IFS=$'\t' read -r name version url algorithm checksum strip executable; do
        archive="$downloads/${url##*/}"
        if [[ ! -f $archive ]] || ! check_hash "$algorithm" "$checksum" "$archive"; then fetch "$url" "$archive"; fi
        check_hash "$algorithm" "$checksum" "$archive" || die "Контрольная сумма $name не совпала."
        unpack "$name" "$version" "$archive" "$strip" "$executable"
    done < "$stage/archives.tsv"
fi

for name in "${names[@]}"; do
    case "$name" in
        dotnet) link_tool ../dotnet/dotnet dotnet ;;
        julia) link_tool ../julia/bin/julia julia ;;
        nim) link_tool ../nim/bin/nim nim ;;
        zig) link_tool ../zig/zig zig ;;
    esac
done
if want 3.1; then link_tool /usr/bin/lua5.4 lua; fi

if [[ $swift_mode == native ]]; then
    if [[ ! -d $toolchains_dir/swift ]]; then
        swift_url="https://download.swift.org/swift-$swift_release-release/$swift_platform/swift-$swift_release-RELEASE/swift-$swift_release-RELEASE-ubuntu$VERSION_ID.tar.gz"
        archive="$downloads/${swift_url##*/}"
        fetch 'https://www.swift.org/keys/all-keys.asc' "$stage/swift-keys.asc"
        fetch "$swift_url.sig" "$stage/swift.sig"
        mkdir -- "$stage/gnupg"
        chmod 700 "$stage/gnupg"
        gpg --homedir "$stage/gnupg" --batch --import "$stage/swift-keys.asc"
        if [[ ! -f $archive ]] || ! gpg --homedir "$stage/gnupg" --batch --verify "$stage/swift.sig" "$archive"; then fetch "$swift_url" "$archive"; fi
        gpg --homedir "$stage/gnupg" --batch --verify "$stage/swift.sig" "$archive" || die 'Подпись Swift не прошла проверку.'
        unpack swift "$swift_release-ubuntu$VERSION_ID" "$archive" 1 usr/bin/swiftc
    fi
    link_tool ../swift/usr/bin/swift swift
    link_tool ../swift/usr/bin/swiftc swiftc
    swift_compiler="$toolchains_dir/swift/usr/bin/swiftc"
fi

export NL_TOOLCHAINS_DIR="$toolchains_dir"
if [[ -f $project_dir/env.sh ]]; then source "$project_dir/env.sh"; fi
if [[ -d $toolchains_dir/bin ]]; then export PATH="$toolchains_dir/bin:$PATH"; fi
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_SKIP_FIRST_TIME_EXPERIENCE=1
if want 1.1; then
    rust_version="$(rustc --version | awk '{print $2}')"
    dpkg --compare-versions "$rust_version" ge 1.63 ||
        die "Используется $(command -v rustc) версии $rust_version; нужен Rust >= 1.63. Проверьте PATH и обновления Ubuntu."
fi
for name in "${names[@]}"; do
    case "$name" in
        dotnet)
            export DOTNET_ROOT="$toolchains_dir/dotnet"
            [[ $("$DOTNET_ROOT/dotnet" --version) == 8.0.428 ]] || die 'Неожиданная версия .NET SDK.'
            ;;
        julia) [[ $("$toolchains_dir/julia/bin/julia" --startup-file=no -e 'print(VERSION)') == 1.10.10 ]] || die 'Неожиданная версия Julia.' ;;
        nim)
            output="$("$toolchains_dir/nim/bin/nim" --version)"
            [[ $output == *'Version 2.4.4'* ]] || die 'Неожиданная версия Nim.'
            ;;
        zig) [[ $("$toolchains_dir/zig/zig" version) == 0.13.0 ]] || die 'Неожиданная версия Zig.' ;;
        swift)
            output="$("$swift_compiler" --version)"
            [[ $output == *"Swift version $swift_release"* ]] || die 'Неожиданная версия Swift.'
            ;;
    esac
done

probe_swift() {
    cat > "$stage/foundation.swift" <<'SWIFT'
import Foundation
let path = URL(fileURLWithPath: CommandLine.arguments[1])
let bytes = Data([0, 127, 255])
try bytes.write(to: path, options: .atomic)
guard try Data(contentsOf: path) == bytes else { exit(1) }
print("Foundation/Data: OK")
SWIFT
    "$swift_compiler" "$stage/foundation.swift" -o "$stage/foundation" || return 1
    "$stage/foundation" "$stage/data.bin" || return 1
}
if [[ $swift_mode == native || $swift_mode == existing ]]; then
    if ! probe_swift; then
        printf 'Swift по пути %s не прошёл проверку Foundation/Data на Ubuntu %s.\n' "$swift_compiler" "${VERSION_ID:-unknown}" >&2
        swift_hint
        exit 1
    fi
fi
if [[ $swift_mode == unsupported ]]; then
    printf 'Зависимости остальных выбранных заданий установлены.\n'
    swift_hint
    exit 1
fi
printf '\nЗависимости выбранных заданий установлены: %s\n' "$selected"
if [[ ${#names[@]} -gt 0 ]] || want 3.1; then
    printf '  export NL_TOOLCHAINS_DIR=%q\n' "$toolchains_dir"
fi
if [[ $selected == all ]]; then selected=1.1; fi
printf '  bash show.sh %s\n' "$selected"

