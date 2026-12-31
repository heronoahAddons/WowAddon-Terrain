-- Terrain: which floor a creature or an object stands on. GPL-3.0-or-later (LICENSE, CREDITS.md).
-- New in Terrain, not part of the original router; it lives in this folder because it reads the router's own maps.
--
-- Heights.lua lists the heights each creature and object is known to stand at, without the places. At the place asked about, the floor
-- at one of those heights is the answer. With no such floor, or more than one, nothing is said.

local _, ns = ...
local Path, Tiles, Space = ns.Path, ns.Nav3DTileStore, ns.Nav3DSpatial
local abs = math.abs

local NEAR = 3                      -- a floor this close to a known height is that height's floor (yards)
local RINGS = { 0, 1, 2, 4, 6 }     -- how far around the place to look for ground: some stand where nobody can walk (yards)

local function known(kind, id, map)
  local list = ns.Heights[kind]:match('\n' .. id .. '@' .. map .. ':([^\n]*)')
  local heights = {}
  for z in (list or ''):gmatch('[^,]+') do heights[#heights + 1] = tonumber(z) end
  return heights
end

function Path.HeightOf(map, x, y, kind, id)
  local st = Tiles.State(map)
  local heights = known(kind, id, map)
  if not st or #heights == 0 then return end
  local floors, ground = {}, false
  for _, r in ipairs(RINGS) do
    local best
    for turn = 0, r == 0 and 0 or 7 do
      local ax, ay = x + r * math.cos(turn * math.pi / 4), y + r * math.sin(turn * math.pi / 4)
      Tiles.GetTile(st, Tiles.WorldToTile(st, ax, ay))
      for i = 1, Space.SurfacesAt(map, ax, ay, floors) or 0 do
        ground = true
        for _, z in ipairs(heights) do
          local gap = abs(floors[i] - z)
          if gap <= NEAR then
            if best and abs(best.z - floors[i]) > NEAR then return end
            if not best or gap < best.gap then best = { z = floors[i], gap = gap } end
          end
        end
      end
    end
    if best then return best.z end
  end
  if not ground and #heights == 1 then return heights[1] end
end
