#!/usr/bin/env python3
"""폴스타 새 정식 버전에서 지도·길 찾기 파일이 바뀌었는지 본다.

  python3 check/upstream.py                 지형 엔진이 가져온 판과 폴스타 최신 판을 견준다
  python3 check/upstream.py v0.5.0 v0.5.1   두 판을 골라 견준다

첫 줄이 "그대로" 면 알릴 것이 없고, "바뀜" 이면 그 아래를 알린다. 공개된 주소만 읽어서 로그인이 필요 없다.
"""
import hashlib, io, json, re, subprocess, sys, urllib.request, zipfile

REPO, TERRAIN = 'Polestar-Guides/polestar', 'heronoahAddons/WowAddon-Terrain'
SKIP = re.compile(r'\.toc$|/(PACK\.json|CREDITS\.md|LICENSE)$')  # 판 번호와 글만 담겨 지형 엔진이 가져오지 않는 파일


def read(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'python'}), timeout=120) as r: return r.read()


def number(tag): return tuple(int(n) for n in re.findall(r'\d+', tag))


def newest():
    try:
        tags = [r['tag_name'] for r in json.loads(read(f'https://api.github.com/repos/{REPO}/releases?per_page=40')) if not r['prerelease'] and not r['draft']]
    except OSError:  # 로그인 없이 묻는 횟수가 막히면 태그로 본다
        out = subprocess.run(['git', 'ls-remote', '--tags', f'https://github.com/{REPO}'], capture_output=True, text=True, check=True).stdout
        tags = re.findall(r'refs/tags/([^\s^]+)', out)
    tags = [t for t in tags if re.fullmatch(r'v\d+(\.\d+)+', t)]
    return max(tags, key=number) if tags else sys.exit('폴스타 정식 버전을 찾지 못했습니다.')


def ours(): return 'v' + json.loads(read(f'https://raw.githubusercontent.com/{TERRAIN}/main/version.json'))['source']


def files(tag):
    with zipfile.ZipFile(io.BytesIO(read(f'https://github.com/{REPO}/releases/download/{tag}/Polestar-{tag[1:]}.zip'))) as z:
        out = {n: hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist() if re.match(r'Polestar_Nav\w*/.*[^/]$', n) and not SKIP.search(n)}
    return out or sys.exit(f'{tag} 에 길 찾기 폴더가 없습니다. 폴스타의 폴더 이름이 바뀌었는지 봐야 합니다.')


MAP = re.compile(r'/(Nav\d+(_\d+)?|Region\d+(_\d+)*)\.lua$')  # 지도 자료. 나머지는 길을 찾는 코드다


def part(name):
    if name.startswith('Polestar_Nav_EK/'): return '동부 왕국 지도'
    if name.startswith('Polestar_Nav_Kalimdor/'): return '칼림도어 지도'
    return ('제프라스 섬과 공용 지도' if MAP.search(name) else '길 찾기 코드') if name.startswith('Polestar_Nav/') else '새 폴더 ' + name.split('/')[0]


def compare(old, new):
    a, b = files(old), files(new)
    parts = {}
    for n in sorted(a.keys() | b.keys()):
        if a.get(n) != b.get(n): parts.setdefault(part(n), []).append((n, '새 파일' if n not in a else '없어짐' if n not in b else '바뀜'))
    return parts


old, new = sys.argv[1:] if len(sys.argv) == 3 else (ours(), newest())
if number(new) <= number(old): sys.exit(print(f'그대로: 폴스타 새 정식 버전이 없습니다 (최신 {new[1:]}).'))
parts = compare(old, new)
if not parts: sys.exit(print(f'그대로: 폴스타 {new[1:]} 이 나왔지만 지도와 길 찾기는 {old[1:]} 과 같습니다.'))
print(f'바뀜: 폴스타 {new[1:]} (지형 엔진이 쓰는 판은 {old[1:]})')
for p, rows in sorted(parts.items()):
    print(f'- {p}: 파일 {len(rows)}개 ({", ".join(n.split("/", 1)[1] + " " + how for n, how in rows[:5])}{" …" if len(rows) > 5 else ""})')
print('어디?: ' + ('확인 필요. 길을 찾는 코드가 바뀌어 어디?가 받는 길의 모양이 달라졌을 수 있습니다.' if any(not MAP.search(n) for rows in parts.values() for n, _ in rows)
                  else '그대로 써도 됩니다. 지도 자료만 바뀌었습니다.'))
print(f'폴스타가 적은 바뀐 점: https://github.com/{REPO}/releases/tag/{new}')
