"""Collect verified artifacts, reproducibility instructions and integrity hashes."""
from pathlib import Path
import hashlib
import json
import shutil
from pypdf import PdfReader
from prepare_block03 import ROOT, WORK, OUT, EXTRA, PREFIX, hashes

def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding='utf-8-sig')

write(OUT/(PREFIX+'Репозиторий.txt'), '''https://github.com/dobr2011/chemical-lab

Проект: Chemical Lab
ТалантID: 56627
НТО: 56487
Актуальная ветка: main
https://github.com/dobr2011/chemical-lab/tree/main

Игровые исходники, использованные для записи:
724a17cce2304620d744f091a18caf5f0e02b815
https://github.com/dobr2011/chemical-lab/tree/724a17cce2304620d744f091a18caf5f0e02b815

Презентация, ролики и дополнительные доказательства лежат в 03_Программирование.
Доступ организаторов Numillyash и Professor0Ice необходимо подтвердить.
''')

for name in ('tests','smoke'):
    shutil.copy2(WORK/'core'/(name+'.log'), EXTRA/(PREFIX+('ТестыЯдра.log' if name=='tests' else 'ТестыUI.log')))
for variant,name,target in [('core','04-empty-rejected','ОтказПустойСмеси'),
                            ('core','06-mixing','Смесь'),('core','09-receipt','РезультатОсновногоЦикла'),
                            ('extension','02-orders','НовыйПродуктВТерминале'),
                            ('extension','09-receipt','РезультатНовогоПродукта')]:
    shutil.copy2(WORK/variant/(name+'.png'),EXTRA/(PREFIX+target+'.png'))

instruction = f'''Chemical Lab — блок 03 «Программирование»
Высший уровень, накопительный. ТалантID 56627. НТО 56487.

Состав комплекта
  {PREFIX}Архитектура.pdf — 21 слайд, разделы по порядку шаблона.
  {PREFIX}ОсновнойИгровойЦикл.mp4 — 53,33 с, 1280×800, 24 кадра/с.
  {PREFIX}Репозиторий.txt — GitHub и снимок игровых исходников записи.
  Эта папка — дополнительные доказательства среднего и высшего уровней.

ЧТО ПОКАЗАНО
Основной ролик: 00:03 заказ, 00:08 пустая смесь и безопасный отказ,
00:19 смешивание, 00:30 прибор, 00:43 отправка, 00:47 сводка.
L1–L5 и E0 совпадают с обозначениями в PDF.
Дополнительный ролик «РасширениеЧерезДанные»: 37,58 с.
Новый продукт «Буфер-7» появляется в терминале, в выборе цели и в результате
обработки. Качество в записи — 98%, оплата — 225 ₽ (180 + 25% премии).
Краткий «ПроверкаГраниц.mp4» выделяет из основной записи отказ на пустой смеси.

КАК ДОБАВИТЬ «БУФЕР-7» БЕЗ ПРАВКИ ИГРОВОГО КОДА
1. Клонировать репозиторий, установить Godot 4.7.2 Standard. Для точного
   воспроизведения исходного состояния можно checkout 724a17c.
2. Создать отдельную копию проекта. Сохранить её исходную папку data/.
3. В папке «{PREFIX}ДанныеПосле» лежат три ПОЛНЫХ файла, включая старые записи.
   Копировать их в data/ с удалением префикса ИМЕНИ ФАЙЛА:
     {PREFIX}products.json -> data/products.json
     {PREFIX}recipes.json -> data/recipes.json
     {PREFIX}orders_day1.json -> data/orders_day1.json
   Остальные data/*.json, все src/ и scenes/ оставить исходными.
4. Открыть project.godot в Godot, нажать F5, начать НОВУЮ смену.
   В терминале принять второй заказ: «Буфер-7» (180 ₽, порог 60%).
5. На рабочем столе выбрать эту цель, нажать Нейтрозин, подтвердить 50 мл.
   Дрожь дозатора остаётся обычной. В записи фактически налито 49,669 мл.
6. Открыть микрореактор, выбрать запуск, выставить ползунок под серединой
   зелёного окна и нажать «ВКЛЮЧИТЬ». Удерживать режим до конца прогона.
7. Нажать «ОТПРАВИТЬ ПНЕВМОПОЧТОЙ». Проверить качество, выплату и закрытие.
8. Для отката скопировать три файла из «{PREFIX}ДанныеДо» тем же способом.
   Базовый заказ Люминал-3 сохранён в новой версии. Если оставить его
   непринятым, в сводке будет обычный штраф −5 репутации.

ДАННЫЕ И ДОКАЗАТЕЛЬСТВА
Было: 6 продуктов, 7 рецептов, 1 заказ в первый день.
Стало: 7 продуктов, 8 рецептов, 2 заказа в первый день.
Новый product_id p_buffer7, существующий vessel microreactor.
Рецепт: r_neitrozin 50 мл, цель pH 7,0 и реактивность 0,0, окно [45,70].
Изменения.diff показывает полные изменения трёх JSON, включая форматирование.
НеизменностьКода.json содержит SHA-256 ВСЕХ файлов src/ и scenes/:
обе копии побайтно совпадают с исходным снимком записи. После обновления main
Git нормализовал переводы строк части файлов (CRLF -> LF); содержимое кода
осталось тем же. Поле current_checkout_lf_sha256 даёт контрольные суммы с LF.
Инструмент записи находится отдельно
в tools/ и воспроизводит события мыши; он не подменяет качество, остатки,
режим прибора, дрожь дозатора или состояние заказов.

ГРАНИЧНЫЙ НАБОР
Вход: product_id p_luminal3, flask.contents={{}}, статус заказа taken.
UI объясняет, что сначала нужно приготовить смесь.
Ядро возвращает {{"ok":false,"error":"flask_empty"}}.
ГраничныйНабор.json содержит снимки до и после: они равны.
Тот же заказ затем успешно выполнен в основной записи: 95%, 150 ₽, репутация 55.

ТЕСТЫ И ВОСПРОИЗВЕДЕНИЕ
Базовый проект, Godot 4.7.2, отдельная папка user://:
  Godot --headless --path <проект> -s res://tests/run_tests.gd
  Godot --headless --path <проект> res://scenes/smoke.tscn
Результаты запуска 28.11.2026: ядро 258 проверок, UI 92, 0 провалов, коды 0.
В тестах robustness сообщения ERROR ожидаемы: передаётся битый JSON.
В логах записи есть предупреждения о повторном notify_mouse_entered:
это служебные уведомления автокликов, все проверки сценариев прошли.
Набор базовых тестов содержит фиксированные количества исходного контента:
его запускают ДО установки демонстрационных изменённых данных.

Автоматическая запись из текущей main (Python 3):
  python tools/prepare_block03.py
  python tools/prepare_block03.py core import
  python tools/prepare_block03.py core tests
  python tools/prepare_block03.py core smoke
  python tools/prepare_block03.py core capture
  python tools/prepare_block03.py extension import
  python tools/prepare_block03.py extension capture
  python tools/encode_block03.py
Пути к программам можно задать переменными BLOCK03_GODOT и BLOCK03_FFMPEG.
Копии создаются в системном temp с уникальным именем приложения и user://.
Существующие сохранения Chemical Lab не читаются и не изменяются.
PDF собирается tools/build_block03_pdf.py (ReportLab, Pillow, pypdf, Arial).

Проверено: все 21 страницы PDF визуально, метаданные и полное декодирование MP4,
равенство снимков ошибки и хешей исходников, данные до/после.
Оставшееся условие сдачи: подтвердить публичность репозитория либо доступ
аккаунтов Numillyash и Professor0Ice. Публикация видео на внешний хостинг
для этого комплекта не требовалась: MP4 приложен локально.
'''
write(EXTRA/(PREFIX+'Инструкция.txt'),instruction)

proof=json.loads((EXTRA/(PREFIX+'НеизменностьКода.json')).read_text('utf-8'))
assert proof['core_equals_source'] and proof['extension_equals_source']
stages=json.loads((WORK/'stages.json').read_text('utf-8'))
assert proof['source_files']==hashes(Path(stages['core']))
assert proof['source_files']==hashes(Path(stages['extension']))
canonical={}
for name in proof['source_files']:
    recorded=(Path(stages['core'])/name).read_bytes().replace(b'\r\n',b'\n')
    current=(ROOT/name).read_bytes().replace(b'\r\n',b'\n')
    assert recorded==current, 'Gameplay content changed: '+name
    canonical[name]=hashlib.sha256(current).hexdigest()
proof['current_checkout_lf_sha256']=canonical
proof['current_checkout_comparison']='All recorded source content equals main after CRLF to LF normalization only.'
(EXTRA/(PREFIX+'НеизменностьКода.json')).write_text(json.dumps(proof,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
boundary=json.loads((EXTRA/(PREFIX+'ГраничныйНабор.json')).read_text('utf-8'))
assert boundary['before']==boundary['after'] and boundary['equal']
before={p.name.removeprefix(PREFIX):json.loads(p.read_text('utf-8')) for p in (EXTRA/(PREFIX+'ДанныеДо')).glob('*.json')}
after={p.name.removeprefix(PREFIX):json.loads(p.read_text('utf-8')) for p in (EXTRA/(PREFIX+'ДанныеПосле')).glob('*.json')}
for name in ('products.json','recipes.json'):
    assert after[name][:-1]==before[name]
assert after['orders_day1.json']['orders'][:-1]==before['orders_day1.json']['orders']
for name,data in before.items():
    assert data==json.loads((ROOT/'data'/name).read_text('utf-8'))
pdf=PdfReader(OUT/(PREFIX+'Архитектура.pdf'))
assert len(pdf.pages)==21
text='\n'.join(p.extract_text() for p in pdf.pages)
for term in ('56627','56487','DayRunner','flask_empty','Буфер-7','258','92','L1','L5'):
    assert term in text,term
assert any(a.get_object().get('/A',{}).get('/URI','').startswith('https://github.com/')
           for p in pdf.pages for a in p.get('/Annots',[]))
assert all(p.name.startswith(PREFIX) or p.name=='.gdignore' for p in OUT.rglob('*') if p.is_file())
manifest={'project':'Chemical Lab','talent_id':'56627','nto_id':'56487','pdf_pages':len(pdf.pages),
          'core_checks':258,'ui_checks':92,'failed_checks':0,
          'main_video':{'seconds':1280/24,'width':1280,'height':800,'fps':24},
          'extension_video':{'seconds':902/24,'width':1280,'height':800,'fps':24},
          'boundary_state_unchanged':True,'gameplay_source_unchanged':True,
          'sha256':{p.relative_to(OUT).as_posix():hashlib.sha256(p.read_bytes()).hexdigest()
                    for p in sorted(OUT.rglob('*')) if p.is_file() and p.name not in ('.gdignore',PREFIX+'ПроверкаКомплекта.json')}}
(EXTRA/(PREFIX+'ПроверкаКомплекта.json')).write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('VERIFIED: PDF 21 pages, JSON extension, state equality, source hashes, filenames and artifact hashes')
