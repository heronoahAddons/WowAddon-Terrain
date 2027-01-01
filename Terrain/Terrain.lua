-- Terrain: finds paths a character can really walk, for any addon to use. GPL-3.0-or-later (LICENSE, CREDITS.md).
--
-- Lead the player somewhere. This is all an arrow needs:
--
--   local guide = Terrain.Guide(map, { x = x, y = y }, function(step, why)
--     if step then point_at(step.x, step.y) show(step.left) else hide() end
--   end)
--   Terrain.Cancel(guide)
--
-- Or take the parts:
--
--   Terrain.Available(map)                      can paths be found on this continent?
--   Terrain.Find(map, from, to, done)           one path: done(points, yards, wet, towns)
--   Terrain.Nearest(map, from, places, done)    which of many places is the shortest walk? done(index, yards, points, wet, towns)
--   Terrain.WayOut(map, from, done)             the shortest walk out of this cave or building: done(points, yards, wet, towns)
--   Terrain.Follow(points)                      where am I on this path, and where next?
--   Terrain.Floors(map, x, y)                   heights of the floors at one spot
--   Terrain.Height(map, x, y, { npc = id })     height of the floor a creature or an object stands on
--   Terrain.FromMap(uiMapID, x, y)              zone map spot to world yards
--   Terrain.Cancel(anything the others returned)
--
-- Places are { x, y, z } in world yards, as UnitPosition("player") gives them: x grows north, y grows west, z is the height.
-- Leave z out when you do not know it. map is the continent: 0 Eastern Kingdoms, 1 Kalimdor, 2991 Zephras Isle.
-- Every done is called once, on a later frame, never from inside the call. Without a path it is done(nil, reason).
-- The router and the maps load the first time they are needed, never in combat.

Terrain = { version = 6 }

local MAPS = { [0] = true, [1] = true, [2991] = true }

local function engine()
  if not Terrain_NavEngine and not InCombatLockdown() then C_AddOns.LoadAddOn('Terrain_Core') end
  return Terrain_NavEngine
end

local function flat(ax, ay, bx, by) return ((ax - bx) ^ 2 + (ay - by) ^ 2) ^ 0.5 end

-- The router's own figure is an estimate that can be some percent off the path it gives, so the path is measured.
local function length(points)
  local sum = 0
  for i = 2, #points do sum = sum + flat(points[i - 1].x, points[i - 1].y, points[i].x, points[i].y) end
  return sum
end

-- One addon's broken callback must not stop another's.
local function call(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then geterrorhandler()(err) end
end

local function later(job, ...)
  local n, args = select('#', ...), { ... }
  C_Timer.After(0, function() if not job.cancelled then call(job.done, unpack(args, 1, n)) end end)
  return job
end

-- Can Terrain find paths on this continent right now?
function Terrain.Available(map)
  local router = MAPS[map] and engine()
  return router and router.Available(map) or false
end

local function secret(v) return v == nil or issecretvalue and issecretvalue(v) end

-- Long work is spread over frames: does fn(rest) for a few milliseconds a frame, then calls after(ok, ...). -> a ticker to cancel
local SLICE = 3

local function spread(fn, after)
  local stop, ticker = 0, nil
  local work = coroutine.create(fn)
  local function rest() if debugprofilestop() > stop then coroutine.yield() end end
  ticker = C_Timer.NewTicker(0, function()
    stop = debugprofilestop() + SLICE
    local ok, a, b = coroutine.resume(work, rest)
    if ok and coroutine.status(work) ~= 'dead' then return end
    ticker:Cancel()
    if not ok then geterrorhandler()(a) end
    after(ok, a, b)
  end)
  return ticker
end

local function choices(opts)
  local faction = opts and opts.faction or UnitFactionGroup('player')
  -- Monsters far below the player do not attack from afar, so the router walks past them. 0 keeps clear of them all.
  local level = opts and opts.level or UnitLevel('player')
  return {
    profile = (faction == 'Horde' or faction == 'Alliance') and faction or nil,
    style = not (opts and opts.drops) and 'safest' or nil,
    waterWalking = opts and opts.water and true or false, walkLevel = not secret(level) and math.max(0, level) or 0, priceTerrain = true,
  }
end

-- Finding ---------------------------------------------------------------------------
-- Addons often ask for the same walk: an arrow, a map line and a list each want it, or the player asks again a step later.
-- The last paths are kept, and a question that is already being worked on is joined, so the search runs once.

local KEEP, SAME = 8, 3 -- paths kept; a start this close (yards) is the same start
local kept, open = {}, {}

local function same(e, map, from, to, o)
  return e.map == map and e.profile == o.profile and e.style == o.style and e.level == o.walkLevel and e.water == o.waterWalking
    and e.tx == to.x and e.ty == to.y and e.tz == to.z and e.reach == to.reach
    and flat(e.fx, e.fy, from.x, from.y) <= SAME
    and (e.fz == from.z or e.fz and from.z and math.abs(e.fz - from.z) <= 1) and true or false
end

local function lookup(list, ...)
  for i = #list, 1, -1 do if same(list[i], ...) then return list[i], i end end
end

local function forget(list, e)
  for i = #list, 1, -1 do if list[i] == e then table.remove(list, i) end end
end

-- How much of a path is over water, in yards. Marks the points that end a stretch over water.
local function water(points)
  local wet = 0
  for i = 2, #points do
    local p = points[i]
    if p.cls == 2 then p.water = true end
    if p.water then wet = wet + flat(points[i - 1].x, points[i - 1].y, p.x, p.y) end
  end
  return wet
end

-- The towns of the other faction a walk goes through, in path order. hubs: what the router met on the way, nil when the walk
-- stayed indoors. Where the walk starts and where it was asked to go are looked at too: a path can end just outside a town.
local function townsOn(map, profile, hubs, first, tx, ty)
  local router, towns, named = Terrain_NavEngine, {}, {}
  local function add(english, area)
    local name = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area)
    if type(name) ~= 'string' or name == '' then name = english end
    local town = named[name] -- the router has one town in several pieces
    if not town then
      town = { name = name, area = area }
      named[name], towns[#towns + 1] = town, town
    end
    return town
  end
  local function at(x, y)
    local id, english = router.HubAt(map, x, y, profile)
    if not id then return end
    for _, hub in ipairs(TerrainPathData[map].hubs) do
      if hub.id == id then return add(english, hub.areaId) end
    end
  end
  local town = at(first.x, first.y)
  if town then town.start = true end
  for _, hub in ipairs(hubs or {}) do add(hub.name, hub.areaId) end
  town = at(tx, ty)
  if town then town.goal = true end
  return towns
end

-- Finds a path, then calls done(points, yards, wet, towns), or done(nil, reason) when there is none.
-- from, to: { x, y, z }. to.reach: also accept the nearest ground within so many yards of to.z.
-- points: { x, y, z } from start to goal, shared with everyone who asked: read them, do not change them.
-- wet: how many of the yards are over water. A point with water = true ends a stretch over water. On foot a player runs 7 yards a
-- second and swims 4.7, so without water walking the walk takes (yards - wet) / 7 + wet / 4.7 seconds.
-- A point with rideFrom is where you step off a lift. Terrain.Follow reads all that for you.
-- towns: the towns of the other faction the path goes through, in order, empty when there are none: { name, area, start, goal }.
-- name is in the client's language, area its areaId. start = true: the walk begins inside it. goal = true: to lies inside it.
-- A town is the ground around its guards and people, not the whole zone. Shared like points: read only.
-- opts (all optional): faction = 'Horde' or 'Alliance' (yours if left out); drops = true allows jumps that hurt;
-- level = how strong the walker is (yours if left out), 0 to keep clear of every dangerous spot; water = true for a player who can walk
-- on water. Ask with and without it to know how much a spell or a potion would save. Tiring far out at sea is not known here.
function Terrain.Find(map, from, to, done, opts)
  local job = { done = done }
  if not Terrain.Available(map) then return later(job, nil, 'nodata') end
  local o = choices(opts)
  local e, at = lookup(kept, map, from, to, o)
  if e then
    table.remove(kept, at)
    kept[#kept + 1] = e
    return later(job, e.points, e.yards, e.wet, e.towns)
  end
  e = lookup(open, map, from, to, o)
  if e then
    e.jobs[#e.jobs + 1] = job
    job.search = e
    return job
  end
  e = { map = map, profile = o.profile, style = o.style, level = o.walkLevel, water = o.waterWalking, fx = from.x, fy = from.y, fz = from.z,
    tx = to.x, ty = to.y, tz = to.z, reach = to.reach, jobs = { job } }
  job.search = e
  open[#open + 1] = e
  local hubs
  local function answer(points, cost)
    forget(open, e)
    local jobs = e.jobs
    e.jobs, e.job, e.ticker = nil, nil, nil
    if points then
      e.points, e.yards, e.wet = points, length(points), water(points)
      local ok, towns = pcall(townsOn, map, e.profile, hubs, points[1], e.tx, e.ty)
      if not ok then geterrorhandler()(towns) end -- never lose the path over this
      e.towns = ok and towns or {}
      kept[#kept + 1] = e
      if #kept > KEEP then table.remove(kept, 1) end
    end
    for _, j in ipairs(jobs) do j.search = nil end -- before any callback: one may cancel another
    for _, j in ipairs(jobs) do
      if not j.cancelled then
        if points then call(j.done, points, e.yards, e.wet, e.towns) else call(j.done, nil, cost) end
      end
    end
  end
  e.job = engine().Find(map, { x = from.x, y = from.y, z = from.z }, { x = to.x, y = to.y, z = to.z, reach = to.reach }, function(points, cost, found)
    hubs = found and found.hubs
    if not points or not o.waterWalking then return answer(points, cost) end
    e.job = nil
    e.ticker = spread(function(rest) return engine().Shores(map, points, rest) end, function(ok, shores) answer(ok and shores or points) end)
  end, o)
  return job
end

-- Which of these places is the shortest walk from here? Calls done(index, yards, points, wet, towns): the place, how far it is, the
-- path there, how much of it is over water and the other faction's towns on it, as from Terrain.Find.
-- One quick search ranks them all, but its figures can be far too short. So the best is walked with Find, and the next one too as long
-- as it could still be shorter.
function Terrain.Nearest(map, from, places, done, opts)
  local job = { done = done }
  if not Terrain.Available(map) then return later(job, nil, 'nodata') end
  if #places == 0 then return later(job, nil, 'noplaces') end
  local start, goals = { x = from.x, y = from.y, z = from.z }, {}
  for i, p in ipairs(places) do goals[i] = { x = p.x, y = p.y, z = p.z, reach = p.reach } end
  job.many = engine().FindMany(map, start, goals, function(costs, reason, found)
    job.many = nil
    local order, least = {}, {}
    for i, p in ipairs(places) do
      if costs[i] then
        order[#order + 1] = i
        least[i] = math.max(found.yards[i] or costs[i], flat(start.x, start.y, p.x, p.y))
      end
    end
    table.sort(order, function(a, b) return least[a] < least[b] end)
    local at, best, yards, path, wet, towns = 0, nil, nil, nil, nil, nil
    local function try()
      if job.cancelled then return end
      at = at + 1
      local i = order[at]
      if not i or best and least[i] >= yards then
        if best then call(done, best, yards, path, wet, towns) else call(done, nil, reason or 'unreachable') end
        return
      end
      job.asking = Terrain.Find(map, start, places[i], function(points, long, over, met)
        job.asking = nil
        if points and (not best or long < yards) then best, yards, path, wet, towns = i, long, points, over, met end
        try()
      end, opts)
    end
    try()
  end, choices(opts))
  return job
end

-- Out of a cave or a building: the shortest walk to open country. Calls done(points, yards, wet, towns), or done(nil, reason):
-- 'outside' when there is no roof over that place, 'unreachable' when no way out is known.
-- from: { x, y, z }. Addons do not know the player's height, so without z the lowest floor with a way out is taken, and where floors
-- lie over each other that can be another one than the player's. On the hill above a cave it finds the way out of the cave.
-- Hand points to Terrain.Follow to lead the player.
function Terrain.WayOut(map, from, done, opts)
  local job = { done = done }
  if not Terrain.Available(map) then return later(job, nil, 'nodata') end
  local x, y, z = from.x, from.y, from.z
  job.ticker = spread(function(rest) return engine().WaysOut(map, x, y, z, rest) end, function(ok, ways, more)
    if not ok or not ways then return call(done, nil, ok and more or 'error') end
    for i = #ways, 9, -1 do ways[i] = nil end
    job.asking = Terrain.Nearest(map, { x = x, y = y, z = more }, ways, function(i, yards, points, wet, towns)
      job.asking = nil
      if i then call(done, points, yards, wet, towns) else call(done, nil, yards) end
    end, opts)
  end)
  return job
end

-- Stops anything Find, Nearest, WayOut or Guide returned. Its callback is not called any more. Others who asked for the same path still get it.
function Terrain.Cancel(job)
  if not job or job.cancelled then return end
  job.cancelled = true
  if job.ticker then job.ticker:Cancel() end
  if job.asking then Terrain.Cancel(job.asking) end
  if job.many then engine().Cancel(job.many); job.many = nil end
  local e = job.search
  if e then
    job.search = nil
    forget(e.jobs, job)
    if #e.jobs == 0 then
      forget(open, e)
      if e.job then engine().Cancel(e.job) end
      if e.ticker then e.ticker:Cancel() end
    end
  end
end

-- Following -------------------------------------------------------------------------

local AHEAD = 30              -- the spot to walk towards is this far ahead on the path (yards)
local NEAR, ON_PATH = 25, 8   -- look this far along the path first; closer to it than this is on it
local BACK, FAR = 5, 40       -- points looked at behind and ahead when the player is not on the near part
local ISLET = 5               -- land narrower than this does not end a stretch over water (yards)
local BOARD, DROP = 12, 4     -- this close to a lift is at the lift; a smaller ledge is not a drop (yards)
local PAST = 40               -- how much of the path beyond a lift to compare with the part before it (yards)

local function nearestOn(p, rest, from, to, x, y, z)
  local best, off, left, h, score = from, nil, nil, nil, nil
  for i = from, math.max(from, to - 1) do
    local a, b = p[i], i < to and p[i + 1] or p[i]
    local dx, dy = b.x - a.x, b.y - a.y
    local long = dx * dx + dy * dy
    local t = long > 0 and math.max(0, math.min(1, ((x - a.x) * dx + (y - a.y) * dy) / long)) or 0
    local d = flat(a.x + dx * t, a.y + dy * t, x, y)
    local dz = a.z and b.z and a.z + (b.z - a.z) * t
    -- Stairs that wind over themselves: the turn at the height we were at wins.
    local s = d + (z and dz and math.abs(dz - z) / 2 or 0)
    if not score or s < score then
      best, off, left, h, score = t < 0.5 and i or i + 1, d, rest[i] + ((rest[i + 1] or rest[i]) - rest[i]) * t, dz, s
    end
  end
  return math.min(best, to), off, left, h
end

-- Remembers how far along a path the player is. Returns a function: call it with the player's x, y as often as you like.
--   local where = Terrain.Follow(points)
--   local step = where(x, y)
-- step: x, y, z     the spot to walk towards, a little ahead on the path
--       left        yards still to walk
--       off         yards between the player and the path. Over 25 or so, find a new one
--       here        the height of the path beside the player
--       index       the point of the path nearest to the player
--       hop         the next lift or drop, or nil: { lift = true or false, up, high, away, ride }
--                   high: yards up or down, away: yards until it, ride: seconds a lift takes, when known
--       water, wide the next stretch over water: yards until it (0 on it) and how far it goes on. nil when no more is to come
-- The same step table is used again on every call.
function Terrain.Follow(points)
  local n, rest, hops = #points, {}, {}
  rest[n] = 0
  for i = n - 1, 1, -1 do rest[i] = rest[i + 1] + flat(points[i].x, points[i].y, points[i + 1].x, points[i + 1].y) end
  for i = 2, n do
    local a, b = points[i - 1], points[i]
    local dz = a.z and b.z and b.z - a.z
    if b.rideFrom then
      hops[#hops + 1] = { at = i - 1, lift = true, up = (dz or 0) > 0, high = math.abs(dz or 0),
        ride = type(b.boarding) == 'table' and tonumber(b.boarding.ride) or nil }
    elseif dz and b.cls == 4 and -dz > DROP then
      hops[#hops + 1] = { at = i - 1, lift = false, up = false, high = -dz }
    end
  end
  local seas, sea = {}, 1 -- stretches over water, as yards left at their start and at their end
  for i = 2, n do
    if points[i].water then
      local last = seas[#seas]
      if last and last[2] - rest[i - 1] <= ISLET then last[2] = rest[i] else seas[#seas + 1] = { rest[i - 1], rest[i] } end
    end
  end
  local step, at, next, first, height = {}, 1, 1, 1, nil

  -- The floors above and below a lift lie over each other on the map, so it counts as taken only after the player was at it
  -- and is then nearer to the path beyond it, or left it after the time a ride takes.
  local function passed(hop, x, y)
    local a, b = points[hop.at], points[hop.at + 1]
    local gap = math.min(flat(a.x, a.y, x, y), flat(b.x, b.y, x, y))
    if gap <= BOARD then
      hop.last = GetTime()
      hop.since = hop.since or hop.last
    end
    if not hop.since then return false end
    local stop = hop.at + 1
    local limit = hops[next + 1] and hops[next + 1].at or n
    while stop < limit and rest[hop.at + 1] - rest[stop] < PAST do stop = stop + 1 end
    local i, after = nearestOn(points, rest, hop.at + 1, stop, x, y)
    local _, before = nearestOn(points, rest, math.max(first, hop.at - FAR), hop.at, x, y)
    if after + 4 < before or gap > BOARD and hop.last - hop.since >= (hop.ride or 5) and after <= NEAR and after <= before then return true, i end
    return false
  end

  return function(x, y)
    local hop = hops[next]
    if hop then
      local over, i = passed(hop, x, y)
      if over then
        first, at, height, next = hop.at + 1, i, nil, next + 1
        hop = hops[next]
      end
    end
    local stop = hop and hop.at or n -- beyond a lift not taken yet is another floor
    local from, near = math.max(first, at - BACK), at
    while near < stop and rest[at] - rest[near] < NEAR do near = near + 1 end
    local i, off, left, h = nearestOn(points, rest, from, near, x, y, height)
    if off > ON_PATH then i, off, left, h = nearestOn(points, rest, from, math.min(stop, at + FAR), x, y, height) end
    at, height = i, h
    local to = i
    while to < stop and left - rest[to] < AHEAD do to = to + 1 end
    local aim = points[to]
    step.x, step.y, step.z, step.left, step.off, step.here, step.index = aim.x, aim.y, aim.z, left + off, off, h, i
    while sea > 1 and seas[sea - 1][2] < left do sea = sea - 1 end
    while seas[sea] and seas[sea][2] >= left do sea = sea + 1 end
    local s = seas[sea]
    step.water, step.wide = s and math.max(0, left - s[1]), s and math.min(left, s[1]) - s[2]
    if hop then hop.away = math.max(0, left - rest[hop.at]) + off end
    step.hop = hop
    return step
  end
end

-- Guiding ---------------------------------------------------------------------------

local EVERY, OFF_PATH = 0.1, 25 -- seconds between looks; further from the path than this (yards) and a new one is found
local AGAIN, RETRY = 3, 30      -- seconds before looking for a new path after leaving one, and after finding none

-- Leads the player to a place: finds the path, follows it, and finds a new one when the player leaves it.
-- onStep(step, points) is called ten times a second while there is a path: step is what Terrain.Follow gives.
-- onStep(nil, why) is called once when there is none to show: 'finding', 'nodata', 'otherplace' (not on that continent) or the
-- router's reason. Guide keeps trying until Terrain.Cancel. It does not stop on arrival: you know best how near is near enough.
function Terrain.Guide(map, to, onStep, opts)
  local guide = {}
  local where, path, wait, told = nil, nil, 0, nil
  local fought = false -- asked in combat, when the maps cannot load: ask again as soon as it is over

  local function none(why)
    if told == why then return end
    told = why
    call(onStep, nil, why)
  end

  local function look()
    local x, y, _, here = UnitPosition('player')
    if secret(x) or secret(y) or secret(here) or here ~= map then return none('otherplace') end
    local step = where and where(x, y)
    if fought and not InCombatLockdown() then fought, wait = false, 0 end
    if (not step or step.off > OFF_PATH) and not guide.asking and GetTime() >= wait then
      if not step then none('finding') end
      if guide.cancelled then return end
      wait = GetTime() + AGAIN
      local fighting = InCombatLockdown() -- the answer comes later, when the fight may be over
      guide.asking = Terrain.Find(map, { x = x, y = y }, to, function(points, why)
        guide.asking = nil
        if points then
          path, where = points, Terrain.Follow(points)
        else
          wait, fought = GetTime() + RETRY, fighting and why == 'nodata'
          if not where then none(why) end
        end
      end, opts)
    end
    if step then
      told = nil
      call(onStep, step, path)
    end
  end

  guide.ticker = C_Timer.NewTicker(EVERY, look)
  return guide
end

-- Places ----------------------------------------------------------------------------

-- Heights of all floors at one spot. Empty while that part of the map is not read yet: ask again after a Find near it.
function Terrain.Floors(map, x, y)
  local floors = {}
  local n = Terrain.Available(map) and engine().SurfacesAt(map, x, y, floors) or 0
  for i = #floors, n + 1, -1 do floors[i] = nil end
  return floors
end

-- The height of the floor a creature or an object stands on at x, y, or nil when it is not known. who: { npc = id } or { object = id }.
-- Use it as to.z with to.reach = 10, so that a path ends in the cellar and not on the roof. Answers at once. In combat the first
-- question about a place can cost a few milliseconds; ask before.
function Terrain.Height(map, x, y, who)
  if not Terrain.Available(map) then return end
  local kind = who.npc and 'npc' or 'object'
  return engine().HeightOf(map, x, y, kind, who[kind])
end

-- A spot on a zone map (uiMapID, 0-1, 0-1) in world yards: map, x, y
function Terrain.FromMap(uiMapID, x, y)
  local map, pos = C_Map.GetWorldPosFromMapPos(uiMapID, CreateVector2D(x, y))
  if pos then return map, pos.x, pos.y end
end
