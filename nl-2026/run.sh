#!/usr/bin/env bash
set -euo pipefail

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$root/env.sh" ]]; then source "$root/env.sh"; fi

if [[ ${1:-} == --help || ${1:-} == -h ]]; then
    printf 'Запуск одного задания: bash run.sh 1.1\n'
    printf 'Запуск всех заданий: bash run.sh\n'
    printf 'Номера заданий: 1.1–1.4, 2.1–2.4, 3.1–3.4, 4.1–4.4, 5.1–5.4.\n'
    printf 'Результаты сохраняются в .output/номер_задания/.\n'
    exit 0
fi
if [[ $# == 0 ]]; then
    for section in {1..5}; do
        for task in {1..4}; do
            bash "$root/run.sh" "$section.$task"
        done
    done
    exit 0
fi
if [[ $# != 1 ]]; then
    printf 'Запуск: bash run.sh [номер_задания]\n' >&2
    exit 2
fi

id=$1
case "$id" in
    1.1) folder=1_threads/task_1_rust; title='Rust: параллельный подсчёт треугольников' ;;
    1.2) folder=1_threads/task_2_kotlin; title='Kotlin: читатели и писатель' ;;
    1.3) folder=1_threads/task_3_d; title='D: граница Парето' ;;
    1.4) folder=1_threads/task_4_ada; title='Ada: исправление ошибок Хэмминга' ;;
    2.1) folder=2_algorithms/task_1_haskell; title='Haskell: определитель через миноры' ;;
    2.2) folder=2_algorithms/task_2_prolog; title='Prolog: решение буквенного примера' ;;
    2.3) folder=2_algorithms/task_3_ocaml; title='OCaml: минимизация конечного автомата' ;;
    2.4) folder=2_algorithms/task_4_scheme; title='Scheme: преобразование Барроуза — Уилера' ;;
    3.1) folder=3_io/task_1_lua; title='Lua: проверка прав доступа' ;;
    3.2) folder=3_io/task_2_perl; title='Perl: проверка шаблонов перевода' ;;
    3.3) folder=3_io/task_3_ruby; title='Ruby: контраст текста и фона' ;;
    3.4) folder=3_io/task_4_swift; title='Swift: восстановление файла через XOR' ;;
    4.1) folder=4_client_server/task_1_erlang; title='Erlang: камень, ножницы, бумага' ;;
    4.2) folder=4_client_server/task_2_elixir; title='Elixir: сервер системы сравнений' ;;
    4.3) folder=4_client_server/task_3_groovy; title='Groovy: поиск IPv4-маршрута' ;;
    4.4) folder=4_client_server/task_4_nim; title='Nim: локальный SMTP-сервер' ;;
    5.1) folder=5_convert/task_1_clojure; title='Clojure: torrent → magnet' ;;
    5.2) folder=5_convert/task_2_fsharp; title='F#: CSV → MIDI' ;;
    5.3) folder=5_convert/task_3_julia; title='Julia: DER → PEM' ;;
    5.4) folder=5_convert/task_4_zig; title='Zig: USTAR → ar' ;;
    *) printf 'Неизвестный номер задания: %s\n' "$id" >&2; exit 2 ;;
esac

out="$root/.output/$id"
mkdir -p -- "$out"

run_task() (
    set -euo pipefail
    work="$(mktemp -d)"
    children=()
    cleanup() {
        local status=$?
        for child in "${children[@]}"; do kill "$child" 2>/dev/null || true; done
        for child in "${children[@]}"; do wait "$child" 2>/dev/null || true; done
        rm -rf -- "$work"
        return "$status"
    }
    trap cleanup EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    cd -- "$root/$folder"

    build_dir="$root/.build/$id"
    if [[ -f $build_dir/build.log ]]; then : > "$build_dir/build.log"; fi
    compile() {
        mkdir -p -- "$build_dir"
        if "$@" >> "$build_dir/build.log" 2>&1; then
            return 0
        else
            local status=$?
            cat -- "$build_dir/build.log"
            return "$status"
        fi
    }

    show_input() {
        printf '\nВход: %s\n' "$1"
        cat -- "$1"
    }
    ready() {
        local pid=$1 path=$2 log=$3
        for _ in {1..300}; do
            if [[ -s $path ]]; then return; fi
            if ! kill -0 "$pid" 2>/dev/null; then
                cat -- "$log"
                printf 'Сервер завершился до готовности.\n' >&2
                return 1
            fi
            sleep 0.05
        done
        cat -- "$log"
        printf 'Сервер не сообщил порт вовремя.\n' >&2
        return 1
    }

    printf '\n%s — %s\n' "$id" "$title"
    case "$id" in
        1.1)
            show_input sample_input.txt
            compile rustc --edition=2021 -O main.rs -o "$work/triangles"
            printf '\nРезультат\n'
            "$work/triangles" < sample_input.txt
            ;;
        1.2)
            show_input sample_input.txt
            compile kotlinc Main.kt -jvm-target 1.8 -include-runtime -d "$work/snapshots.jar"
            printf '\nРезультат\n'
            java -jar "$work/snapshots.jar" < sample_input.txt
            ;;
        1.3)
            show_input sample_input.txt
            source_file="$PWD/main.d"
            if command -v ldc2 >/dev/null 2>&1; then
                (cd -- "$work"; compile ldc2 -O2 -of=pareto "$source_file")
            elif command -v dmd >/dev/null 2>&1; then
                (cd -- "$work"; compile dmd -O -of=pareto "$source_file")
            elif command -v gdc >/dev/null 2>&1; then
                compile gdc -O2 main.d -o "$work/pareto"
            elif command -v gdc-12 >/dev/null 2>&1; then
                compile gdc-12 -O2 main.d -o "$work/pareto"
            else
                printf 'Не найден компилятор D: ldc2, dmd или gdc.\n' >&2
                exit 127
            fi
            printf '\nРезультат\n'
            "$work/pareto" < sample_input.txt
            ;;
        1.4)
            show_input sample_input.txt
            compile gnatmake -q -O2 -gnat2012 -D "$work" main.adb -o "$work/hamming"
            printf '\nРезультат\n'
            "$work/hamming" < sample_input.txt
            ;;
        2.1)
            show_input sample_input.txt
            if command -v ghc >/dev/null 2>&1; then
                compile ghc -v0 -O2 -outputdir "$work" -o "$work/determinant" main.hs
                printf '\nРезультат\n'
                "$work/determinant" < sample_input.txt
            else
                printf '\nРезультат\n'
                runghc main.hs < sample_input.txt
            fi
            ;;
        2.2)
            show_input sample_input.txt
            printf '\nРезультат\n'
            swipl -q -f none -s main.pl < sample_input.txt
            ;;
        2.3)
            show_input sample_input.txt
            compile ocamlc -c -o "$work/main.cmo" main.ml
            compile ocamlc -o "$work/dfa" "$work/main.cmo"
            printf '\nРезультат\n'
            ocamlrun "$work/dfa" < sample_input.txt
            ;;
        2.4)
            show_input sample_input.txt
            printf '\nРезультат\n'
            GUILE_AUTO_COMPILE=0 guile --no-auto-compile -s main.scm < sample_input.txt
            ;;
        3.1)
            show_input sample_users.tsv
            show_input sample_files.tsv
            show_input sample_queries.txt
            printf '\nРезультат\n'
            lua main.lua sample_users.tsv sample_files.tsv "$out/queries.log" < sample_queries.txt
            printf '\nЖурнал запросов\n'
            cat -- "$out/queries.log"
            ;;
        3.2)
            show_input sample.tsv
            printf '\nРезультат\n'
            rm -f -- "$out/report.tsv"
            perl main.pl sample.tsv "$out/report.tsv" || {
                status=$?
                if [[ $status != 2 ]]; then exit "$status"; fi
            }
            cat -- "$out/report.tsv"
            ;;
        3.3)
            show_input sample.csv
            printf '\nПорог контраста: 4.5\nРезультат\n'
            ruby main.rb sample.csv "$out/report.csv" <<< '4.5'
            cat -- "$out/report.csv"
            ;;
        3.4)
            printf '\nВход: sample_a.bin\n'
            od -An -tx1 -v sample_a.bin
            printf '\nВход: sample_b.bin\n'
            od -An -tx1 -v sample_b.bin
            compile swiftc main.swift -o "$work/xor_files"
            printf '\nСоздание файла чётности\n'
            "$work/xor_files" prepare sample_a.bin sample_b.bin "$out/parity.bin"
            od -An -tx1 -v "$out/parity.bin"
            printf '\nВосстановление второго файла\n'
            "$work/xor_files" restore "$out/parity.bin" sample_a.bin "$out/restored.bin"
            od -An -tx1 -v "$out/restored.bin"
            ;;
        4.1)
            compile erlc -o "$work" server.erl client.erl
            printf '\nХоды клиентов: камень (r) и ножницы (s).\n'
            timeout 25s erl -noshell -pa "$work" -s server main -extra 0 "$work/port" > "$out/server.log" 2>&1 &
            server_pid=$!
            children=("$server_pid")
            ready "$server_pid" "$work/port" "$out/server.log"
            port="$(cat -- "$work/port")"
            timeout 22s erl -noshell -pa "$work" -s client main -extra "$port" r > "$out/client_1.log" 2>&1 &
            first=$!
            children+=("$first")
            timeout 22s erl -noshell -pa "$work" -s client main -extra "$port" s > "$out/client_2.log" 2>&1 &
            second=$!
            children+=("$second")
            wait "$first"
            wait "$second"
            wait "$server_pid"
            children=()
            printf '\nСервер\n'
            cat -- "$out/server.log"
            printf '\nКлиент с ходом r\n'
            cat -- "$out/client_1.log"
            printf '\nКлиент с ходом s\n'
            cat -- "$out/client_2.log"
            ;;
        4.2)
            printf '\nx ≡ 2 (mod 3), x ≡ 3 (mod 5)\n'
            timeout 35s elixir server.exs 0 1 "$work/port" > "$out/server.log" 2>&1 &
            server_pid=$!
            children=("$server_pid")
            ready "$server_pid" "$work/port" "$out/server.log"
            port="$(cat -- "$work/port")"
            printf '\nОтвет клиенту\n'
            elixir client.exs "$port" 2 3 3 5 | tee "$out/client.log"
            wait "$server_pid"
            children=()
            printf '\nСервер\n'
            cat -- "$out/server.log"
            ;;
        4.3)
            show_input sample_routes.tsv
            timeout 45s groovy server.groovy sample_routes.tsv 0 3 "$work/port" > "$out/server.log" 2>&1 &
            server_pid=$!
            children=("$server_pid")
            ready "$server_pid" "$work/port" "$out/server.log"
            port="$(cat -- "$work/port")"
            : > "$out/client.log"
            for address in 10.1.2.3 10.2.3.4 8.8.8.8; do
                printf '\nАдрес: %s\n' "$address"
                groovy client.groovy "$port" "$address" | tee -a "$out/client.log"
            done
            wait "$server_pid"
            children=()
            printf '\nСервер\n'
            cat -- "$out/server.log"
            ;;
        4.4)
            show_input sample_message.txt
            compile nim c --hints:off --nimcache:"$work/cache-server" -o:"$work/smtp_server" server.nim
            compile nim c --hints:off --nimcache:"$work/cache-client" -o:"$work/smtp_client" client.nim
            timeout 30s "$work/smtp_server" 0 1 "$work/mail" "$work/port" > "$out/server.log" 2>&1 &
            server_pid=$!
            children=("$server_pid")
            ready "$server_pid" "$work/port" "$out/server.log"
            port="$(cat -- "$work/port")"
            printf '\nSMTP-сеанс\n'
            "$work/smtp_client" "$port" sample_message.txt | tee "$out/client.log"
            wait "$server_pid"
            children=()
            cp -- "$work/mail/message_001.eml" "$out/message_001.eml"
            printf '\nСервер\n'
            cat -- "$out/server.log"
            printf '\nСохранённое письмо\n'
            cat -- "$out/message_001.eml"
            ;;
        5.1)
            printf '\nВход: sample.torrent\n'
            wc -c sample.torrent
            printf '\nРезультат\n'
            clojure main.clj sample.torrent "$out/magnet.txt"
            ;;
        5.2)
            show_input sample.csv
            printf '\nРезультат\n'
            dotnet fsi --exec main.fsx sample.csv "$out/music.mid"
            printf '\nБайты MIDI-файла\n'
            od -Ax -tx1 -v "$out/music.mid"
            ;;
        5.3)
            printf '\nВход: sample.der\n'
            wc -c sample.der
            printf '\nРезультат\n'
            julia --startup-file=no main.jl sample.der "$out/certificate.pem"
            head -n 4 "$out/certificate.pem"
            printf '...\n'
            tail -n 1 "$out/certificate.pem"
            ;;
        5.4)
            printf '\nВход: sample.tar\n'
            tar -tf sample.tar
            printf '\nРезультат\n'
            compile zig build-exe --cache-dir "$work/zig-cache" --global-cache-dir "$work/zig-global" main.zig -femit-bin="$work/ustar_to_ar"
            "$work/ustar_to_ar" sample.tar "$out/archive.ar"
            TZ=UTC ar tv "$out/archive.ar"
            printf '\nСодержимое hello.txt\n'
            ar p "$out/archive.ar" hello.txt
            ;;
    esac
    printf '\nФайлы результата: .output/%s/\n' "$id"
)

run_task 2>&1 | tee "$out/result.txt"
