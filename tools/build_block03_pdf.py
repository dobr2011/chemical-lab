"""Build the requested PDF presentation in the order of the supplied template."""
from pathlib import Path
from urllib.parse import quote
import json
import math
import re
import sys

from PIL import Image
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib.colors import HexColor
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import Paragraph, Table, TableStyle
from reportlab.lib.utils import ImageReader

from prepare_block03 import ROOT, WORK, OUT, EXTRA, PREFIX

W, H = 720, 405
BG = '#0e172d'
CYAN = '#47d2ef'
WHITE = '#edf2fc'
MUTED = '#b1c1d6'
GREEN = '#a8e06d'
ORANGE = '#ffbe6b'
RED = '#ff8a8f'
FONT = Path('C:/Windows/Fonts')
for name, path in [('Arial', FONT/'arial.ttf'), ('Arial-Bold', FONT/'arialbd.ttf'), ('Mono',FONT/'consola.ttf')]:
    pdfmetrics.registerFont(TTFont(name, str(path)))
pdfmetrics.registerFontFamily('Arial', normal='Arial', bold='Arial-Bold', italic='Arial', boldItalic='Arial-Bold')

def read_event(variant, name):
    log = (WORK/variant/'capture.log').read_text('utf-8')
    return json.loads(re.search(r'^' + name + r' (.+)$', log, re.M).group(1))

def timeline(variant):
    return json.loads((WORK/variant/'timeline.json').read_text('utf-8'))

def timestamp(t):
    return f'{int(t)//60:02}:{int(t)%60:02}'

mix = read_event('core', 'MIX')
batch = read_event('core', 'BATCH')
result = read_event('core', 'RESULT')
mod_batch = read_event('extension', 'BATCH')
mod_result = read_event('extension', 'RESULT')
core_time = timeline('core')
ext_time = timeline('extension')
PDF = OUT/(PREFIX+'Архитектура.pdf')
c = canvas.Canvas(str(PDF), pagesize=(W,H), pageCompression=1)
c.setTitle('Chemical Lab — Блок 03. Программирование')
c.setAuthor('Chemical Lab. ТалантID 56627. НТО 56487')
c.setSubject('Центральный игровой цикл, архитектура, алгоритм, данные и расширение через JSON')
page_number = 0
layout = []

def txt(x, top, text, size=15, color=WHITE, bold=False):
    c.setFillColor(HexColor(color)); c.setFont('Arial-Bold' if bold else 'Arial', size)
    c.drawString(x, H-top-size*0.82, str(text))

def para(x, top, width, text, size=15, color=WHITE, bold=False, leading=None, limit=368):
    style = ParagraphStyle('body', fontName='Arial-Bold' if bold else 'Arial', fontSize=size,
                           leading=leading or size*1.26, textColor=HexColor(color))
    p = Paragraph(text, style)
    _, height = p.wrap(width, H)
    assert top + height <= limit + 0.1, (page_number, top, height, text)
    p.drawOn(c, x, H-top-height)
    layout.append({'page':page_number,'x':x,'top':top,'width':width,'height':height})
    return top+height

def page(title, source='', key=None):
    global page_number
    if page_number:
        c.showPage()
    page_number += 1
    c.setFillColor(HexColor(BG)); c.rect(0,0,W,H,fill=1,stroke=0)
    c.bookmarkPage(key or f'p{page_number}')
    if title:
        txt(42,31,title,21,CYAN,True)
        c.setStrokeColor(HexColor(CYAN));c.setLineWidth(2);c.line(42,H-61,98,H-61)
    txt(42,383,'Chemical Lab     /     03 Программирование     /     56627',8.5,MUTED)
    txt(648,383,f'{page_number:02}',9,MUTED)
    if source:
        txt(42,367,source,8.2,MUTED)
    if page_number>2:
        txt(638,15,'к разделам',8,MUTED)
        c.linkRect('', 'contents', (630,H-28,687,H-10), relative=0, thickness=0)

def line(x1,t1,x2,t2,color=CYAN,dash=False):
    c.setStrokeColor(HexColor(color)); c.setLineWidth(1.25)
    c.setDash(3,3) if dash else c.setDash()
    c.line(x1,H-t1,x2,H-t2);c.setDash()

def arrow(x1,t1,x2,t2,color=CYAN,via=()):
    points=[(x1,t1)]+list(via)+[(x2,t2)]
    for a,b in zip(points,points[1:]):line(*a,*b,color)
    a,b=points[-2:];angle=math.atan2(b[1]-a[1],b[0]-a[0]);d=5
    p=c.beginPath();p.moveTo(b[0],H-b[1]);p.lineTo(b[0]-d*math.cos(angle-.5),H-(b[1]-d*math.sin(angle-.5)));p.lineTo(b[0]-d*math.cos(angle+.5),H-(b[1]-d*math.sin(angle+.5)));p.close()
    c.setFillColor(HexColor(color));c.drawPath(p,fill=1,stroke=0)

def node(x,top,width,height,text,color=CYAN,rounded=False,size=13):
    c.setStrokeColor(HexColor(color));c.setLineWidth(1.1)
    if rounded:c.roundRect(x,H-top-height,width,height,10,stroke=1,fill=0)
    else:c.rect(x,H-top-height,width,height,stroke=1,fill=0)
    style=ParagraphStyle('node',fontName='Arial',fontSize=size,leading=size*1.18,textColor=HexColor(WHITE),alignment=1)
    p=Paragraph(text,style);_,h=p.wrap(width-14,H)
    assert h<=height-6,(page_number,text,h,height)
    p.drawOn(c,x+7,H-top-height/2-h/2)

def diamond(cx,top,width,height,text,size=12):
    cy=top+height/2
    p=c.beginPath();p.moveTo(cx,H-top);p.lineTo(cx+width/2,H-cy);p.lineTo(cx,H-top-height);p.lineTo(cx-width/2,H-cy);p.close()
    c.setStrokeColor(HexColor(CYAN));c.setLineWidth(1.1);c.drawPath(p,fill=0,stroke=1)
    style=ParagraphStyle('diamond',fontName='Arial',fontSize=size,leading=size*1.12,textColor=HexColor(WHITE),alignment=1)
    v=Paragraph(text,style);_,h=v.wrap(width*.62,H);v.drawOn(c,cx-width*.31,H-cy-h/2)

def table(headers, rows, widths, top=98, size=12.4):
    def cell(s,bold=False):
        st=ParagraphStyle('cell',fontName='Arial-Bold' if bold else 'Arial',fontSize=size,
                          leading=size*1.18,textColor=HexColor(CYAN if bold else WHITE))
        return Paragraph(str(s),st)
    data=[[cell(s,True) for s in headers]]+[[cell(s) for s in row] for row in rows]
    t=Table(data,colWidths=widths,hAlign='LEFT')
    t.setStyle(TableStyle([('VALIGN',(0,0),(-1,-1),'TOP'),('LEFTPADDING',(0,0),(-1,-1),7),
        ('RIGHTPADDING',(0,0),(-1,-1),8),('TOPPADDING',(0,0),(-1,-1),7),('BOTTOMPADDING',(0,0),(-1,-1),8),
        ('LINEBELOW',(0,0),(-1,0),1,HexColor(CYAN)),('LINEBELOW',(0,1),(-1,-1),.35,HexColor('#34455f'))]))
    _,height=t.wrap(sum(widths),H)
    assert top+height<362,(page_number,top,height)
    t.drawOn(c,42,H-top-height)
    return top+height

def pic(path,x,top,width,height=None,crop=None):
    im=Image.open(path).convert('RGB')
    if crop:im=im.crop(crop)
    if height is None:height=width*im.height/im.width
    assert top+height<=364,(page_number,path,top,height)
    c.drawImage(ImageReader(im),x,H-top-height,width,height,mask='auto')

def code(x,top,lines,size=12,step=16):
    c.setFillColor(HexColor(WHITE));c.setFont('Mono',size)
    for i,s in enumerate(lines.splitlines()):
        assert top+i*step<361
        c.drawString(x,H-top-i*step-size*.82,s)

def linked(label,url,x,top,width=620,size=13):
    txt(x,top,label,size,CYAN)
    c.linkURL(url,(x,H-top-size*1.4,x+width,H-top+2),relative=0,thickness=0)

# 1. Cover: title, project and engine replace the template placeholders.
page('',key='cover')
line(65,0,65,405,'#dce7f6')
c.setFillColor(HexColor(CYAN));c.rect(25,H-232,9,132,fill=1,stroke=0)
txt(115,92,'Блок программирования',30,CYAN,True)
txt(115,143,'Chemical Lab',38,CYAN,True)
txt(115,202,'Godot 4.7.2   ·   GDScript',21,WHITE,True)
txt(115,246,'ТалантID 56627     /     НТО 56487',15,MUTED)
logo=WORK/'template-1.png'
if logo.exists():pic(logo,343,286,54,54,crop=(580,475,692,592))
txt(186,349,'Национальная технологическая олимпиада',15,MUTED)
txt(318,371,'2026/2027',14,MUTED)

# 2. General information and internal navigation.
page('Общее положение',key='contents')
para(42,83,632,'<b>Игрок выполняет заказ в лаборатории:</b> выбирает дозировки, готовит смесь, управляет прибором и получает результат проверки партии.',17)
sections=[('Выбор уровня реализации',3,'level'),('Gameplay Loop и архитектура',4,'loop'),
          ('Демонстрация механики',7,'mechanic'),('Демонстрация работы механики',9,'algorithm'),
          ('Демонстрация вводных механики',13,'data'),('Демонстрация N: ошибки и расширение',16,'proof'),
          ('Видео-отчёт и GitHub',21,'video')]
for i,(title,num,key) in enumerate(sections):
    top=151+i*26
    txt(42,top,f'{num:02}   {title}',14,CYAN)
    c.linkRect('',key,(40,H-top-20,675,H-top+2),relative=0,thickness=0)

# 3. Cumulative level.
page('Выбор уровня реализации','Результаты подтверждены исходниками, тестами и записями окна Godot',key='level')
txt(42,88,'Высший уровень · до 100 баллов',24,GREEN,True)
table(['Требование','Реализация в Chemical Lab'],[
 ('Начальный','Полный цикл L1–L5, граф модулей, алгоритм с ветвлениями, схема данных.'),
 ('Средний','Ядро отделено от UI. Настройки в JSON. Контракты входов и выходов. Отказ на пустой смеси без изменения состояния.'),
 ('Высший','«Буфер-7» добавлен через products, recipes и orders_day1. Исходные и изменённые данные, инструкция, хеши и видео нового продукта.')
],[150,486],top=139,size=14)

# 4. Loop.
page('Gameplay Loop','L1–L5 совпадают с подписями в основном ролике',key='loop')
for x,y,w,h,t in [(42,102,179,57,'L1  Принять заказ<br/>offered → taken'),(270,102,179,57,'L2  Приготовить смесь<br/>запасы → колба'),
                   (498,102,179,57,'L3  Обработать смесь<br/>q1 → окно → q2'),(498,226,179,57,'L4  Отправить партию<br/>качество → оплата'),
                   (270,226,179,57,'L5  Завершить смену<br/>сводка → новый день')]:node(x,y,w,h,t)
arrow(221,130,270,130);arrow(449,130,498,130);arrow(587,159,587,226)
arrow(498,254,449,254);arrow(270,254,132,159,via=[(132,254)])
arrow(587,226,132,159,ORANGE,via=[(587,194),(132,194)])
txt(260,174,'ещё один заказ в этой смене',11,ORANGE)
para(42,306,636,'Короткий цикл завершается закрытием заказа. Смена объединяет несколько заказов, а сводка передаёт репутацию и остатки в следующий день.',15)

# 5. Real dependency graph, direct edges are shown honestly.
page('Gameplay Loop — архитектурный граф','src/autoload, src/core, src/ui; DayRunMachine и DaySummary работают с переданным DayRunner')
node(42,86,164,47,'data/*.json<br/>контент и правила')
node(249,86,199,47,'DB + DBValidate<br/>загрузка, типы, ссылки')
node(491,86,186,47,'GameState + OrderGen<br/>день, сборка cfg, сейв')
arrow(206,109,249,109);arrow(448,109,491,109)
node(249,184,199,59,'DayRunner<br/>время, заказы, запасы,<br/>колба и партии')
arrow(584,133,348,184,via=[(584,160),(348,160)])
txt(477,142,'cfg: Dictionary',11,MUTED)
node(42,185,164,58,'Mixture / OrderEvaluator<br/>состав и чистые<br/>формулы качества',GREEN,size=12)
arrow(249,213,206,213,GREEN)
node(491,185,186,58,'DayRunMachine<br/>DaySummary<br/>прогон и итог смены',GREEN,size=12)
arrow(448,213,491,213,GREEN)
node(249,291,199,50,'UI: Room и оверлеи<br/>методы ядра → отображение')
arrow(327,291,327,243);arrow(370,243,370,291)
node(42,291,164,50,'EventBus<br/>сигналы UI и HUD',ORANGE)
arrow(249,316,206,316,ORANGE)
node(491,291,186,50,'AudioBus / Settings<br/>звук и настройки',ORANGE)
arrow(448,316,491,316,ORANGE)
line(275,133,275,184,MUTED,True);txt(281,146,'данные',10,MUTED)
arrow(249,109,249,312,MUTED,via=[(230,109),(230,312)])

# 6. Contracts.
page('Gameplay Loop — ответственность модулей','Данные ядро получает параметрами; классы src/core не импортируют UI и автолоады')
table(['Модуль','Вход','Результат / ответственность'],[
 ('DB и валидаторы','Папка JSON','Словари по id, индекс рецептов, last_errors.'),
 ('GameState','DB + состояние кампании','cfg для DayRunner; перенос итогов и save.cfg между днями.'),
 ('DayRunner','cfg, id, объём, q2','Изменяет состояние дня; возвращает bool, мл или {ok, error, …}.'),
 ('Mixture','id → мл, реагенты','Объём, свободное место, точка спектра, цвет.'),
 ('OrderEvaluator','Точка, цель, R, q1, q2','Чистота спектра, окно режима, качество и проверка порога.'),
 ('UI и EventBus','Состояние и действия игрока','Вызывает ядро, показывает результат, уведомляет HUD и туториал.')
],[145,171,320],top=87,size=12.2)

# 7. What the player actually does.
page('Демонстрация механики','Основной ролик: '+timestamp(core_time['L2'])+' — смешивание; '+timestamp(core_time['L3'])+' — прибор',key='mechanic')
pic(WORK/'core/06-mixing.png',252,93,425)
para(42,92,185,'<b>L2 · Дозировки</b><br/>Игрок выбирает реагенты и объёмы. Колба и карта спектра сразу показывают новый состав.',15)
para(42,210,185,'<b>L3 · Режим</b><br/>Чем чище смесь, тем шире зелёное окно. Нужно удержать стрелку в нём во время прогона.',15)
para(252,343,425,'Запасы, объём и q1 меняются после каждого налива.',12,MUTED)

# 8. The current code includes both spectral quality and recipe fit.
page('Демонстрация механики — связь операций','src/core/mixture.gd, day_runner.gd: mix_quality(), order_eval.gd')
para(42,85,636,'<b>Смешивание определяет сложность обработки.</b> Обе операции влияют на итог партии.',18)
table(['Расчёт','Правило'],[
 ('Точка смеси','pH = Σ(pHᵢ × млᵢ) / Σмлᵢ. Реактивность считают так же.'),
 ('Чистота q1','min(спектр, точность рецепта). Спектр = clamp(1 − d / 2R). Точность: худшее относительное отклонение объёма, лучший подходящий рецепт.'),
 ('Окно прибора','Ширина = базовая ширина × (0,6 + 0,8 × q1). При q1 = 1 окно в 1,4 раза шире базового.'),
 ('Качество партии','q2 = время в окне / время прогона. Качество = round(100 × (0,7 × q1 + 0,3 × q2)).')
],[135,501],top=146,size=13)

# 9. Algorithm before and during a run.
page('Демонстрация работы механики','E0 — отказ без изменения состояния; L2/L3 — успешная ветка',key='algorithm')
node(50,84,185,39,'Действие игрока',rounded=True)
arrow(142,123,142,144)
node(50,144,185,45,'L2  Налить реагенты<br/>по выбранному рецепту')
arrow(142,189,142,209)
diamond(142,209,195,66,'Запуск разрешён?')
arrow(240,242,335,242,RED);txt(267,221,'нет',12,RED)
node(335,218,190,48,'E0  {ok:false, error}<br/>состояние сохраняется',RED)
arrow(429,218,235,103,RED,via=[(429,103)])
arrow(142,275,142,304);txt(150,283,'да',12,GREEN)
node(50,304,185,45,'L3  Смесь в прибор<br/>время списано')
node(492,92,185,68,'Проверки до изменения:<br/>время, готовая партия,<br/>идущий прогон, колба,<br/>продукт, прибор, запрет',size=12)
node(492,304,185,45,'Продолжение:<br/>контроль режима')
arrow(235,326,492,326)

# 10. Reactor failure branches and the success endpoint.
page('Демонстрация работы механики — прибор','src/core/day_run_machine.gd; src/ui/reactor.gd: FAIL_OUTSIDE_SEC = 3,0')
node(42,88,175,42,'L3  Удерживать режим<br/>во время прогона')
diamond(129,157,175,66,'Вне окна<br/>дольше 3 с?')
arrow(129,130,129,157)
node(288,168,163,49,'БРАК<br/>партия потеряна',RED)
arrow(216,190,288,190,RED);txt(244,171,'да',12,RED)
node(503,168,174,49,'Повторить смешивание<br/>заказ остаётся taken',RED)
arrow(451,190,503,190,RED)
diamond(129,269,175,66,'Прогон<br/>завершён?')
arrow(129,223,129,269);txt(138,239,'нет',12,MUTED)
arrow(42,302,42,109,via=[(24,302),(24,109)])
txt(27,239,'нет',11,MUTED)
diamond(369,267,163,70,'Следующая<br/>ступень<br/>chain?',11.5)
arrow(216,302,288,302);txt(245,282,'да',12,GREEN)
node(503,278,174,49,'L4  Партия {id, q1,<br/>q2, quality} → отправка')
arrow(451,302,503,302);txt(462,281,'нет',11,MUTED)
arrow(369,267,217,109,via=[(369,250),(478,250),(478,144),(238,144),(238,109)])
txt(365,232,'да: новая ступень',10,MUTED)

# The dispatch step has its own threshold and rejection branches.
page('Демонстрация работы механики — отправка','src/core/day_runner.gd: close_batch(); повтор через accept_order() в терминале')
node(42,88,172,41,'L4  Отправить партию',rounded=True)
diamond(128,158,172,66,'Есть партия<br/>и время?')
arrow(128,129,128,158)
node(287,166,174,49,'E0  no_batch / no_time<br/>состояние сохраняется',RED)
arrow(214,191,287,191,RED);txt(241,171,'нет',12,RED)
diamond(128,278,172,67,'Качество ≥<br/>порога заказа?')
arrow(128,224,128,278);txt(136,244,'да: −5 минут',11,GREEN)
node(287,281,174,61,'done, оплата<br/>премия при ≥95%, реп. +5<br/>batch очищается',GREEN,size=12.5)
arrow(214,311,287,311,GREEN);txt(243,290,'да',12,GREEN)
node(503,281,174,61,'L5  Ещё заказ<br/>или сводка смены',size=13)
arrow(461,311,503,311,GREEN)
node(503,166,174,62,'failed, репутация −20<br/>batch очищается<br/>заказ можно повторить',RED,size=12)
arrow(128,345,590,228,RED,via=[(128,357),(694,357),(694,242),(590,242)])
txt(472,343,'нет',11,RED)

# 11. A concrete interaction scenario with actual values.
page('Демонстрация работы механики — сценарий','src/ui/terminal.gd, mixing.gd, reactor.gd; src/core/day_runner.gd')
table(['Этап / вызов','Обмен данными','Изменение в записи'],[
 ('L1 accept_order(id)','d1_o1 → true','offered → taken. Время 08:00.'),
 ('E0 start_run(pid)','Пустая flask → flask_empty','Отклонение. Все поля снимка до/после равны.'),
 ('L2 begin_pour / pour_ml','id + запрошенные мл → фактические мл',f'Колба {mix["ml"]:.2f} мл. q1 = {mix["q1"]:.3f}. Время 08:35.'),
 ('L3 start_run / report_run','pid → окно; q2 → batch',f'q2 = {batch["q2"]:.3f}. Качество {batch["quality"]}%. Время 09:35.'),
 ('L4 close_batch()','batch → passed, reward, rep_delta',f'Заказ done. +{int(result["money"])} ₽, репутация 50 → 55. Время 09:40.'),
 ('L5 end_day()','runner → summary','Сводка: выполнен 1 заказ. Следующий день собирает GameState.')
],[151,215,270],top=86,size=12.1)

# 12. Data model and the distinction between content and runtime state.
page('Демонстрация вводных механики','id и product_id — ссылки; данные JSON остаются отдельно от состояния смены',key='data')
node(42,89,177,64,'Reagent<br/>id, pH, reactivity,<br/>stock_ml, color',size=13)
node(273,89,177,64,'Recipe<br/>product_id, variant,<br/>steps[{reagent, ml}]',size=13)
node(503,89,174,64,'Product<br/>id, target, radius,<br/>vessel, окна',size=13)
arrow(273,120,219,120);txt(224,95,'reagent',9,MUTED)
arrow(450,120,503,120);txt(455,95,'product_id',9,MUTED)
node(503,212,174,67,'Order<br/>id, product_id, qty,<br/>min_quality, reward,<br/>forbid_reagent?',size=12.3)
arrow(590,212,590,153);txt(599,175,'product_id',10,MUTED)
para(42,200,407,'<b>Состояние DayRunner</b><br/>stocks[id] → остаток, flask.contents[id] → мл.<br/>pending_run → ступень, q1, окно, секунды.<br/>batch → product_id, q1, q2, quality.<br/>orders → status и quality, minute, money, reputation.',14)
para(42,321,635,'cfg соединяет контент и стартовое состояние. Заказы и запасы копируются в runner; изменения партии не переписывают JSON.',14,MUTED)

# 13. Structure plus a filled example.
page('Демонстрация вводных механики — JSON','Заполненный пример Product; полные записи и файлы приложены в данных до/после')
code(42,89,'''{
  "id": "p_buffer7",
  "name": "Буфер-7",
  "vessel": "microreactor", "chain": [],
  "target_ph": 7.0, "target_reactivity": 0.0,
  "radius": 1.6, "min_quality": 60,
  "temp_window": [45, 70],
  "pressure_window": null
}''',12,20)
para(42,306,636,'Строки id уникальны. pH: 0–14, реактивность: −100…100, radius: 0,1–10. Окно [lo, hi] требует hi &gt; lo. Для microreactor обязательно temp_window.',14,MUTED)

# 14. Settings and injection.
page('Демонстрация вводных механики — настройка','Формулы работают с параметрами из rules; текст и числовые параметры контента лежат в data/')
table(['Место','Что настраивается'],[
 ('data/rules.json','Смена 480–1080 минут, колба 100 мл, дрожь 0,8 мл, прогон 8 секунд. Налив 10 мин, реактор 60, отправка 5.'),
 ('quality / window в rules','Вес q1 = 0,7, q2 = 0,3; множители окна 0,6 и 0,8. Премия: порог 95%, доля 0,25.'),
 ('data/products.json','Цель смеси, допуск, тип прибора, ступени цепочки, базовые окна.'),
 ('data/recipes.json','Состав и объёмы. Сумма порций рецепта ≤100 мл.'),
 ('data/orders_day*.json','Клиент, продукт, количество, порог качества, оплата и запрет реагента.'),
 ('GameState.build_runner()','Передаёт cfg в setup(). Тесты подают собственный cfg без игровых сцен.')
],[188,448],top=88,size=12.4)

# 15. Boundary evidence.
page('Демонстрация N — граничный набор','Основной ролик '+timestamp(core_time['E0'])+'–'+timestamp(core_time['book'])+'; отдельный MP4 и ГраничныйНабор.json',key='proof')
pic(WORK/'core/04-empty-rejected.png',289,92,388)
para(42,88,226,'<b>Вход</b><br/>product_id = p_luminal3<br/>flask.contents = {}<br/>заказ = taken',15)
para(42,183,226,'<b>Реакция</b><br/>UI: «Прибор пуст: сначала подготовьте смесь на столе».<br/>Ядро: {ok:false,<br/>error:"flask_empty"}.',14)
para(289,322,388,'Равны время 08:00, запасы, колба, заказы, batch, pending_run, деньги и репутация. Затем тот же заказ выполнен.',13,MUTED)

# 16. Existing tests were actually rerun, not historical counts from README.
page('Демонстрация N — проверка устойчивости','Реальные журналы запуска 28.11.2026 приложены; оба процесса завершились с кодом 0')
table(['Проверка','Количество','Что подтверждает'],[
 ('test_data',36,'Валидность контента и ссылок.'),
 ('test_mixture',59,'Рецепты, лимиты объёма, NaN и некорректный ввод.'),
 ('test_evaluator',26,'Границы качества, окон и влияния апгрейдов.'),
 ('test_day',117,'Полный цикл, брак, запреты, цепочка и итог.'),
 ('test_robustness',10,'Битый JSON и ссылки: журнал ошибок, валидные данные доступны.'),
 ('test_extension',10,'Загрузка нового контента без изменения ядра.'),
 ('UI smoke',92,'Построение UI, действия и полный игровой цикл.')
],[167,90,379],top=84,size=11.8)
para(42,334,636,'Итого: 258 проверок ядра + 92 UI. ERROR в журнале robustness ожидаемы: тест специально передаёт повреждённые данные.',12.3,MUTED)

# 17. Extension data and proof.
page('Демонстрация N — расширение через данные','Сравнение всех файлов src/ и scenes/ по SHA-256 приложено: оба варианта равны исходникам')
txt(42,89,'Новый продукт «Буфер-7»',24,GREEN,True)
table(['Файл','Было','Стало'],[
 ('products.json','6 продуктов','7: добавлен p_buffer7 типа microreactor.'),
 ('recipes.json','7 рецептов','8: 50 мл r_neitrozin, variant = main.'),
 ('orders_day1.json','1 заказ','2: добавлен d1_buffer7, порог 60%, оплата 180 ₽.')
],[188,126,322],top=142,size=13.5)
para(42,310,636,'Загрузчик индексирует id. Обычные Terminal, Mixing и Reactor показывают новые записи и используют те же методы ядра.',15)

# 18. New element visible in the actual game.
page('Демонстрация N — новый элемент в игре','Дополнительный ролик: '+timestamp(ext_time['L1'])+' — заявка; '+timestamp(ext_time['L4'])+' — результат')
pic(WORK/'extension/02-orders.png',42,87,636,166,crop=(185,204,1095,441))
pic(WORK/'extension/09-receipt.png',42,267,636,70,crop=(190,102,1090,201))
para(42,345,636,f'«Буфер-7»: качество {mod_batch["quality"]}%, выплата {int(mod_result["money"])} ₽ = 180 + премия 25%.',13,GREEN)

# 19. Reproducible instructions plus actual constraints.
page('Демонстрация N — инструкция добавления','Полные данные до/после и diff приложены; изменение типа механики потребует кода')
steps=[
 ('1','Скопировать проект в отдельную папку, сохранив исходный вариант.'),
 ('2','Скопировать из «ДанныеПосле» три JSON в data/, удалив префикс Chemical Lab_56627_ из их имён. Исходные записи уже сохранены внутри.'),
 ('3','Запустить Godot 4.7.2 и новую смену. В терминале принять «Буфер-7». На столе выбрать эту цель и налить 50 мл Нейтрозина.'),
 ('4','Открыть микрореактор, выбрать запуск, выставить режим под зелёным окном и включить прибор. После обработки отправить партию.'),
 ('5','Для отката вернуть три файла из «ДанныеДо». В итоговой сводке исходный непринятый заказ даёт −5 репутации по общим правилам.')]
top=86
for n,s in steps:
    txt(42,top,n,20,CYAN,True)
    top=para(75,top,602,s,14.4)+14

# 20. Local video delivery was requested, not publication to a third-party host.
page('ВИДЕО-ОТЧЕТ О РАБОТЕ МЕХАНИКИ','Игровые исходники записи: commit 724a17c; актуальная версия и материалы — в ветке main',key='video')
linked('GitHub: dobr2011/chemical-lab', 'https://github.com/dobr2011/chemical-lab',42,86)
linked('Основной MP4: открыть локальный файл',quote(PREFIX+'ОсновнойИгровойЦикл.mp4'),42,114)
txt(42,142,'53,33 с · 1280 × 800 · 24 кадра/с · H.264 + AAC',14,WHITE)
for i,(key,label) in enumerate([('L1','Принять заказ'),('E0','Отказ на пустой смеси'),
                                ('L2','Смешивание'),('L3','Обработка'),
                                ('L4','Отправка и награда'),('L5','Сводка смены')]):
    txt(42,184+i*25,timestamp(core_time[key]),14,CYAN)
    txt(112,184+i*25,key+'   '+label,14,WHITE)
para(42,334,636,'Дополнительно: расширение через данные, 37,58 с. Доступ аккаунтов организаторов к репозиторию требуется подтвердить.',11.7,MUTED)

c.save()
(WORK/'pdf-layout.json').write_text(json.dumps({'pages':page_number,'paragraphs':layout},ensure_ascii=False,indent=2),encoding='utf-8')
assert page_number==21
print(PDF)
print('Pages:',page_number)
