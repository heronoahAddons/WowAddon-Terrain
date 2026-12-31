-- Terrain: where a path goes over water, for walkers who can walk on it. GPL-3.0-or-later (LICENSE, CREDITS.md).
-- New in Terrain, not part of the original router; it lives in this folder because it reads the router's own maps.
--
-- For someone who walks on water the router treats water as land and no longer says where it is. This looks it up again.

local _, ns = ...
local Path, Tiles, Space = ns.Path, ns.Nav3DTileStore, ns.Nav3DSpatial
local abs, ceil = math.abs, math.ceil

local LOOK, SHORE = 5, 0.5 -- yards between looks, and how exactly the shore is found

-- Runs inside a coroutine; rest() is called often and may yield.
-- -> the same path with points added at the shores; a point with water = true ends a stretch over water
function Path.Shores(map, points, rest)
  local st = Tiles.State(map)
  local heights = {}
  local function wet(x, y, z)
    Tiles.GetTile(st, Tiles.WorldToTile(st, x, y))
    local gap, mark = math.huge, 0
    for i = 1, Space.SurfacesAt(map, x, y, heights) or 0 do
      local d = z and abs(heights[i] - z) or 0
      if d < gap then gap, mark = d, heights[-i] end
    end
    return mark % 2 == 1
  end

  local out = { points[1] }
  local was = wet(points[1].x, points[1].y, points[1].z)
  for i = 2, #points do
    local a, b = points[i - 1], points[i]
    local dx, dy, dz = b.x - a.x, b.y - a.y, a.z and b.z and b.z - a.z
    local function at(t) return a.x + dx * t, a.y + dy * t, dz and a.z + dz * t end
    if b.rideFrom then
      was = wet(b.x, b.y, b.z)
    else
      local long = (dx * dx + dy * dy) ^ 0.5
      local steps, from = ceil(long / LOOK), 0
      for k = 1, steps do
        rest()
        local t = k / steps
        local now = wet(at(t))
        if now ~= was then
          local lo, hi = from, t
          while (hi - lo) * long > SHORE do
            local mid = (lo + hi) / 2
            if wet(at(mid)) == was then lo = mid else hi = mid end
          end
          local x, y, z = at(hi)
          out[#out + 1] = { map = b.map, x = x, y = y, z = z, covered = b.covered, water = was or nil }
          was = now
        end
        from = t
      end
      b.water = was or nil
    end
    out[#out + 1] = b
  end
  return out
end
