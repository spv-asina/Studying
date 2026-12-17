#!/usr/bin/env bash
set -euo pipefail

project_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

fail() {
    printf 'Ошибка: %s\n' "$*" >&2
    exit 1
}

usage() {
    printf '%s\n' \
        'bash show.sh 1.1' \
        'bash show.sh --list' \
        'bash show.sh --run-only 1.1' \
        'bash show.sh --print-command 1.1'
}

load_task() {
    case "$1" in
        1.1) task_name='Rust — треугольники в графе'; source_files=('1_threads/task_1_rust/main.rs') ;;
        1.2) task_name='Kotlin — читатели и писатель'; source_files=('1_threads/task_2_kotlin/Main.kt') ;;
        1.3) task_name='D — граница Парето'; source_files=('1_threads/task_3_d/main.d') ;;
        1.4) task_name='Ada — исправление ошибок Хэмминга'; source_files=('1_threads/task_4_ada/main.adb') ;;
        2.1) task_name='Haskell — определитель матрицы'; source_files=('2_algorithms/task_1_haskell/main.hs') ;;
        2.2) task_name='Prolog — буквенный пример'; source_files=('2_algorithms/task_2_prolog/main.pl') ;;
        2.3) task_name='OCaml — минимизация автомата'; source_files=('2_algorithms/task_3_ocaml/main.ml') ;;
        2.4) task_name='Scheme — преобразование Барроуза — Уилера'; source_files=('2_algorithms/task_4_scheme/main.scm') ;;
        3.1) task_name='Lua — права доступа'; source_files=('3_io/task_1_lua/main.lua') ;;
        3.2) task_name='Perl — параметры переводов'; source_files=('3_io/task_2_perl/main.pl') ;;
        3.3) task_name='Ruby — контраст цветов'; source_files=('3_io/task_3_ruby/main.rb') ;;
        3.4) task_name='Swift — восстановление файла через XOR'; source_files=('3_io/task_4_swift/main.swift') ;;
        4.1) task_name='Erlang — камень, ножницы, бумага'; source_files=('4_client_server/task_1_erlang/server.erl' '4_client_server/task_1_erlang/client.erl') ;;
        4.2) task_name='Elixir — число по двум остаткам'; source_files=('4_client_server/task_2_elixir/server.exs' '4_client_server/task_2_elixir/client.exs') ;;
        4.3) task_name='Groovy — IPv4-маршрут'; source_files=('4_client_server/task_3_groovy/server.groovy' '4_client_server/task_3_groovy/client.groovy') ;;
        4.4) task_name='Nim — локальный SMTP'; source_files=('4_client_server/task_4_nim/server.nim' '4_client_server/task_4_nim/client.nim' '4_client_server/task_4_nim/smtp_common.nim') ;;
        5.1) task_name='Clojure — torrent в magnet'; source_files=('5_convert/task_1_clojure/main.clj') ;;
        5.2) task_name='F# — CSV в MIDI'; source_files=('5_convert/task_2_fsharp/main.fsx') ;;
        5.3) task_name='Julia — DER в PEM'; source_files=('5_convert/task_3_julia/main.jl') ;;
        5.4) task_name='Zig — USTAR в ar'; source_files=('5_convert/task_4_zig/main.zig') ;;
        *) return 1 ;;
    esac
}

mode='gui'
task_id=''
for argument in "$@"; do
    case "$argument" in
        --list|--run-only|--print-command)
            [[ "$mode" == 'gui' ]] || fail 'Выберите один режим.'
            mode="$argument"
            ;;
        --help|-h) usage; exit 0 ;;
        -*) fail "Неизвестный параметр: $argument" ;;
        *)
            [[ -z "$task_id" ]] || fail 'Укажите один номер задания.'
            task_id="$argument"
            ;;
    esac
done

if [[ "$mode" == '--list' ]]; then
    [[ -z "$task_id" ]] || fail 'Для --list номер задания не нужен.'
    for section in 1 2 3 4 5; do
        for number in 1 2 3 4; do
            task_id="$section.$number"
            load_task "$task_id"
            printf '%s  %s\n' "$task_id" "$task_name"
        done
    done
    exit 0
fi

[[ -n "$task_id" ]] || { usage >&2; exit 1; }
load_task "$task_id" || fail "Нет задания $task_id. Список: bash show.sh --list"

if [[ "$mode" == '--print-command' ]]; then
    printf 'cd -- %q && bash ./run.sh %q\n' "$project_dir" "$task_id"
    exit 0
fi

[[ -r "$project_dir/run.sh" ]] || fail "Не найден $project_dir/run.sh"
cd -- "$project_dir"

if [[ "$mode" == '--run-only' ]]; then
    exec bash ./run.sh "$task_id"
fi

for index in "${!source_files[@]}"; do
    source_files[index]="$project_dir/${source_files[index]}"
    [[ -f "${source_files[index]}" ]] || fail "Не найден ${source_files[index]}"
done

command -v gnome-terminal >/dev/null 2>&1 || fail 'Нужен gnome-terminal. Для запуска здесь используйте --run-only.'
[[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]] || fail 'Нужен графический сеанс. Для запуска здесь используйте --run-only.'

if command -v code >/dev/null 2>&1; then
    editor=(code --new-window)
elif command -v gedit >/dev/null 2>&1; then
    editor=(gedit --new-window)
elif command -v gnome-text-editor >/dev/null 2>&1; then
    editor=(gnome-text-editor)
elif command -v xdg-open >/dev/null 2>&1; then
    editor=(xdg-open)
else
    fail 'Установите VS Code, gedit или gnome-text-editor. Для запуска здесь используйте --run-only.'
fi

if [[ "${editor[0]}" == 'xdg-open' ]]; then
    for source_file in "${source_files[@]}"; do
        xdg-open "$source_file" </dev/null >/dev/null &
    done
else
    "${editor[@]}" "${source_files[@]}" </dev/null >/dev/null &
fi

gnome-terminal --window --title="$task_id — $task_name" --working-directory="$project_dir" -- \
    bash -c '
        cd -- "$1" || exit 1
        printf "\n$ bash run.sh %s\n\n" "$2"
        result=0
        bash ./run.sh "$2" || result=$?
        printf "\nКод завершения: %s\n" "$result"
        printf "Каталог результатов: .output/%s/. Для закрытия окна введите exit.\n\n" "$2"
        exec bash -i
    ' show.sh "$project_dir" "$task_id"
