#!/usr/bin/env python3
"""Brings Terrain up to date with the newest release of the router and maps it is made from (GPL-3.0-or-later).

  python3 update.py             look for a new release or a change in api/; if there is one, fetch, convert, check
  python3 update.py --look      only say whether there is a new release or a change in api/
  python3 update.py --force     convert the newest release again even when Terrain already has it
  python3 update.py --minor     with one of the others: a new minor version, for changes that addons calling Terrain must follow
  python3 update.py --install   the same as the first, then copy Terrain into the game (the game must be closed)

The Terrain folder itself (api/Terrain.lua) is ours; the other three are converted: only global names, folder names and
.toc files are changed. When anything looks different from what this script knows
(new folders, unknown names, a walk that is no longer found) it stops and the Terrain folders stay as they were.
"""
from concurrent.futures import ThreadPoolExecutor
import datetime, hashlib, json, os, re, shutil, subprocess, sys, tempfile, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
AO = os.path.abspath(os.path.join(HERE, '../../../_forever_/Interface/AddOns'))
REPO, STATE = 'Polestar-Guides/polestar', os.path.join(HERE, 'version.json')
SITE, TODAY = 'https://github.com/' + REPO, datetime.date.today().isoformat()
FOLDERS = [('Polestar_Nav', 'Terrain_Core', 'Router', '길 찾기'),
           ('Polestar_Nav_EK', 'Terrain_EK', 'Eastern Kingdoms', '동부 왕국'),
           ('Polestar_Nav_Kalimdor', 'Terrain_Kalimdor', 'Kalimdor', '칼림도어')]
OURS = ['Terrain'] + [f[1] for f in FOLDERS]
NAMES = {b'PolestarPathData': b'TerrainPathData', b'PolestarNavChokepoints': b'TerrainNavChokepoints',
         b'Polestar_NavEngine': b'Terrain_NavEngine', b'Polestar_NavBackend': b'Terrain_NavBackend',
         b'Polestar_NavCosts': b'Terrain_NavCosts',
         b'"Polestar_Nav/PathJobs"': b'"Terrain/PathJobs"',
         b'"Polestar_Nav_EK"': b'"Terrain_EK"', b'"Polestar_Nav_Kalimdor"': b'"Terrain_Kalimdor"'}
FIND = re.compile(b'|'.join(re.escape(k) + (b'' if k.endswith(b'"') else rb'\b') for k in NAMES))
HOST = re.compile(rb'^([^\n-]*(?:-(?!-)[^\n-]*)*?)\bPolestar\b(?=\.| and\b|$)', re.M)  # the original addon itself, outside comments
LEFT = re.compile(rb'\bPolestar\b|\bPolestar_\w+|\bPolestar[A-Z]\w*')
INSIDE = ['WayOut.lua', 'Water.lua', 'Height.lua']  # ours, but they read the router's maps, so they live in Terrain_Core
MOST = 0.15  # a walk whose length changed by more than this share is worth a look
NOTICE = ('-- Modified for Terrain on {}: global and folder names changed, nothing else. From Polestar {} ({}).\n'
          '-- GPL-3.0-or-later. See LICENSE and CREDITS.md.\n')
CREDIT = '''# Where Terrain comes from

Terrain is a modified copy of the walking router and walking maps of **Polestar {source}** ({site},
folders `Polestar_Nav`, `Polestar_Nav_EK` and `Polestar_Nav_Kalimdor`), made on {day}.
It is not made or endorsed by the Polestar authors.

New: the `Terrain` folder (Terrain.lua), the functions other addons call, and `WayOut.lua`, `Water.lua`, `Height.lua` and `Heights.lua` in `Terrain_Core`.
Its functions follow a path, lead a player, pick the nearest of many places and share one search between addons; the original leaves that to its caller.
Changed: the global names, the folder names, the .toc files and this note. Left out: PACK.json. The code and the maps are otherwise as they
were released. `update.py` in Terrain's source does the whole conversion.

## Thank you

- **The Polestar authors**, Copyright (c) 2026, for the router, the way the maps are made, and for giving all of it away as free software.
- **Cillian Berragan**, Copyright (C) 2026, whose Shortest Path Forever (https://github.com/cjber/shortest-path-forever) the router started from.
- **Joey (Sefu)**, Copyright (C) 2026, for the 3D meshes of Swiftpath (https://github.com/Sefurio/swiftpath-opensource) that the maps here are made from.
- **Leffe**, whose navigation maps Polestar walked on before the 3D ones. His map files are not part of Terrain.
- **CMaNGOS** (https://github.com/cmangos/classic-db, GPL-3.0), for the heights creatures and objects stand at (`Heights.lua`). They come by way of Polestar's Codex, which adds those of the places new in Forever.
- **Mikko Mononen**, for Recast and Detour, the kind of mesh the maps use.

Terrain is under the GNU General Public License, version 3 (`LICENSE`). The original credits follow.

---

'''


def stop(why): sys.exit(f'멈췄습니다: {why}\nTerrain 은 그대로입니다.')
def field(text, name):
    m = re.search(rf'^## {name}: *(.+?)\s*$', text, re.M)
    return m.group(1) if m else stop(f'.toc 에 {name} 이 없습니다.')
def number(v): return tuple(int(n) for n in re.findall(r'\d+', v))


def newest():
    r = subprocess.run(['gh', 'release', 'list', '-R', REPO, '-L', '40', '--exclude-drafts', '--exclude-pre-releases', '--json', 'tagName'], capture_output=True, text=True)
    if r.returncode: stop('깃허브를 읽지 못했습니다. ' + r.stderr.strip())
    tags = [t['tagName'] for t in json.loads(r.stdout) if re.fullmatch(r'v\d+(\.\d+)+', t['tagName'])]
    return max(tags, key=number) if tags else stop('정식 버전을 찾지 못했습니다.')


def fetch(tag, to):
    r = subprocess.run(['gh', 'release', 'view', tag, '-R', REPO, '--json', 'assets'], capture_output=True, text=True, check=True)
    name = f'Polestar-{tag[1:]}.zip'
    asset = next((a for a in json.loads(r.stdout)['assets'] if a['name'] == name), None)
    if not asset: stop(f'{tag} 에 {name} 이 없습니다.')
    print(f'받는 중: {name} {asset["size"] / 1e6:.0f}MB')
    subprocess.run(['gh', 'release', 'download', tag, '-R', REPO, '-p', name, '-D', to], check=True)
    path = os.path.join(to, name)
    if not asset.get('digest') or 'sha256:' + hashlib.sha256(open(path, 'rb').read()).hexdigest() != asset['digest']: stop('받은 파일이 깃허브에 적힌 것과 다릅니다.')
    out = os.path.join(to, 'src')
    with zipfile.ZipFile(path) as z:
        nav = [n for n in z.namelist() if re.match(r'Polestar_Nav\w*/', n)]
        found = {n.split('/')[0] for n in nav}
        if found != {f[0] for f in FOLDERS}: stop(f'길 찾기 폴더 구성이 바뀌었습니다: {sorted(found)}')
        z.extractall(out, nav + [n for n in z.namelist() if re.fullmatch(r'Polestar_Codex/(Npcs\d+|Objects\d+|Meta)\.lua|Polestar/Nav/TravelData\.lua', n)])
    return out


def toc(interface, new, title, ko, version, files):
    main = new == 'Terrain'
    head = [f'## Interface: {interface}', '## Title: Terrain' + (' - Route Engine' if main else f' - {title}'), '## Title-koKR: 지형 엔진' + ('' if main else f' - {ko}'),
            '## Category: Jogak', '## Category-koKR: 조각',
            '## Notes: ' + (title if main else 'Part of Terrain. Loads only when a path is needed.'),
            '## Notes-koKR: ' + (ko if main else '지형 엔진의 일부예요. 길을 찾을 때만 불러와요.'),
            '## Author: heronoah2nd (original authors: CREDITS.md)', f'## Version: {version}']
    # 하위 폴더에도 그림이 없으면 애드온 목록에 물음표가 뜬다
    head += ['## IconTexture: Interface\\AddOns\\Terrain\\icon']
    if not main: head += ['## Group: Terrain', '## LoadOnDemand: 1', '## Dependencies: ' + ('Terrain' if new == 'Terrain_Core' else 'Terrain_Core')]
    return '\n'.join(head + ['## X-License: GPL-3.0-or-later', ''] + files) + '\n'


def spawns(src):
    # 폴스타 Codex 에서 NPC·물건이 서 있는 높이. 자리(x, y)는 QuestieDB 에서 온 것이라 담지 않는다. 시험할 때만 본다
    where = os.path.join(src, 'Polestar_Codex')
    meta = open(os.path.join(where, 'Meta.lua'), encoding='utf-8').read()
    if not re.search(r'GPL-3\.0; spawn heights \(z\) only[^\n]*\n\s*name = "CMaNGOS classic-db: creature and gameobject spawn heights"', meta): stop('높이 자료의 라이선스 글이 바뀌었습니다.')
    zones = {int(z): [float(v) for v in r] for z, *r in re.findall(r'\[(\d+)\] = \{ name = "[^"]*", c = (\d+), top = ([-\d.]+), bottom = ([-\d.]+), left = ([-\d.]+), right = ([-\d.]+) \}', open(os.path.join(src, 'Polestar/Nav/TravelData.lua'), encoding='utf-8').read())}
    if len(zones) < 40: stop('지역 지도의 자리를 읽지 못했습니다.')
    for name in sorted(n for n in os.listdir(where) if re.fullmatch(r'(Npcs|Objects)\d+\.lua', n)):
        text = open(os.path.join(where, name), encoding='utf-8').read()
        kind = re.search(r'C\.Register\("(npc|object)"', text)
        for row in text.split('\\n') if kind else ():
            ident, _, rest = row.partition('\\t')
            fields = rest.split('\\t')[-1].split('"')[0].split(';')
            z = next((i for i, f in enumerate(fields) if re.fullmatch(r'z[-\d.,]*', f)), None)
            if not ident.isdigit() or z is None: continue
            heights, at = fields[z][1:].split(','), 0
            for group in fields[7 if kind.group(1) == 'npc' else 2:z]:
                zone, _, *spots = group.split(',') if group.count(',') > 1 else ('', '')
                for a, b in zip(spots[::2], spots[1::2]):
                    h = heights[at] if at < len(heights) else ''
                    at += 1
                    if h and zone.isdigit() and int(zone) in zones:
                        c, top, bottom, left, right = zones[int(zone)]
                        yield kind.group(1), int(ident), int(c), top + (bottom - top) * float(b) / 1000, left + (right - left) * float(a) / 1000, float(h)


def heights(src, source):
    known = {}
    for kind, ident, c, _, _, z in spawns(src): known.setdefault(kind, {}).setdefault((ident, c), set()).add(z)
    text = ('-- Heights at which creatures and objects stand, made for Terrain on {} by update.py. GPL-3.0-or-later (LICENSE, CREDITS.md).\n'
            '-- From the Codex of Polestar {}, which took them from CMaNGOS classic-db (https://github.com/cmangos/classic-db, GPL-3.0) and, for the\n-- places new in Forever, from the sources in its Meta.lua. One line each: id@continent:heights\n'
            'local _, ns = ...\nns.Heights = {{}}\n').format(TODAY, source)
    for kind in ('npc', 'object'):
        if len(known.get(kind, ())) < 500: stop(f'{kind} 높이 자료를 읽지 못했습니다.')
        rows = []
        for (ident, c), all_z in sorted(known[kind].items()):
            apart = []
            for z in sorted(all_z):
                if not apart or z - apart[-1] > 1.5: apart.append(z)
            rows.append(f'{ident}@{c}:' + ','.join(f'{z:g}' for z in apart))
        text += f'ns.Heights.{kind} = [[\n\n' + '\n'.join(rows) + '\n]]\n'
    return text


def build(src, dst, source, version):
    nav = os.path.join(src, 'Polestar_Nav')
    licence = open(os.path.join(nav, 'LICENSE'), encoding='utf-8').read()
    if 'GNU GENERAL PUBLIC LICENSE' not in licence: stop('라이선스 글이 바뀌었습니다.')
    credit = CREDIT.format(source=source, site=SITE, day=TODAY) + open(os.path.join(nav, 'CREDITS.md'), encoding='utf-8').read()
    odd = set()
    for old, new, title, ko in FOLDERS:
        for root, _, files in os.walk(os.path.join(src, old)):
            out = os.path.join(dst, new, os.path.relpath(root, os.path.join(src, old)))
            os.makedirs(out, exist_ok=True)
            for name in files:
                if name.endswith('.toc') or name in ('CREDITS.md', 'LICENSE', 'PACK.json'): continue
                data = open(os.path.join(root, name), 'rb').read()
                if name.endswith('.lua'):
                    data, n = FIND.subn(lambda m: NAMES[m.group(0)], data)
                    while True:  # Terrain has no .Nav, so these questions to the original addon come out empty
                        data, more = HOST.subn(lambda m: m.group(1) + b'Terrain', data)
                        n += more
                        if not more: break
                    for line in data.split(b'\n'):
                        code = line.split(b'--')[0]
                        if len(line) < 2000: odd.update(LEFT.findall(code))
                    if n: data = NOTICE.format(TODAY, source, SITE).encode() + data
                open(os.path.join(out, name), 'wb').write(data)
        text = open(os.path.join(src, old, old + '.toc'), encoding='utf-8-sig').read().replace('\r\n', '\n')
        if 'GPL-3.0' not in field(text, 'X-License'): stop('라이선스가 바뀌었습니다.')
        interface = field(text, 'Interface')
        files = [l for l in text.split('\n') if l.strip() and not l.startswith('#')]
        if new == 'Terrain_Core': files += ['Heights.lua'] + INSIDE
        for name, body in (('LICENSE', licence), ('CREDITS.md', credit), (new + '.toc', toc(interface, new, title, ko, version, files))):
            open(os.path.join(dst, new, name), 'w', encoding='utf-8').write(body)
    # 라우터의 지도를 직접 읽어야 해서 우리 파일이지만 이 폴더에 넣는다
    for name in INSIDE: shutil.copy(os.path.join(HERE, 'api', name), os.path.join(dst, 'Terrain_Core'))
    open(os.path.join(dst, 'Terrain_Core', 'Heights.lua'), 'w', encoding='utf-8').write(heights(src, source))
    face = os.path.join(dst, 'Terrain')
    os.makedirs(face)
    for name in ('Terrain.lua', 'icon.tga'): shutil.copy(os.path.join(HERE, 'api', name), face)
    notes = 'Finds paths you can really walk. Other addons use it; it shows nothing by itself.', '걸어갈 수 있는 길을 찾아 줘요. 다른 애드온이 쓰는 애드온이라 혼자서는 아무것도 안 보여요.'
    for name, body in (('LICENSE', licence), ('CREDITS.md', credit), ('Terrain.toc', toc(interface, 'Terrain', *notes, version, ['Terrain.lua']))):
        open(os.path.join(face, name), 'w', encoding='utf-8').write(body)
    if odd: stop(f'모르는 이름이 생겼습니다: {sorted(o.decode() for o in odd)}')


def walks(tmp, root, main):
    box = tempfile.mkdtemp(dir=tmp)
    shutil.copy(os.path.join(HERE, 'check/inflate.py'), box)
    r = subprocess.run(['lua', os.path.join(HERE, 'check/walks.lua'), box, root, main], capture_output=True, text=True, timeout=300)
    if r.returncode: stop('길 찾기 시험이 돌지 않습니다.\n' + r.stderr[-600:])
    return {n: (l, f) for n, l, f in (x.split('\t') for x in r.stdout.strip().split('\n'))}


def face_mark(): return hashlib.sha256(b''.join(open(os.path.join(HERE, 'api', n), 'rb').read() for n in ('Terrain.lua', 'icon.tga', *INSIDE))).hexdigest()[:12]


def code(root):
    # 길을 찾는 코드와 우리 함수. 지도 자료와, 판마다 바뀌는 머리글은 뺀다
    out = {}
    for new in ('Terrain', 'Terrain_Core'):
        for at, _, files in os.walk(os.path.join(root, new)):
            for name in files:
                if not name.endswith('.lua') or name.startswith('._') or re.fullmatch(r'(Nav\d+(_\d+)?|Region\d+(_\d+)*|Heights)\.lua', name): continue
                text = open(os.path.join(at, name), encoding='utf-8').read()
                out[os.path.relpath(os.path.join(at, name), root)] = text.split('CREDITS.md.\n', 1)[-1] if text.startswith('-- Modified for Terrain') else text
        path = os.path.join(root, new, new + '.toc')
        out[new + ' 게임 버전'] = field(open(path, encoding='utf-8').read(), 'Interface') if os.path.isfile(path) else ''
    return out


def callers(before, after):
    # Terrain 을 부르는 애드온도 새 판이 필요한지 말해 준다. 어디?가 읽는 길의 모양은 walks.lua 가 지킨다
    odd = sorted(n for n in before.keys() | after.keys() if before.get(n) != after.get(n))
    if not odd: return '어디?: 고칠 것이 없습니다. 지도 자료만 바뀌었습니다.'
    if any(n.endswith('게임 버전') for n in odd): return '어디?: 확인해야 합니다. 게임 버전이 바뀌었습니다. 바뀐 것: ' + ', '.join(odd)
    return '어디?: 확인해야 합니다. 코드가 바뀌었습니다: ' + ', '.join(odd)


def install():
    # pgrep -f 는 이 글자가 든 다른 셸도 게임으로 잡는다. 실제 프로그램 이름만 본다
    names = subprocess.run(['ps', '-axo', 'comm='], capture_output=True, text=True, check=True).stdout.split('\n')
    if any(n.strip().endswith('MacOS/World of Warcraft') for n in names):
        sys.exit('게임이 켜져 있어 넣지 않았습니다. 게임을 끄고 python3 update.py --install 을 다시 돌리십시오.')
    for new in OURS:
        to = os.path.join(AO, new)
        if os.path.isdir(to):
            if not os.path.isfile(os.path.join(to, new + '.toc')): sys.exit(f'{to} 는 Terrain 이 아닙니다.')
            shutil.rmtree(to)
        shutil.copytree(os.path.join(HERE, new), to)
    print('게임 폴더에 넣었습니다.')


def main():
    old = json.load(open(STATE, encoding='utf-8')) if os.path.isfile(STATE) else {}
    tag = newest()
    fresh = tag[1:] == old.get('source')
    edited = fresh and old.get('api') != face_mark()  # 폴스타는 그대로여도 우리 파일을 고쳤으면 다시 만든다
    news = '새 것은 없지만 api/ 가 바뀌어 다시 만들어야 합니다.' if edited else '새 것이 없습니다.' if fresh else '새 버전이 있습니다.'
    print(f'Terrain {old.get("version", "없음")} (폴스타 {old.get("source", "-")}) / 폴스타 정식 버전 {tag[1:]}: {news}')
    if '--look' in sys.argv: return
    if not fresh or edited or '--force' in sys.argv:
        version = '1.0.0'
        if old:
            a, b, c = number(old['version'])
            # 어디?에 영향이 없으면 패치. --minor 는 어디?도 같은 번호로 함께 낼 때만 쓴다. next 는 정해 둔 번호를 한 번 쓴다
            version = old.get('next') or (f'{a}.{b + 1}.0' if '--minor' in sys.argv else f'{a}.{b}.{c + 1}')
        with tempfile.TemporaryDirectory() as tmp:
            src, dst = fetch(tag, tmp), os.path.join(tmp, 'new')
            build(src, dst, tag[1:], version)
            said = callers(code(HERE), code(dst))
            with ThreadPoolExecutor(2) as both:
                ours, theirs = both.submit(walks, tmp, dst, 'Terrain'), both.submit(walks, tmp, src, 'Polestar_Nav')
                now, was_there = ours.result(), theirs.result()
            if now != was_there: stop('Terrain 이 찾은 길이 원본과 다릅니다.')
            lost = [n for n, (l, _) in now.items() if l == 'none']
            if lost or len(now) < 6: stop(f'길을 못 찾는 곳이 있습니다: {lost}')
            for n, (l, _) in now.items():
                was = old.get('walks', {}).get(n)
                far = was and abs(int(l) - was) > MOST * was
                print(f'  {n}: {l}야드' + (f' (전에는 {was}야드' + (', 많이 달라졌으니 게임에서 보십시오)' if far else ')') if was and was != int(l) else ''))
            for new in OURS:
                shutil.rmtree(os.path.join(HERE, new), ignore_errors=True)
                shutil.copytree(os.path.join(dst, new), os.path.join(HERE, new))
        json.dump({'version': version, 'source': tag[1:], 'api': face_mark(), 'day': TODAY, 'walks': {n: int(l) for n, (l, _) in now.items()}},
                  open(STATE, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
        print(f'Terrain {version} 을 만들었습니다.\n{said}')
    if '--install' in sys.argv: install()


main()
