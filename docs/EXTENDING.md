# EXTENDING — новый контент только через JSON

Правило НТО (высший уровень блока «Программирование»): новый реагент, продукт,
рецепт, заказ, день, фраза или событие добавляется **правкой `data/*.json`, без
изменения кода**. Ядро (`src/core/`) ничего не знает о конкретных реагентах.

## 1. Добавить реагент

`data/reagents.json`, в массив:

```json
{"id":"r_spectrin","name":"Спектрин","color":"#66ff99","ph":6.0,"reactivity":30,"stock_ml":50,"desc":"Чует порядок в спектре."}
```

Поля: `id` (уникальный), `name`, `color` (hex), `ph` 0–14, `reactivity` −100…+100,
`stock_ml` (дневная поставка), `desc`. Всё остальное посчитает ядро.

## 2. Добавить продукт и рецепт

`data/products.json`:

```json
{"id":"p_spectra","name":"Эссенция Спектра","vessel":"microreactor","chain":[],
 "target_ph":6.0,"target_reactivity":30.0,"radius":1.5,"min_quality":60,
 "temp_window":[40,60],"pressure_window":null,
 "client_hint":"Пример добавления через JSON."}
```

- `vessel`: `microreactor` (окно температуры `temp_window`), `autoclave`
  (`pressure_window`) или `chain` (тогда заполнить `chain`, например
  `["autoclave","microreactor"]`, и оба окна).
- `target_ph`/`target_reactivity` — точка цели на карте спектра; `radius` — допуск.
  Целевую точку удобно посчитать как средневзвешенное по рецепту (как в тестах).

`data/recipes.json` (реагент → мл):

```json
{"product_id":"p_spectra","variant":"main",
 "steps":[{"reagent":"r_spectrin","ml":30},{"reagent":"r_neitrozin","ml":20}],
 "mark_note":"Реплика Марка для справочника."}
```

- `variant`: `main` (один на продукт) или `alt` (альтернативная ветка, как у
  Катализ-М без Окситина). Суммарно `ml` ≤ 100 (лимит колбы).

## 3. Добавить день/заказы

Создайте `data/orders_day6.json`:

```json
{"day":6,"orders":[{"id":"d6_o1","client":"ООО «Пример»","product_id":"p_spectra","qty":1,"min_quality":70,"reward":200,"forbid_reagent":"r_oksitin"}]}
```

- `forbid_reagent` (опционально) — заказ строго без этого реагента: прогон смеси
  с ним отклоняется («Заказ строго без этого реагента!»). Поле должно ссылаться
  на существующий реагент; запрет выполним, если его нет в основном рецепте.
- DB подхватит файл автоматически (шаблон имени `orders_day*.json`).

«Бессрочная практика» (дни после `rules.endless.first_day`) не требует файлов:
заказы генерирует `OrderGen` из продуктов/клиентов `rules.clients`, детерминированно
по номеру дня.

## 4. Фразы, события, туториал

- `data/phrases.json`: пулы `ok` / `fail` / `fired` — строки для сводки дня.
- `data/events.json`: `{"day":6,"type":"reactor_maintenance","text":"..."}` —
  блокирует микрореактор на этот день; `{"day":6,"type":"contaminated","reagent":"r_spectrin","text":"..."}`
  — помечает реагент мутным (портит любую смесь).
- `data/tutorial.json`: шаги `{"id","focus","until","text"}`; `focus` — зона
  комнаты (`terminal`, `book`, `table`, `microreactor`, `autoclave`, `pneumo`,
  `door`, `window`); `until`: `click`, `order_taken`, `book_closed`,
  `mix_started`, `mix_ready`, `sent`.
- `data/rules.json`: баланс (стоимость времени, репутация, окно, дрожь, премия
  `quality.bonus_threshold/bonus_mult`, клиенты и параметры практики `endless.*`)
  — правьте здесь, а не в коде.

## 5. Мод-папка без правки репозитория

`DB.load_dir("user://test_mod/", "merge")` доливает папку поверх основных данных
(реагенты/продукты/рецепты по `id`, остальные файлы заменяются). Пример работает
в тесте `tests/test_extension.gd` — мод с реагентом «Люменит-Экстра» загружается
и считается ядром без единой правки кода.

## Пример diff (что реально меняется при новом контенте)

```diff
--- a/data/reagents.json
+++ b/data/reagents.json
+  {"id":"r_spectrin","name":"Спектрин","color":"#66ff99","ph":6.0,"reactivity":30,"stock_ml":50,"desc":"Чует порядок."},
--- a/data/recipes.json
+++ b/data/recipes.json
+  {"product_id":"p_spectra","variant":"main","steps":[{"reagent":"r_spectrin","ml":30},{"reagent":"r_neitrozin","ml":20}]}
```

Код, сцены, тесты — без изменений. Валидатор (`src/core/db_validate.gd`) проверит
типы, диапазоны и ссылки; битые записи пропускаются с записью ошибки в `DB.last_errors`.
