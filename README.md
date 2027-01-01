<img src=".github/icon.png" width="80" alt="">

# Terrain - Route Engine

**Walking paths for any addon.** For World of Warcraft: Forever. · [한국어](README.ko.md)

Your addon knows where the player should go. Terrain tells it how to walk there: around mountains, over bridges, through cave mouths, up stairs and lifts. What you show is up to you.

**It cannot be used on its own.** Terrain has no window, no arrow and no commands. It is a library: install it when an addon asks for it, or build your own addon on it.

**Why it exists.** Polestar finds excellent walking paths, but it is a whole guide addon: about 165 MB installed (0.5.1). Terrain is for people who only want the paths. It takes about 32 MB, and reads only the continent you are on, when a path is first needed.

## Start here

1. Install Terrain and add `## Dependencies: Terrain` to your `.toc`. Use `OptionalDeps` if you can do without it.
2. Ask for guidance:

```lua
local map, x, y = Terrain.FromMap(uiMapID, 0.52, 0.41)   -- a spot on a zone map
local guide = Terrain.Guide(map, { x = x, y = y }, function(step, why)
  if step then
    -- walk towards step.x, step.y; step.left is the yards still to go
  end
end)

Terrain.Cancel(guide)   -- when you are done
```

[example/TerrainExample](example/TerrainExample) is a small working addon. Copy the folder into `Interface/AddOns`, and put a pin on the world map.

## Functions

| Function | What it does | You get |
|---|---|---|
| `Terrain.Guide(map, to, onStep, opts)` | Finds a path, follows it, finds a new one when the player leaves it | `onStep(step, points)` ten times a second, or `onStep(nil, why)` |
| `Terrain.Find(map, from, to, done, opts)` | Finds one path | `done(points, yards, wet, towns)` or `done(nil, why)` |
| `Terrain.Nearest(map, from, places, done, opts)` | Picks the place with the shortest walk | `done(index, yards, points, wet, towns)` or `done(nil, why)` |
| `Terrain.WayOut(map, from, done, opts)` | Finds the shortest walk out of a cave or building | `done(points, yards, wet, towns)` or `done(nil, why)`; `why` is `'outside'` when there is no roof above |
| `Terrain.Follow(points)` | Remembers how far along a path the player is | a function: `where(x, y)` returns a step |
| `Terrain.Floors(map, x, y)` | Heights of the floors at one spot | a list; empty until that part of the map was read |
| `Terrain.Height(map, x, y, who)` | The floor a creature or an object stands on. `who` is `{ npc = id }` or `{ object = id }` | a height, at once, or `nil` when it is not known |
| `Terrain.FromMap(uiMapID, x, y)` | Turns a zone map spot into world yards | `map, x, y` |
| `Terrain.Available(map)` | Can paths be found on this continent now? | `true` or `false` |
| `Terrain.Cancel(job)` | Stops what `Guide`, `Find`, `Nearest` or `WayOut` returned | |

### Copy and use

```lua
local x, y, _, map = UnitPosition('player')
local me = { x = x, y = y }

-- How far is it to walk?
Terrain.Find(map, me, { x = -441, y = -2596 }, function(points, yards)
  print(points and math.floor(yards) .. ' yards' or 'no path')
end)

-- Which flight master is the nearest on foot?
Terrain.Nearest(map, me, { { x = -441, y = -2596 }, { x = -956, y = -3754 } }, function(index, yards)
  if index then print('place', index, 'is the nearest') end
end)

-- Lead me to a creature, to the floor it stands on
local z = Terrain.Height(map, npcX, npcY, { npc = npcID })
Terrain.Guide(map, { x = npcX, y = npcY, z = z, reach = z and 10 }, onStep)

-- How do I get out of this cave?
Terrain.WayOut(map, me, function(points, yards)
  if points then
    local where = Terrain.Follow(points)   -- where(x, y) says where to walk next
  end
end)
```

**Places** are `{ x, y, z }` in world yards, as `UnitPosition('player')` gives them: x grows north, y grows west. `z` is optional. `map` is 0 for the Eastern Kingdoms, 1 for Kalimdor, 2991 for Zephras Isle.

**A step** has `x, y, z` (walk towards it), `left` (yards to go), `off` (yards from the path), `here` (height of the path beside you), `index`, `water` and `wide` (yards until the next stretch over water, and how wide it is), and `hop`, the next lift or drop: `{ lift, up, high, away, ride }`.

**opts**: `faction = 'Horde'` or `'Alliance'` (the player's own if left out), `level` (the player's own if left out; 0 keeps clear of every dangerous spot), `drops = true` to allow jumps that hurt, `water = true` for a player who can walk on water.

**Towns.** `towns` lists the towns of the other faction the path goes through, in order. It is an empty table when there are none. Each entry is `{ name, area, start, goal }`: `name` is in the client's language, `area` is its areaId, `start = true` means the walk begins inside it, and `goal = true` means the place you asked for lies inside it (for `WayOut`, the end of the way out). Tell the player before they set out:

```lua
Terrain.Find(map, from, to, function(points, yards, wet, towns)
  if not points then return end
  for _, town in ipairs(towns or {}) do
    print('This path goes through ' .. town.name)
  end
end)
```

Paths keep away from the other faction's towns, but they still go through one when there is no other way or the way round is far too long. A town here is a set of circles of 25 to 50 yards around its guards and people, not the whole zone. `towns` came with 1.14 (`Terrain.version` 6): an older Terrain gives `nil`.

**Water.** `wet` is how many of the yards are over water. A player runs 7 yards a second and swims 4.7, so ask with and without `water = true` and compare:

```lua
Terrain.Find(map, from, to, function(_, yards, wet)
  if not yards then return end
  local swim = (yards - wet) / 7 + wet / 4.7
  Terrain.Find(map, from, to, function(points, yards)
    if points and swim - yards / 7 > 30 then -- offer the spell or the potion before they set out
    end
  end, { water = true })
end)
```

## Good to know

- `points`, `towns` and `step` are shared or used again. Read them, do not change them, and copy what you want to keep.
- Callbacks come on a later frame, never inside the call.
- Maps load the first time a path is asked for, never in combat. Ask for the first time in combat and `Available` is `false`; a `Guide` started then begins when the fight is over.
- Paths cover walking and lifts. Flights and boats are up to you.
- `WayOut` was asked in 115 caves and found a way out of 108. In most of the others that floor is joined to nothing in the maps. Addons cannot know the player's height, so where floors lie over each other it may start from another floor. Give `z` if you know it.
- `Height` was tried on 3,600 places with floors over each other: it named the right floor in 93 of 100, the wrong one in fewer than 1, and gave `nil` for the rest.
- The maps do not know where the open sea tires the player. Watch for it if you send someone far out.
- The last eight paths are kept, so asking again for the same walk is cheap.

## Make it better

Use it, change it, send it back. That is what the licence is for.

- **An idea or a bug**: [write it here](https://github.com/heronoahAddons/feedback/issues/new/choose).
- **A change to the functions**: edit the files in `api/` and open a pull request. The `Terrain*` folders are made by `update.py`, so do not edit them by hand.
- **A path that is wrong**: the maps and the path finding come from [Polestar](https://github.com/Polestar-Guides/polestar). A fix there reaches everyone, and Terrain picks it up with the next release.

After a change in `api/`, `python3 update.py` alone fetches the Polestar release, rebuilds the folders and runs the checks in `check/`. It does the same when Polestar has a new release, and `--force` does it when nothing changed. It needs `lua` 5.4 and the GitHub CLI `gh`.

## Licence and thanks

GNU General Public License, version 3. You may use, change and share it. If you share Terrain or a changed copy, keep the licence and the credits and share your source too.

The path finding and the maps are a modified copy of [Polestar](https://github.com/Polestar-Guides/polestar)'s. Thank you to

- the **Polestar authors**, for the router and the maps, and for giving them away as free software,
- **Cillian Berragan**, whose [Shortest Path Forever](https://github.com/cjber/shortest-path-forever) the router started from,
- **Joey (Sefu)**, for the 3D meshes of [Swiftpath](https://github.com/Sefurio/swiftpath-opensource) the maps are made from,
- **Leffe**, whose navigation maps came before the 3D ones (his map files are not in Terrain),
- **CMaNGOS**, whose [classic-db](https://github.com/cmangos/classic-db) knows how high creatures stand,
- **Mikko Mononen**, for Recast and Detour.

If you want guides, quests and a finished arrow, install [Polestar](https://github.com/Polestar-Guides/polestar) itself. The functions above are new. Terrain is not made or endorsed by the Polestar team. [Full credits](Terrain/CREDITS.md).
