-- Terrain: the openings through which one can walk out of a cave or a building. GPL-3.0-or-later (LICENSE, CREDITS.md).
-- New in Terrain, not part of the original router; it lives in this folder because it reads the router's own maps.
--
-- The maps mark which ground is under a roof. From the player, the search spreads over that ground, nearest first, until it steps on
-- ground without a roof. A mine shaft or a crack in the ceiling opens to the sky too, so an opening counts only if open country
-- lies behind it.

local _, ns = ...
local Path, Tiles, Space = ns.Path, ns.Nav3DTileStore, ns.Nav3DSpatial
local floor, abs = math.floor, math.abs

local COUNTRY = 3000      -- square yards of ground without a roof that make open country
local MOST = 20000        -- pieces of ground to look at before giving up
local APART = 15          -- spots closer together than this are one opening (yards)
local WIDER, MORE = 1.5, 60 -- after the nearest opening, look this much further for others (times, yards)
local RINGS, BESIDE = { 0, 1, 2, 3, 4, 6, 8 }, 2 -- how far around the player to look for the floor (yards)
local STEP = 2            -- heights closer together than this are one floor (yards)
local WATER, ROOF = 6, 2  -- marks of the maps
local LINK = 42           -- bytes of one link between separate pieces of ground
local KINDS = { [1] = 'lift', [5] = true, [7] = true } -- links that can be walked both ways

local function roofed(tile, piece) return floor(tile.pa[piece] / 32) % 2 == 1 end
local function name(tile, piece) return tile.key * 8192 + piece end

local function around(st, tile, piece, visit)
  local head = tile.p[piece]
  local sides, first = head % 8 + 3, floor(head / 32)
  for i = 1, sides do
    local c = tile.c[first + i]
    if c >= 65536 then visit(tile, floor(c / 65536)) end
  end
  for side = 0, 6, 2 do
    if tile.bSide[side] then
      local other = Tiles.GetTile(st, tile.tx + Tiles.SIDE_DTX[side], tile.ty + Tiles.SIDE_DTY[side])
      local links = other and Tiles.LinkSide(tile, side, other)
      local list = links and links[piece]
      if list then for i = 1, #list, 4 do visit(other, list[i + 1]) end end
    end
  end
end

local function size(tile, piece)
  local head = tile.p[piece]
  local sides, first = head % 8 + 3, floor(head / 32)
  local sum = 0
  local ax, ay = Space.VertXYZ(tile, tile.c[first + sides] % 65536)
  for i = 1, sides do
    local bx, by = Space.VertXYZ(tile, tile.c[first + i] % 65536)
    sum = sum + ax * by - bx * ay
    ax, ay = bx, by
  end
  return abs(sum) / 2
end

local function push(heap, item)
  local i = #heap + 1
  while i > 1 do
    local up = floor(i / 2)
    if heap[up][1] <= item[1] then break end
    heap[i], i = heap[up], up
  end
  heap[i] = item
end

local function pop(heap)
  local top, n = heap[1], #heap
  local last = heap[n]
  heap[n] = nil
  n = n - 1
  local i = 1
  while n > 0 do
    local c = i * 2
    if c > n then break end
    if c < n and heap[c + 1][1] < heap[c][1] then c = c + 1 end
    if heap[c][1] >= last[1] then break end
    heap[i], i = heap[c], c
  end
  if n > 0 then heap[i] = last end
  return top
end

local function search(st, tile, piece, x, y, h, rest)
  local open = {} -- piece without a roof -> does it belong to open country?
  local function country(t0, p0)
    local known = open[name(t0, p0)]
    if known ~= nil then return known end
    local list, at, area, mine = { { t0, p0 } }, 1, 0, { [name(t0, p0)] = true }
    while list[at] and area < COUNTRY do
      rest()
      local t, p = list[at][1], list[at][2]
      at, area = at + 1, area + size(t, p)
      around(st, t, p, function(t2, p2)
        if roofed(t2, p2) then return end
        local k = name(t2, p2)
        if open[k] then area = COUNTRY elseif not mine[k] then mine[k] = true; list[#list + 1] = { t2, p2 } end
      end)
    end
    for k in pairs(mine) do open[k] = area >= COUNTRY end
    return area >= COUNTRY
  end

  local links = Tiles.EnsureOffMesh(st)
  local best, done, heap = { [name(tile, piece)] = 0 }, {}, { { 0, tile, piece, x, y, h } }
  local ways, looked, limit = {}, 0, math.huge

  local function step(from, t, p, lift)
    if t.pa[p] % 8 == WATER and not roofed(t, p) then return end
    local cx, cy, cz = Space.PolyCentroid(t, p)
    local far = from[1] + (lift and 0 or ((cx - from[4]) ^ 2 + (cy - from[5]) ^ 2 + (cz - from[6]) ^ 2) ^ 0.5)
    local k = name(t, p)
    if not roofed(t, p) and country(t, p) then
      for _, w in ipairs(ways) do
        if (w.x - cx) ^ 2 + (w.y - cy) ^ 2 + (w.z - cz) ^ 2 < APART ^ 2 then return end
      end
      ways[#ways + 1] = { x = cx, y = cy, z = cz, far = far }
      limit = math.min(limit, far * WIDER + MORE)
    elseif not best[k] or far < best[k] then
      best[k] = far
      push(heap, { far, t, p, cx, cy, cz })
    end
  end

  local function linked(from, list, back)
    for i = 1, list and #list or 0, 3 do
      if list[i] == from[3] then
        local o = (list[i + 1] - 1) * LINK + 1
        local kind = KINDS[links:byte(o + 36)]
        if kind then
          local at = (list[i + 2] == 1) ~= back and o + 6 or o
          local t = Tiles.GetTile(st, Tiles.ReadI16(links, at), Tiles.ReadI16(links, at + 2))
          if t then step(from, t, Tiles.ReadU16(links, at + 4), kind == 'lift') end
        end
      end
    end
  end

  while heap[1] and looked < MOST do
    local here = pop(heap)
    if here[1] > limit then break end
    local k = name(here[2], here[3])
    if not done[k] then
      done[k], looked = true, looked + 1
      rest()
      around(st, here[2], here[3], function(t, p) step(here, t, p) end)
      linked(here, Tiles.TileOffFwd(st, here[2].key), false)
      linked(here, Tiles.TileOffRev(st, here[2].key), true)
    end
  end
  if #ways == 0 then return end
  table.sort(ways, function(a, b) return a.far < b.far end)
  return ways
end

-- The floors under a roof at a spot, right there first and the lowest of them first. The walkable ground ends a step before the walls, so the player can stand
-- beside it: the ground around is looked at too, further out only while there is none at all.
local function floors(st, map, x, y)
  local found, heights, ground = {}, {}, false
  for _, r in ipairs(RINGS) do
    if r > BESIDE and ground then break end
    local ring = {}
    for turn = 0, r == 0 and 0 or 7 do
      local ax, ay = x + r * math.cos(turn * math.pi / 4), y + r * math.sin(turn * math.pi / 4)
      Tiles.GetTile(st, Tiles.WorldToTile(st, ax, ay))
      for i = 1, Space.SurfacesAt(map, ax, ay, heights) or 0 do
        ground = true
        if heights[-i] >= ROOF then
          local new = true
          for _, f in ipairs(found) do new = new and abs(f.z - heights[i]) > STEP end
          for _, f in ipairs(ring) do new = new and abs(f.z - heights[i]) > STEP end
          if new then ring[#ring + 1] = { x = ax, y = ay, z = heights[i] } end
        end
      end
    end
    table.sort(ring, function(a, b) return a.z < b.z end)
    for _, f in ipairs(ring) do found[#found + 1] = f end
  end
  return found
end

-- Runs inside a coroutine; rest() is called often and may yield.
-- -> list of openings { x, y, z, far }, nearest first, and the height it started from; or nil, reason
-- The height the player stands at is not known to addons. Without one the floors are tried in turn, because some floors in the
-- maps are joined to nothing.
function Path.WaysOut(map, x, y, z, rest)
  local st = Tiles.State(map)
  if not st then return nil, 'nodata' end
  local why = 'outside'
  for _, f in ipairs(z and { { x = x, y = y, z = z } } or floors(st, map, x, y)) do
    local tile, piece, _, _, h = Space.SnapPoly(st, f.x, f.y, f.z)
    if tile and roofed(tile, piece) then
      local ways = search(st, tile, piece, f.x, f.y, h, rest)
      if ways then return ways, h end
      why = 'unreachable'
    end
  end
  return nil, why
end
