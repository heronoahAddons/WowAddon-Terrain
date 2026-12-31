**Terrain - Route Engine (지형 엔진)** — Walking paths for other addons. 다른 애드온이 쓰는 길 찾기.

For **World of Warcraft: Forever**. You only need this if another addon asks for it. It shows nothing by itself.

**월드 오브 워크래프트: 포에버**용이에요. 다른 애드온이 필요하다고 할 때만 설치하면 돼요. 혼자서는 화면에 아무것도 안 보여요.

🐞 **Found a bug or a path that makes no sense?** [Tell me here](https://github.com/heronoahAddons/feedback/issues/new/choose), or leave a comment. Say where you stood and where you wanted to go.

🐞 **버그나 이상한 길을 찾았나요?** [여기에 적어 주세요](https://github.com/heronoahAddons/feedback/issues/new/choose). 댓글도 괜찮아요. 서 있던 곳과 가려던 곳을 함께 적어 주세요.

## 🪶 Why

Polestar finds excellent walking paths, but it is a whole guide addon of about 165 MB. Terrain is for people who only want the paths: about 32 MB, and it reads only the continent you are on.

폴스타는 길을 아주 잘 찾지만 퀘스트 안내까지 담은 약 165MB의 큰 애드온이에요. 길만 필요한 사람을 위해 지형과 길 찾기만 약 32MB로 가볍게 떼어 냈어요. 지금 있는 대륙만 읽어요.

## 🥾 What it does

- Finds a path you can really walk: around mountains, over bridges, through cave mouths, up stairs and lifts.
- Covers the Eastern Kingdoms, Kalimdor and Zephras Isle.
- The maps load only when an addon first asks for a path, and never in combat.
- Avoids settlements of the other faction and drops that would hurt you.
- Knows your level: it goes around monsters that are dangerous to you and walks straight past the ones that are not.
- Leads you out of caves and buildings by the shortest way.
- Knows the quicker way for someone who can walk on water, so an addon can tell you before you set out.

## 🥾 하는 일

- 걸어갈 수 있는 길을 찾아요. 산은 돌아가고, 다리와 동굴 입구, 계단과 승강기를 지나가요.
- 동부 왕국, 칼림도어, 제프라스 섬에서 돼요.
- 다른 애드온이 처음 길을 물을 때만 지도를 불러와요. 전투 중에는 불러오지 않아요.
- 상대 진영 마을과 뛰어내리면 다치는 곳은 피해 가요.
- 내 레벨을 알고 있어요. 나에게 위험한 몹은 돌아가고, 약한 몹은 그냥 지나가요.
- 동굴이나 건물 안에서 밖으로 나가는 제일 짧은 길을 알려 줘요.
- 물 위를 걸을 수 있을 때의 빠른 길도 찾아요. 그래서 다른 애드온이 출발하기 전에 미리 알려 줄 수 있어요.

## 🧩 For addon authors

Add `Terrain` to your `OptionalDeps` or `Dependencies`. This is all an arrow needs:

```lua
local guide = Terrain.Guide(map, { x = x, y = y }, function(step, why)
  if step then
    -- walk towards step.x, step.y; step.left is the yards to go; step.hop is the next lift or drop
  end
end)
Terrain.Cancel(guide)
```

- `Terrain.Guide(map, to, onStep)` finds the path, follows it, and finds a new one when the player leaves it.
- `Terrain.Find(map, from, to, done)` gives one path. The last eight are kept, and addons that ask for the same path share one search.
- `Terrain.Nearest(map, from, places, done)` picks the place with the shortest walk.
- `Terrain.WayOut(map, from, done)` gives the shortest walk out of a cave or a building.
- `Terrain.Follow(points)` tells where the player is on a path and where to go next.
- `Terrain.Floors(map, x, y)` lists the heights of the floors at one spot.
- `Terrain.Available(map)`, `Terrain.FromMap(uiMapID, x, y)` and `Terrain.Cancel(job)` do the rest.

Places are in world yards, as `UnitPosition` gives them. `Terrain.lua` explains every function. The [source, a guide and a small example addon](https://github.com/heronoahAddons/WowAddon-Terrain) are on GitHub. Ideas and changes are welcome.

소스와 [한국어 안내서](https://github.com/heronoahAddons/WowAddon-Terrain/blob/main/README.ko.md), 따라 만들 예제 애드온이 깃허브에 있어요. 고친 것을 보내 주셔도 좋아요.

## 🙏 Credits

The path finding and the maps are a modified copy of the ones in [Polestar](https://github.com/Polestar-Guides/polestar). They were started by Cillian Berragan ([Shortest Path Forever](https://www.curseforge.com/wow/addons/shortest-path-forever)), with 3D meshes by Joey (Sefu) and maps by Leffe. The functions listed above are new. Terrain is not made or endorsed by the Polestar team. See `CREDITS.md` for the full list.

길 찾기와 지도는 폴스타(Polestar)의 것을 고쳐 담았어요. 만들어 주신 분들께 감사드려요. 폴스타 제작진이 만들거나 보증한 애드온은 아니에요.

License: GPL-3.0-or-later
