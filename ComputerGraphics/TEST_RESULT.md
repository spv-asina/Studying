# Результат проверки, 14 декабря 2026

Среда: MinGW-w64 GCC 13-win32, Wine 10.0, CMake 4.2.3, DirectXMath из официального репозитория Microsoft (локальная зависимость сборки).

| Работа | Сборка PE x64 | Запуск Wine | Визуальная проверка | Скриншот |
|---|---|---|---|---|
| 1 Tutorial01 | PASS | PASS | PASS: окно 960×540, ФИО, бирюзовый фон | `lab1.png` |
| 2 Tutorial02 | PASS | PASS | PASS: четырёхугольник, новый цвет | `lab2.png` |
| 3 Tutorial04 | PASS | PASS | PASS: вращение, разные видимые размеры при переносе по Z | `lab3-far.png`, `lab3-near.png` |
| 4 Tutorial06 | PASS | PASS | PASS: вращение, различимое диффузное и зеркальное освещение, маркер направления света | `lab4.png` |
| 5 Tutorial07 | PASS | PASS | PASS: вращение, оригинальная текстура, освещение граней | `lab5.png` |

Команды: `python3 check_sources.py` — PASS (11/11); `DIRECTXMATH_INCLUDE_DIR=../DirectXMath/Inc bash build-linux.sh` — PASS; `bash run-linux.sh N [FRAME_TIME]` — окна реально открыты через Wine. Работы 3–5 также запущены без фиксированного времени: между двумя кадрами через 1 с изменились соответственно 52853, 53122 и 82273 пикселя.

Пять файлов — PE32+ x86-64 GUI. Зависимости: стандартные Windows `KERNEL32.dll`, `USER32.dll`, `d3d11.dll`, `msvcrt.dll`; в работах 2–5 также `D3DCOMPILER_47.dll`. Шейдеры `.fx` и `seafloor.dds` лежат рядом с соответствующими EXE. Сторонних runtime DLL MinGW не обнаружено.

MSVC / Visual Studio 2022: **NOT RUN** — настоящее Windows-окружение недоступно. Запуск на Windows 10/11: **NOT RUN**. Успех Wine не подтверждает нативную работоспособность. PowerShell-скрипты и сборка через Visual Studio 2022 проверены только статически.

Исходный патч: исправлены `typedef public` и использование `UNREFERENCED_PARAMETER` для `const`-ссылки в `Tutorial07/DDSTextureLoader.cpp`. Другие исходники не менялись.
