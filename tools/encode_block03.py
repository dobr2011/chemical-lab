"""Encode actual Godot captures and attach stage labels below the full UI."""
from pathlib import Path
import json
import os
import re
import subprocess
import sys

from prepare_block03 import ROOT, WORK, OUT, EXTRA, PREFIX

FFMPEG = Path(os.environ.get('BLOCK03_FFMPEG', str(Path.home() / 'AppData/Local/Temp/chemical-lab-media-tools/imageio_ffmpeg/binaries/ffmpeg-win-x86_64-v9.0.2.exe')))
FPS = 24

def stamp(t):
    return f'{int(t)//60:02}:{int(t)%60:02}'

def ass_stamp(t):
    cs = round(t * 100)
    return f'{cs//360000}:{cs//6000%60:02}:{cs//100%60:02}.{cs%100:02}'

def encode(variant):
    media = WORK / variant
    log = (media / 'capture.log').read_text('utf-8')
    assert 'BLOCK03 OK ' + variant in log and not re.search(r'^(?:SCRIPT )?ERROR:', log, re.M), 'Capture must pass before encoding'
    marks = {m.group(1): int(m.group(2)) / FPS for m in re.finditer(r'^FRAME (\w+) (\d+)', log, re.M)}
    labels = {
        'intro': 'Chemical Lab. Центральный игровой цикл. Запись настоящего окна Godot 4.7.2',
        'L1': 'L1 / ЗАКАЗ     Терминал: принять заявку. Статус offered становится taken',
        'E0': 'E0 / ПРОВЕРКА     Пустая смесь: отказ. Время, запасы и заказ не меняются',
        'book': 'СПРАВОЧНИК     Изучение управления приборами стоит 5 игровых минут',
        'L2': 'L2 / СМЕШИВАНИЕ     Бутыли и дозировки меняют состав колбы и чистоту q1',
        'L3': 'L3 / ПРИБОР     q1 задаёт зелёное окно. Удержание режима определяет q2',
        'L4': 'L4 / ОТПРАВКА     Качество партии, закрытие заказа, оплата и репутация',
        'L5': 'L5 / ИТОГ     Сводка смены показывает результат полного цикла',
    }
    if variant == 'extension':
        labels['intro'] = 'РАСШИРЕНИЕ ЧЕРЕЗ JSON     Новый продукт «Буфер-7». Игровой код не менялся'
        labels['L1'] = 'L1 / НОВЫЙ ЗАКАЗ     «Буфер-7» появился в терминале после правки трёх JSON'
        labels['L2'] = 'L2 / НОВЫЙ РЕЦЕПТ     50 мл Нейтрозина. Обычный интерфейс смешивания'
        labels['L5'] = 'L5 / ИТОГ     Новый продукт прошёл полный цикл. Исходный заказ также сохранён'
    header = '''[Script Info]
ScriptType: v4.00+
PlayResX: 1280
PlayResY: 800
WrapStyle: 0

[V4+ Styles]
Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding
Style: Default,Arial,23,&H00FFFFFF,&H00FFFFFF,&H00000000,&H00000000,0,0,0,0,100,100,0,0,1,1,0,2,24,24,20,1

[Events]
Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text
'''
    events = []
    ordered = list(marks.items())
    for (name, start), (_, end) in zip(ordered, ordered[1:]):
        if name in labels:
            events.append(f'Dialogue: 0,{ass_stamp(start)},{ass_stamp(end)},Default,,0,0,0,,{labels[name]}')
    (media / 'captions.ass').write_text(header + '\n'.join(events) + '\n', encoding='utf-8-sig')
    dst = (OUT / (PREFIX + 'ОсновнойИгровойЦикл.mp4') if variant == 'core'
           else EXTRA / (PREFIX + 'РасширениеЧерезДанные.mp4'))
    cmd = [str(FFMPEG), '-y', '-hide_banner', '-loglevel', 'error', '-i', 'capture.avi',
           '-t', str(marks['end']), '-vf', 'pad=1280:800:0:0:black,ass=captions.ass',
           '-c:v', 'libx264', '-preset', 'fast', '-crf', '18', '-pix_fmt', 'yuv420p',
           '-c:a', 'aac', '-b:a', '128k', '-movflags', '+faststart', str(dst)]
    subprocess.run(cmd, cwd=media, check=True)
    # Decode every frame as a corruption check, then read actual media metadata.
    subprocess.run([str(FFMPEG), '-v', 'error', '-xerror', '-i', str(dst), '-f', 'null', '-'], check=True, stdout=subprocess.DEVNULL)
    probe = subprocess.run([str(FFMPEG), '-hide_banner', '-i', str(dst)], capture_output=True, text=True, encoding='utf-8', errors='replace').stderr
    assert '1280x800' in probe and marks['end'] <= 180
    (media / 'metadata.txt').write_text(probe, encoding='utf-8')
    (EXTRA / (PREFIX + ('ОсновнаяЗапись.log' if variant == 'core' else 'Расширение.log'))).write_text(log, encoding='utf-8')
    (media / 'timeline.json').write_text(json.dumps(marks, indent=2), encoding='utf-8')
    timeline = '\n'.join(f'{stamp(t)}  {name}: {labels.get(name,"конец")}' for name, t in marks.items())
    (EXTRA / (PREFIX + ('ТаймкодыОсновногоРолика.txt' if variant == 'core' else 'ТаймкодыРасширения.txt'))).write_text(timeline + '\n', encoding='utf-8-sig')
    if variant == 'core':
        before = json.loads(re.search(r'^BOUNDARY_BEFORE (.+)', log, re.M).group(1))
        after = json.loads(re.search(r'^BOUNDARY_AFTER (.+)', log, re.M).group(1))
        assert before == after
        (EXTRA / (PREFIX + 'ГраничныйНабор.json')).write_text(json.dumps({
            'input': {'method': 'start_run', 'product_id': 'p_luminal3', 'flask': {}},
            'output': {'ok': False, 'error': 'flask_empty'},
            'before': before, 'after': after, 'equal': before == after
        }, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
        boundary = EXTRA / (PREFIX + 'ПроверкаГраниц.mp4')
        subprocess.run([str(FFMPEG), '-y', '-v', 'error', '-ss', str(marks['E0']), '-i', str(dst),
                        '-t', str(marks['book'] - marks['E0']), '-c:v', 'libx264', '-crf', '18',
                        '-c:a', 'aac', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(boundary)], check=True)
    print(dst, marks['end'], 'seconds')
    print(timeline)

if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    for variant in sys.argv[1:] or ['core', 'extension']:
        encode(variant)
