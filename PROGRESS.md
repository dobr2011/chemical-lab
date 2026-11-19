# PROGRESS — ночная сборка 19→20.11.2026

> Автономная ночная смена по [NIGHT_PLAN.md](NIGHT_PLAN.md). Одна строка на час:
> сделано / сломано / что дальше. Утренняя сводка для команды.

| Время (примерно) | Статус | Что сделано / сломано / что дальше |
|---|---|---|
| 22:55 | ✅ P0 | Прочитан NIGHT_PLAN.md целиком. Удалён мусор `node_2d.tscn`, `.tmp_extract/` не найдена. Создана структура папок §6.2 (data, src/autoload, src/core, src/ui, scenes, tests, tools, docs). Скачан Pixelify Sans TTF (OFL, кириллица) в assets/fonts. project.godot: main scene room.tscn, окно 1280×720, stretch canvas_items/keep, gl_compatibility; убраны лишние строки (d3d12 driver, Jolt). theme.gd с палитрой §3 + конструкторы Undertale-боксов. Заглушка scenes/room.tscn. .gitignore: + build/, .tmp*. Решение: stretch aspect="keep" (рамка комнаты всегда видна целиком). Дальше P1: JSON-контент, DB, ядро, тесты. |
