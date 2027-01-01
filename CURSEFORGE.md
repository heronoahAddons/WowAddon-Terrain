**Terrain - Route Engine (지형 엔진)** — Walking paths for other addons. 다른 애드온이 쓰는 길 찾기.

⚠️ **It cannot be used on its own.** Terrain has no window, no arrow and no commands. Install it when another addon asks for it, or build your own addon on it. For **World of Warcraft: Forever**.

⚠️ **혼자서는 쓸 수 없어요.** 창도 화살표도 명령어도 없어요. 다른 애드온이 필요하다고 할 때 설치하거나, 내 애드온을 만들 때 불러서 쓰세요. **월드 오브 워크래프트: 포에버**용이에요.

## 🪶 Why I made it

Polestar finds excellent walking paths, but it is a whole guide addon of about 165 MB. Some people only want the paths. So I took out just the terrain and the path finding, about 32 MB, added functions that are easy to call, and share the source so that anyone can build something better with it.

## 🪶 왜 만들었나요

폴스타는 길을 아주 잘 찾지만 퀘스트 안내까지 담은 약 165MB의 큰 애드온이에요. 길만 필요한 사람에게는 무거워서 지형과 길 찾기만 약 32MB로 떼어 냈어요. 거기에 부르기 쉬운 함수를 더했어요. 누구나 더 좋은 애드온을 편하게 만들 수 있도록 소스도 모두 공개해요.

## 🥾 What it does

- Finds a path you can really walk: around mountains, over bridges, through cave mouths, up stairs and lifts.
- Covers the Eastern Kingdoms, Kalimdor and Zephras Isle.
- The maps load only when an addon first asks for a path, and never in combat.
- Avoids settlements of the other faction and drops that would hurt you.
- **From 1.5:** knows your level. It goes around monsters that are dangerous to you and walks straight past the ones that are not.
- **From 1.5:** leads you out of caves and buildings by the shortest way.
- **From 1.5:** knows the quicker way for someone who can walk on water, so an addon can tell you before you set out.
- **From 1.14:** knows which towns of the other faction a path goes through, so an addon can tell you before you set out.

## 🥾 하는 일

- 걸어갈 수 있는 길을 찾아요. 산은 돌아가고, 다리와 동굴 입구, 계단과 승강기를 지나가요.
- 동부 왕국, 칼림도어, 제프라스 섬에서 돼요.
- 다른 애드온이 처음 길을 물을 때만 지도를 불러와요. 전투 중에는 불러오지 않아요.
- 상대 진영 마을과 뛰어내리면 다치는 곳은 피해 가요.
- **1.5부터:** 내 레벨을 알고 있어요. 나에게 위험한 몹은 돌아가고, 약한 몹은 그냥 지나가요.
- **1.5부터:** 동굴이나 건물 안에서 밖으로 나가는 제일 짧은 길을 알려 줘요.
- **1.5부터:** 물 위를 걸을 수 있을 때의 빠른 길도 찾아요. 그래서 다른 애드온이 출발하기 전에 미리 알려 줄 수 있어요.
- **1.14부터:** 길이 어느 상대 진영 마을을 지나가는지 알아요. 그래서 다른 애드온이 출발하기 전에 미리 알려 줄 수 있어요.

## 🧩 Functions for your addon

Add `## Dependencies: Terrain` to your `.toc`, and call these from your code. Places are in world yards, as `UnitPosition` gives them. `map` is 0 for the Eastern Kingdoms, 1 for Kalimdor, 2991 for Zephras Isle.

**Lead a player somewhere.** This is all an arrow needs:

```lua
local guide = Terrain.Guide(map, { x = x, y = y }, function(step, why)
  if step then
    -- walk towards step.x, step.y; step.left is the yards to go; step.hop is the next lift or drop
  end
end)
Terrain.Cancel(guide)   -- stop
```

**Ask for a path**

- `Terrain.Find(map, from, to, done)` → `done(points, yards, wet, towns)`: one path, its length, how much of it is over water, and the other faction's towns on it.
- `Terrain.Nearest(map, from, places, done)` → `done(index, yards, points, wet, towns)`: which of these places is the shortest walk?
- `Terrain.WayOut(map, from, done)` → `done(points, yards, wet, towns)`: the shortest walk out of a cave or a building. From 1.5.
- `Terrain.Follow(points)` → `where(x, y)`: where the player is on a path, and where to go next.

**The other faction's towns** (from 1.14): `towns` is a list in path order, empty when there are none. Each entry is `{ name, area, start, goal }`: `name` is in your client's language, `area` is its areaId, `start = true` means the walk begins inside it, and `goal = true` means the place you asked for lies inside it (for `WayOut`, the end of the way out).

```lua
Terrain.Find(map, from, to, function(points, yards, wet, towns)
  if not points then return end
  for _, town in ipairs(towns or {}) do
    print('This path goes through ' .. town.name)
  end
end)
```

Paths keep away from the other faction's towns, but they still go through one when there is no other way or the way round is far too long. A town here is a set of circles of 25 to 50 yards around its guards and people, not the whole zone.

**Ask about a place**

- `Terrain.Floors(map, x, y)` → a list of heights: the floors at one spot.
- `Terrain.Height(map, x, y, { npc = id })` → a height: the floor a creature stands on. Also `{ object = id }`. From 1.6.
- `Terrain.FromMap(uiMapID, x, y)` → `map, x, y`: a spot on a zone map in world yards.
- `Terrain.Available(map)` → `true` or `false`: can paths be found here now?

**Choices** go last, as in `Terrain.Find(map, from, to, done, { water = true })`

- `faction = 'Horde'` or `'Alliance'`: whose settlements to avoid. Yours if left out.
- `drops = true`: allow jumps that hurt.
- `level = 60`: how strong the walker is. Yours if left out. From 1.5.
- `water = true`: for a player who can walk on water. From 1.5.

[Guide with examples to copy, source and a small example addon](https://github.com/heronoahAddons/WowAddon-Terrain)

## 🧩 내 애드온에서 부르는 함수

`.toc`에 `## Dependencies: Terrain`을 적고 코드에서 부르면 돼요. 자리는 `UnitPosition`과 같은 세계 좌표예요. `map`은 동부 왕국 0, 칼림도어 1, 제프라스 섬 2991이에요.

**안내하기**

- `Terrain.Guide(map, to, onStep)`: 그곳까지 안내해요. 1초에 열 번 걸어갈 쪽과 남은 거리를 알려 주고, 길에서 벗어나면 새 길을 찾아요.
- `Terrain.Cancel(job)`: 안내나 찾기를 멈춰요.

**길 묻기**

- `Terrain.Find(map, from, to, done)` → `done(points, yards, wet, towns)`: 길 하나와 그 거리, 물을 건너는 거리, 지나가는 상대 진영 마을을 알려 줘요.
- `Terrain.Nearest(map, from, places, done)` → `done(index, yards, points, wet, towns)`: 여러 곳 가운데 걸어서 제일 가까운 곳을 골라요.
- `Terrain.WayOut(map, from, done)` → `done(points, yards, wet, towns)`: 동굴이나 건물에서 나가는 제일 짧은 길을 찾아요. 1.5부터 돼요.
- `Terrain.Follow(points)`: 길 위에서 어디쯤인지, 다음에 어디로 갈지 알려 줘요.

**상대 진영 마을** (1.14부터): `towns`는 지나는 순서대로 담은 목록이에요. 없으면 빈 표예요. 하나하나는 `{ name, area, start, goal }`이에요. `name`은 게임에서 쓰는 언어의 이름이고 `area`는 areaId예요. `start = true`면 마을 안에서 출발하고, `goal = true`면 가려는 곳이 마을 안이에요(`WayOut`에서는 나가는 길의 끝이에요).

```lua
Terrain.Find(map, from, to, function(points, yards, wet, towns)
  if not points then return end
  for _, town in ipairs(towns or {}) do
    print('이 길은 ' .. town.name .. ' 마을을 지나가요')
  end
end)
```

길은 상대 진영 마을을 피해 가지만, 다른 길이 없거나 돌아가는 길이 너무 멀면 그래도 지나가요. 여기서 마을은 지역 전체가 아니라 경비병과 사람들 둘레에 그린 반지름 25~50야드 원들이에요.

**자리 묻기**

- `Terrain.Floors(map, x, y)`: 한 자리에 있는 층의 높이를 모두 알려 줘요.
- `Terrain.Height(map, x, y, { npc = 번호 })`: NPC가 서 있는 층의 높이를 알려 줘요. 물건은 `{ object = 번호 }`로 물어요. 1.6부터 돼요.
- `Terrain.FromMap(uiMapID, x, y)`: 지역 지도의 자리를 세계 좌표로 바꿔요.
- `Terrain.Available(map)`: 이 대륙에서 지금 길을 찾을 수 있는지 알려 줘요.

**고를 수 있는 것**: 맨 뒤에 `{ water = true }`처럼 넣어요

- `faction`: 어느 진영의 길인지 정해요. 안 적으면 내 진영이에요.
- `drops = true`: 뛰어내리면 다치는 길도 허락해요.
- `level`: 몇 레벨에 맞출지 정해요. 안 적으면 내 레벨이에요. 1.5부터 돼요.
- `water = true`: 물 위를 걸을 수 있을 때의 길을 찾아요. 1.5부터 돼요.

[복사해서 쓰는 예제가 있는 한국어 안내서](https://github.com/heronoahAddons/WowAddon-Terrain/blob/main/README.ko.md)

🐞 **Found a bug or a path that makes no sense?** [Tell me here](https://github.com/heronoahAddons/feedback/issues/new/choose), or leave a comment. Say where you stood and where you wanted to go.

🐞 **버그나 이상한 길을 찾았나요?** [여기에 적어 주세요](https://github.com/heronoahAddons/feedback/issues/new/choose). 댓글도 괜찮아요. 서 있던 곳과 가려던 곳을 함께 적어 주세요.

## 🙏 Thank you

The path finding and the maps are a modified copy of [Polestar](https://github.com/Polestar-Guides/polestar)'s. Thank you to

- the **Polestar authors**, for the router and the maps, and for giving them away as free software,
- **Cillian Berragan**, whose [Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever) the router started from,
- **Joey (Sefu)**, for the 3D meshes of [Swiftpath](https://github.com/Sefurio/swiftpath-opensource) the maps are made from,
- **Leffe**, whose navigation maps came before the 3D ones (his map files are not in Terrain),
- **CMaNGOS**, whose [classic-db](https://github.com/cmangos/classic-db) knows how high creatures stand,
- **Mikko Mononen**, for Recast and Detour.

If you want guides, quests and a finished arrow, install Polestar itself. The functions listed above are new. Terrain is not made or endorsed by the Polestar team.

## 🙏 감사 인사

길 찾기와 지도는 폴스타의 것을 고쳐 담았어요. 만들고 공개해 주신 폴스타 제작진, Cillian Berragan, Joey(Sefu), Leffe, CMaNGOS, Mikko Mononen께 감사드려요. 퀘스트 안내와 화살표까지 필요하면 폴스타를 설치하세요. 폴스타 제작진이 만들거나 보증한 애드온은 아니에요.

License: GNU General Public License, version 3
