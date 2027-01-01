<img src=".github/icon.png" width="80" alt="">

# 지형 엔진 (Terrain - Route Engine)

**어느 애드온이든 걷는 길을 안내할 수 있게 해 줘요.** 월드 오브 워크래프트: 포에버용 · [English](README.md)

어디로 갈지는 만드시는 애드온이 정하고, 어떻게 걸어갈지는 지형 엔진이 알려 줘요. 산은 돌아가고 다리, 동굴 입구, 계단, 승강기를 지나가요. 어떻게 보여 줄지는 마음대로 정하세요.

**혼자서는 쓸 수 없어요.** 창도 화살표도 명령어도 없어요. 다른 애드온이 필요하다고 할 때 설치하거나, 내 애드온을 만들 때 불러서 쓰는 애드온이에요.

**왜 만들었나요?** 폴스타는 길을 아주 잘 찾지만 퀘스트 안내까지 모두 담은 큰 애드온이라 설치하면 약 165MB예요(0.5.1). 길만 필요한 사람에게는 무거워서, 지형과 길 찾기만 가볍게 떼어 냈어요. 설치하면 약 32MB이고, 처음 길을 물을 때 지금 있는 대륙만 읽어요.

## 시작하기

1. 지형 엔진을 설치하고 `.toc`에 `## Dependencies: Terrain`을 적어요. 없어도 되는 기능이면 `OptionalDeps`를 써요.
2. 안내를 부탁해요.

```lua
local map, x, y = Terrain.FromMap(uiMapID, 0.52, 0.41)   -- 지역 지도 위의 자리
local guide = Terrain.Guide(map, { x = x, y = y }, function(step, why)
  if step then
    -- step.x, step.y 쪽으로 걸어가요. step.left 는 남은 거리(야드)예요
  end
end)

Terrain.Cancel(guide)   -- 다 썼으면 멈춰요
```

[example/TerrainExample](example/TerrainExample)은 바로 돌아가는 작은 애드온이에요. 폴더를 `Interface/AddOns`에 복사하고, 월드맵에 핀을 찍으면 글자가 그곳까지 안내해요.

## 함수

| 함수 | 하는 일 | 받는 것 |
|---|---|---|
| `Terrain.Guide(map, to, onStep, opts)` | 길을 찾아 따라가고, 길에서 벗어나면 다시 찾아요 | 1초에 열 번 `onStep(step, points)`. 길이 없으면 `onStep(nil, why)` |
| `Terrain.Find(map, from, to, done, opts)` | 길 하나를 찾아요 | `done(points, yards, wet, towns)` 또는 `done(nil, why)` |
| `Terrain.Nearest(map, from, places, done, opts)` | 여러 곳 가운데 걸어서 제일 가까운 곳을 골라요 | `done(index, yards, points, wet, towns)` 또는 `done(nil, why)` |
| `Terrain.WayOut(map, from, done, opts)` | 동굴이나 건물에서 밖으로 나가는 제일 짧은 길을 찾아요 | `done(points, yards, wet, towns)` 또는 `done(nil, why)`. 머리 위에 지붕이 없으면 `why`는 `'outside'`예요 |
| `Terrain.Follow(points)` | 길 위에서 어디쯤인지 기억해요 | 함수 하나. `where(x, y)`를 부르면 step을 줘요 |
| `Terrain.Floors(map, x, y)` | 한 자리에 있는 층의 높이를 알려 줘요 | 높이 목록. 그 근처 지도를 읽기 전에는 비어 있어요 |
| `Terrain.Height(map, x, y, who)` | NPC나 물건이 서 있는 층의 높이를 알려 줘요. `who`는 `{ npc = 번호 }` 또는 `{ object = 번호 }` | 바로 높이를 줘요. 모르면 `nil` |
| `Terrain.FromMap(uiMapID, x, y)` | 지역 지도의 자리를 세계 좌표로 바꿔요 | `map, x, y` |
| `Terrain.Available(map)` | 이 대륙에서 지금 길을 찾을 수 있나요? | `true` 또는 `false` |
| `Terrain.Cancel(job)` | `Guide`, `Find`, `Nearest`, `WayOut`이 돌려준 일을 멈춰요 | |

### 복사해서 쓰세요

```lua
local x, y, _, map = UnitPosition('player')
local me = { x = x, y = y }

-- 걸어서 얼마나 먼가요?
Terrain.Find(map, me, { x = -441, y = -2596 }, function(points, yards)
  print(points and math.floor(yards) .. '야드' or '길이 없어요')
end)

-- 걸어서 제일 가까운 곳은 어디인가요?
Terrain.Nearest(map, me, { { x = -441, y = -2596 }, { x = -956, y = -3754 } }, function(index, yards)
  if index then print(index .. '번째 곳이 제일 가까워요') end
end)

-- NPC가 있는 층까지 안내해 주세요
local z = Terrain.Height(map, npcX, npcY, { npc = npcID })
Terrain.Guide(map, { x = npcX, y = npcY, z = z, reach = z and 10 }, onStep)

-- 이 동굴에서 어떻게 나가나요?
Terrain.WayOut(map, me, function(points, yards)
  if points then
    local where = Terrain.Follow(points)   -- where(x, y) 를 부르면 다음에 걸어갈 자리를 알려 줘요
  end
end)
```

**자리**는 `UnitPosition('player')`와 같은 세계 좌표 `{ x, y, z }`예요. 단위는 야드이고 x는 북쪽, y는 서쪽으로 커져요. `z`는 없어도 돼요. `map`은 동부 왕국 0, 칼림도어 1, 제프라스 섬 2991이에요.

**step**에는 `x, y, z`(걸어갈 쪽), `left`(남은 거리), `off`(길에서 벗어난 거리), `here`(옆에 있는 길의 높이), `index`, `water`와 `wide`(다음 물가까지 남은 거리와 물의 폭), 그리고 다음 승강기나 뛰어내릴 곳인 `hop`이 있어요: `{ lift, up, high, away, ride }`.

**opts**에는 `faction = 'Horde'` 또는 `'Alliance'`(안 적으면 내 진영), `level`(안 적으면 내 레벨, 0이면 위험한 곳을 모두 피해요), `drops = true`(뛰어내리면 다치는 길도 허락), `water = true`(물 위를 걸을 수 있을 때)를 넣을 수 있어요.

**마을**: `towns`는 길이 지나가는 상대 진영 마을을 지나는 순서대로 담은 목록이에요. 없으면 빈 표예요. 하나하나는 `{ name, area, start, goal }`이에요. `name`은 게임에서 쓰는 언어의 이름이고 `area`는 areaId예요. `start = true`면 마을 안에서 출발하고, `goal = true`면 가려는 곳이 마을 안이에요(`WayOut`에서는 나가는 길의 끝이에요). 출발하기 전에 알려 주세요.

```lua
Terrain.Find(map, from, to, function(points, yards, wet, towns)
  if not points then return end
  for _, town in ipairs(towns or {}) do
    print('이 길은 ' .. town.name .. ' 마을을 지나가요')
  end
end)
```

길은 상대 진영 마을을 피해 가지만, 다른 길이 없거나 돌아가는 길이 너무 멀면 그래도 지나가요. 여기서 마을은 지역 전체가 아니라 경비병과 사람들 둘레에 그린 반지름 25~50야드 원들이에요. `towns`는 1.14(`Terrain.version` 6)부터 있어요. 그전 Terrain에서는 `nil`이에요.

**물**: `wet`은 길에서 물을 건너는 거리예요. 1초에 달리면 7야드, 헤엄치면 4.7야드를 가요. `water = true`를 넣은 길과 안 넣은 길을 견주면, 출발하기 전에 물 위를 걷는 주문이나 물약이 얼마나 빠른지 알려 줄 수 있어요. 계산하는 예는 [영어 안내서](README.md)에 있어요.

## 알아 두면 좋은 것

- `points`, `towns`, `step`은 여럿이 같이 쓰거나 다시 쓰는 표예요. 읽기만 하고, 남겨 둘 값은 복사하세요.
- 답은 늘 다음 프레임이 지나서 와요. 함수를 부른 자리에서 바로 오지 않아요.
- 지도는 처음 길을 물을 때 불러오고, 전투 중에는 불러오지 않아요. 전투 중에 처음 물으면 `Available`이 `false`예요. 그때 시작한 `Guide`는 전투가 끝나면 안내를 시작해요.
- 걷는 길과 승강기만 찾아요. 비행과 배는 직접 이어 주세요.
- `WayOut`은 동굴 115곳에서 물어 108곳의 출구를 찾았어요. 못 찾은 곳은 대부분 지도에서 그 바닥이 바깥과 끊겨 있어요. 애드온은 캐릭터의 높이를 알 수 없어서, 층이 겹친 곳에서는 다른 층부터 찾을 수도 있어요. 높이를 알면 `z`를 넣어 주세요.
- `Height`는 층이 겹친 3,600곳에서 재어 보니 100곳 가운데 93곳에서 맞는 층을 알려 줬어요. 틀린 곳은 1곳이 안 되고, 나머지는 모른다고 `nil`을 줘요.
- 먼바다에서 피로해지는 곳은 지도에 없어요. 멀리 보낼 때는 직접 살펴 주세요.
- 마지막 여덟 개의 길을 기억해서, 같은 길을 다시 물어도 부담이 적어요.

## 함께 고치기

가져다 쓰고, 고치고, 좋은 것은 돌려주세요. 그러라고 있는 라이선스예요.

- **바라는 점이나 버그**: [여기에 적어 주세요](https://github.com/heronoahAddons/feedback/issues/new/choose). 한국어로 쓰셔도 돼요.
- **함수를 고칠 때**: `api/` 안의 파일을 고쳐서 풀 리퀘스트를 보내 주세요. `Terrain`으로 시작하는 폴더는 `update.py`가 만드니 직접 고치지 마세요.
- **길이 이상할 때**: 지도와 길 찾기는 [폴스타](https://github.com/Polestar-Guides/polestar)에서 왔어요. 거기에서 고치면 모두가 좋아지고, 지형 엔진도 다음 버전에서 받아 와요.

`api/`를 고친 뒤 `python3 update.py`만 돌리면 폴스타 정식 버전을 받아 폴더를 다시 만들고 `check/`의 시험을 해요. 폴스타의 새 버전이 나왔을 때도 똑같이 하고, 바뀐 것이 없어도 다시 만들려면 `--force`를 붙여요. `lua` 5.4와 깃허브 명령 `gh`가 필요해요.

## 라이선스와 감사 인사

라이선스는 GNU GPL 버전 3이에요. 누구나 쓰고, 고치고, 나눌 수 있어요. 지형 엔진이나 고친 것을 나눌 때는 라이선스와 감사 인사를 그대로 두고 소스도 함께 공개해 주세요.

길 찾기와 지도는 [폴스타](https://github.com/Polestar-Guides/polestar)의 것을 고쳐 담았어요. 아래 분들께 감사드려요.

- **폴스타 제작진**: 길 찾기와 지도를 만들고 누구나 쓰도록 공개해 주셨어요.
- **Cillian Berragan**: 길 찾기는 이분의 [Shortest Path Forever](https://github.com/cjber/shortest-path-forever)에서 시작했어요.
- **Joey(Sefu)**: 지도의 바탕이 된 [Swiftpath](https://github.com/Sefurio/swiftpath-opensource)의 3D 지형을 만들었어요.
- **Leffe**: 3D 지도 이전에 폴스타가 쓰던 지도를 만들었어요. 이분의 지도 파일은 지형 엔진에 들어 있지 않아요.
- **CMaNGOS**: NPC가 서 있는 높이는 이곳의 [classic-db](https://github.com/cmangos/classic-db)에서 왔어요.
- **Mikko Mononen**: 이런 3D 지도의 방식인 Recast와 Detour를 만들었어요.

퀘스트 안내와 화살표까지 갖춘 애드온이 필요하면 [폴스타](https://github.com/Polestar-Guides/polestar)를 설치하세요. 위의 함수는 새로 만들었어요. 폴스타 제작진이 만들거나 보증한 애드온은 아니에요. [전체 목록](Terrain/CREDITS.md)
