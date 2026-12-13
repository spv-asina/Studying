# Компьютерная графика

Шилов Павел Васильевич, СПбПУ.
Преподаватель: Беляев Сергей Юрьевич.

Лабораторные работы выполнены на основе учебных
примеров Microsoft Direct3D 11 с использованием C++ и HLSL.

| Работа | Исходный код | Результат |
|---|---|---|
| 1 | [Tutorial01](Tutorial01/) | [Скриншот](screenshots/lab1.png) |
| 2 | [Tutorial02](Tutorial02/) | [Скриншот](screenshots/lab2.png) |
| 3 | [Tutorial04](Tutorial04/) | [Кадр 1](screenshots/lab3-far.png), [Кадр 2](screenshots/lab3-near.png) |
| 4 | [Tutorial06](Tutorial06/) | [Скриншот](screenshots/lab4.png) |
| Повышенная сложность | [Tutorial07](Tutorial07/) | [Скриншот](screenshots/lab5.png) |

Готовые исполняемые файлы Windows x64 находятся в каталоге `bin`.

Для сборки исходников используется Visual Studio 2022,
Windows SDK и CMake. Скрипт сборки: `build.ps1`.

Программы собраны MinGW-w64 и проверены через Wine.
Нативная проверка Windows и MSVC не проводилась.

[Результаты тестирования](TEST_RESULT.md)
