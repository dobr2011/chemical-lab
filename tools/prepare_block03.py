"""Prepare isolated block-03 evidence without touching gameplay or save data."""
from pathlib import Path
import difflib
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
import uuid

ROOT = Path(__file__).resolve().parents[1]
WORK = Path(os.environ.get('BLOCK03_WORK', str(ROOT / 'dist' / 'block03-work')))
OUT = Path(os.environ.get('BLOCK03_OUT', str(ROOT / '03_Программирование')))
PREFIX = 'Chemical Lab_56627_'
EXTRA = OUT / (PREFIX + 'ДополнительныеДемонстрации')
GODOT = Path(os.environ.get('BLOCK03_GODOT', str(Path.home() / 'AppData/Local/Programs/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe')))

def dump(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

def hashes(stage):
    return {p.relative_to(stage).as_posix(): hashlib.sha256(p.read_bytes()).hexdigest()
            for folder in ('src', 'scenes') for p in sorted((stage / folder).rglob('*')) if p.is_file()}

def prepare():
    WORK.mkdir(parents=True, exist_ok=True)
    EXTRA.mkdir(parents=True, exist_ok=True)
    (OUT / '.gdignore').touch()
    files = ['products.json', 'recipes.json', 'orders_day1.json']
    base = {n: json.loads((ROOT / 'data' / n).read_text(encoding='utf-8')) for n in files}
    changed = json.loads(json.dumps(base))
    changed['products.json'].append({
        'id': 'p_buffer7', 'name': 'Буфер-7', 'vessel': 'microreactor', 'chain': [],
        'target_ph': 7.0, 'target_reactivity': 0.0, 'radius': 1.6, 'min_quality': 60,
        'temp_window': [45, 70], 'pressure_window': None,
        'client_hint': 'Новый продукт из JSON. Нейтральный состав для калибровки.'})
    changed['recipes.json'].append({
        'product_id': 'p_buffer7', 'variant': 'main',
        'steps': [{'reagent': 'r_neitrozin', 'ml': 50}],
        'mark_note': 'Новый продукт: 50 мл Нейтрозина. Режим 45–70 °C.'})
    changed['orders_day1.json']['orders'].append({
        'id': 'd1_buffer7', 'client': 'АНО «Наука Впрок»', 'product_id': 'p_buffer7',
        'qty': 1, 'min_quality': 60, 'reward': 180})
    diffs = []
    for name in files:
        # Original bytes are preserved, so the diff shows only additions.
        src = EXTRA / (PREFIX + 'ДанныеДо') / (PREFIX + name)
        src.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROOT / 'data' / name, src)
        dst = EXTRA / (PREFIX + 'ДанныеПосле') / (PREFIX + name)
        dump(dst, changed[name])
        diffs.extend(difflib.unified_diff(src.read_text('utf-8').splitlines(True),
                                        dst.read_text('utf-8').splitlines(True),
                                        fromfile='before/data/' + name, tofile='after/data/' + name))
    (EXTRA / (PREFIX + 'Изменения.diff')).write_text(''.join(diffs), encoding='utf-8')
    stages = {}
    for variant in ('core', 'extension'):
        stage = Path(tempfile.mkdtemp(prefix='chemical-lab-qa-block03-' + variant + '-'))
        for name in ('assets', 'data', 'src', 'scenes', 'tests', 'tools'):
            shutil.copytree(ROOT / name, stage / name)
        shutil.copy2(ROOT / 'project.godot', stage / 'project.godot')
        shutil.copy2(ROOT / 'icon.svg', stage / 'icon.svg')
        tag = 'chemical-lab-qa-block03-' + variant + '-' + uuid.uuid4().hex
        (stage / 'override.cfg').write_text('[application]\nconfig/name="' + tag + '"\n', encoding='utf-8')
        if variant == 'extension':
            for name in files:
                shutil.copy2(EXTRA / (PREFIX + 'ДанныеПосле') / (PREFIX + name), stage / 'data' / name)
        stages[variant] = str(stage)
    source = hashes(ROOT)
    proof = {'source_commit': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
             'algorithm': 'SHA-256', 'scope': 'All files in src/ and scenes/',
             'core_equals_source': hashes(Path(stages['core'])) == source,
             'extension_equals_source': hashes(Path(stages['extension'])) == source,
             'source_files': source,
             'data_counts': {'before': {'products': len(base['products.json']), 'recipes': len(base['recipes.json']),
                                        'day1_orders': len(base['orders_day1.json']['orders'])},
                             'after': {'products': len(changed['products.json']), 'recipes': len(changed['recipes.json']),
                                       'day1_orders': len(changed['orders_day1.json']['orders'])}}}
    dump(EXTRA / (PREFIX + 'НеизменностьКода.json'), proof)
    dump(WORK / 'stages.json', stages)
    print(json.dumps(stages, ensure_ascii=False))

def run(variant, action):
    stage = Path(json.loads((WORK / 'stages.json').read_text('utf-8'))[variant])
    env = os.environ.copy()
    media = WORK / variant
    media.mkdir(exist_ok=True)
    env.update(CHEM_LAB_MEDIA=str(media), CHEM_LAB_DEMO=variant)
    args = [str(GODOT), '--path', str(stage)]
    if action == 'import':
        args += ['--headless', '--editor', '--import']
    elif action == 'tests':
        args += ['--headless', '-s', 'res://tests/run_tests.gd']
    elif action == 'smoke':
        args += ['--headless', 'res://scenes/smoke.tscn']
    elif action in ('capture', 'dry'):
        args += ['--resolution', '1280x720', '--fixed-fps', '24', '--disable-vsync', '--quit-after', '4300']
        if action == 'capture':
            args += ['--write-movie', str(media / 'capture.avi')]
        args += ['res://tools/block03_capture.tscn']
    else:
        raise ValueError(action)
    result = subprocess.run(args, cwd=stage, env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, encoding='utf-8', errors='replace')
    (media / (action + '.log')).write_text(result.stdout, encoding='utf-8')
    print(result.stdout[-10000:])
    print('EXIT', result.returncode)
    return result.returncode

if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    if len(sys.argv) == 1:
        prepare()
    else:
        sys.exit(run(*sys.argv[1:]))
