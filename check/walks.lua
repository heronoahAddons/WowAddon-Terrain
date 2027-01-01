-- walks.lua <temp folder holding inflate.py> <folder of the addons> <main addon>: finds six walks on the three continents
local S, ROOT, MAIN = arg[1], arg[2], arg[3]
local D = ROOT .. '/' .. MAIN .. '/'
unpack = table.unpack; loadstring = load; math.pow = function(a, b) return a ^ b end; table.getn = function(t) return #t end
math.atan2 = math.atan; math.mod = math.fmod
wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
local t0 = os.clock(); GetTime = os.clock; debugprofilestop = function() return (os.clock() - t0) * 1000 end; GetTimePreciseSec = os.clock
local function i(x) return math.floor(x) & 0xffffffff end
bit = { band = function(a, ...) a = i(a); for _, b in ipairs { ... } do a = a & i(b) end return a end, bor = function(a, ...) a = i(a); for _, b in ipairs { ... } do a = a | i(b) end return a end, bxor = function(a, b) return i(a) ~ i(b) end,
  lshift = function(a, n) return (i(a) << i(n)) & 0xffffffff end, rshift = function(a, n) return i(a) >> i(n) end, arshift = function(a, n) return i(a) >> i(n) end, bnot = function(a) return ~i(a) & 0xffffffff end }
Enum = { CompressionMethod = { Deflate = 0, Zlib = 1, Gzip = 2 } }
os.execute('mkfifo ' .. S .. '/in ' .. S .. '/ack 2>/dev/null')
os.execute('cd ' .. S .. ' && (python3 -u inflate.py out < in > ack) > /dev/null 2>&1 &')
local w = io.open(S .. '/in', 'wb'); local a = io.open(S .. '/ack', 'r')
local B = {}; for k = 0, 63 do B[('ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'):byte(k + 1)] = k end
C_EncodingUtil = { DecodeBase64 = function(s) local o, n, b = {}, 0, 0 for k = 1, #s do local v = B[s:byte(k)] if v then n = n << 6 | v; b = b + 6; if b >= 8 then b = b - 8; o[#o + 1] = string.char(n >> b & 255); n = n & ((1 << b) - 1) end end end return table.concat(o) end,
  DecompressString = function(s, m) w:write(string.pack('<I4B', #s, m == 0 and 1 or 0), s); w:flush(); local n = a:read('l'); local f = io.open(S .. '/out', 'rb'); local r = f:read('a'); f:close(); return r end }
local frames = {}
CreateFrame = function()
  local f = setmetatable({ shown = true, s = {} }, { __index = function() return function() end end })
  f.Show = function(self) self.shown = true end
  f.Hide = function(self) self.shown = false end
  f.SetScript = function(self, what, fn) self.s[what] = fn end
  frames[#frames + 1] = f
  return f
end
UnitFactionGroup = function() return 'Horde' end; local LEVEL = 0; UnitLevel = function() return LEVEL end; geterrorhandler = function() return error end
InCombatLockdown = function() return false end; UnitOnTaxi = InCombatLockdown; issecretvalue = InCombatLockdown
C_AddOns = { LoadAddOn = function(n) return LOAD(n) end, DoesAddOnExist = function() return true end, IsAddOnLoaded = function() return false end }; 
local timers, sleeping = {}, {}
C_Timer = { After = function(t, fn) timers[#timers + 1] = { at = GetTime() + t, fn = fn } end,
  NewTicker = function(_, fn) local t = { fn = fn }; t.Cancel = function() t.off = true end; sleeping[#sleeping + 1] = t; return t end }
local ME = {}
local function pump()
  for i = 1, #frames do local f = frames[i]; if f.shown and f.s.OnUpdate then f.s.OnUpdate(f, 0.016) end end
  local due = timers; timers = {}
  for _, t in ipairs(due) do if t.at <= GetTime() then t.fn() else timers[#timers + 1] = t end end
end
UnitPosition = function() return ME.x, ME.y, 0, ME.map end

-- The addon's code comes from the internet, so it runs without files, processes or the module loader.
local BOX = {}
-- In the game (Lua 5.1) there is no running coroutine outside of one; here there is, and the router would yield where it cannot.
local inside = setmetatable({ running = function() local c, main = coroutine.running(); if not main then return c end end }, { __index = coroutine })
for _, k in ipairs { 'assert', 'error', 'ipairs', 'next', 'pairs', 'pcall', 'xpcall', 'print', 'rawequal', 'rawget', 'rawlen', 'rawset', 'select', 'setmetatable',
  'getmetatable', 'tonumber', 'tostring', 'type', 'unpack', 'wipe', 'math', 'table', 'string', 'coroutine', 'bit', 'GetTime', 'debugprofilestop', 'GetTimePreciseSec',
  'Enum', 'C_EncodingUtil', 'CreateFrame', 'InCombatLockdown', 'UnitOnTaxi', 'issecretvalue', 'C_AddOns', 'C_Timer', 'UnitFactionGroup', 'UnitLevel', 'geterrorhandler', 'UnitPosition' } do BOX[k] = _G[k] end
BOX._G = BOX; BOX.coroutine = inside
local seen = {}
local function run(dir, f, name, ns) local h = assert(io.open(dir .. f, 'rb')); local s = h:read('a'); h:close(); assert(load(s, '@' .. f, 't', BOX))(name, ns) end
function LOAD(name)
  if seen[name] then return true end
  seen[name] = true
  local dir, ns = ROOT .. '/' .. name .. '/', {}
  local xml = io.open(dir .. 'Nav/Nav.xml')
  if xml then for l in xml:lines() do local f = l:match('file="([^"]+)"'); if f then run(dir, 'Nav/' .. f, name, ns) end end end
  for l in io.lines(dir .. name .. '.toc') do l = l:gsub('\r', ''):gsub('\\', '/'); if l:match('^[%w_]+/?.*%.lua$') then run(dir, l, name, ns) end end
  return true
end
LOAD(MAIN)
-- Terrain is asked the way another addon would ask it, with no options; the original with the options Terrain stands for.
local ours = MAIN == 'Terrain'
local P = assert(ours and BOX.Terrain or BOX.Polestar_NavEngine, 'no engine')
if ours then
  assert(not BOX.Terrain_NavEngine and not P.Available(99) and not BOX.Terrain_NavEngine, 'loads too early')
end
local OPTS = not ours and { waterWalking = false, walkLevel = 0, priceTerrain = true, profile = 'Horde', style = 'safest' } or nil
local WALKS = {
  { 'Razor Hill - Orgrimmar', 1, { 315, -4692 }, { 1629, -4373 } }, { 'Crossroads - Ratchet', 1, { -441, -2596 }, { -956, -3754 } },
  { 'Thunder Bluff - Bloodhoof', 1, { -1277, 122 }, { -2321, -378 } }, { 'Brill - Undercity', 0, { 2269, 244 }, { 1586, 239, -52 } },
  { 'Goldshire - Stormwind', 0, { -9464, 62 }, { -8833, 628 } }, { 'Senndal treehouse', 2991, { 4055.2, 1823 }, { 4062.5, 1801.5, 1020.2 } } }
for _, w in ipairs(WALKS) do
  local name, map, a, b = w[1], w[2], w[3], w[4]
  local ended, pts, why
  local ok, err = pcall(function()
    assert(P.Available(map), 'no map')
    P.Find(map, { x = a[1], y = a[2] }, { x = b[1], y = b[2], z = b[3], reach = b[3] and 10 }, function(p, w) ended, pts, why = true, p, w end, OPTS)
    for _ = 1, 100000 do if ended then break end pump() end
    if ours and pts then
      local e = pts[#pts]
      assert(why and why > 0, 'no yards')
      local near = false
      for _, z in ipairs(P.Floors(map, e.x, e.y)) do near = near or math.abs(z - e.z) < 2 end
      if not near then io.stderr:write(name, ': floor not listed\n') end
    end
  end)
  if not ok then pts, why = nil, err end
  if not ok or not pts then print(('%s\tnone\t%s %s'):format(name, tostring(pts), tostring(why))) else
    local len, sum = 0, 0
    for i = 1, #pts do local p, q = pts[i], pts[i + 1]; sum = (sum * 31 + math.floor(p.x * 10) + math.floor(p.y * 10) * 7 + math.floor((p.z or 0) * 10) * 13) % 1000000007
      if q then len = len + ((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2) ^ .5 end end
    print(('%s\t%.0f\t%d-%d'):format(name, len, #pts, sum))
  end
end
if not ours then return end

-- The functions the original does not have. Anything wrong here stops update.py.
local function say(...) io.stderr:write(string.format(...), '\n') end
local function wait(done) for _ = 1, 200000 do if done() then return end pump() end error('never answered') end
local E = BOX.Terrain_NavEngine
local searches, find = 0, E.Find
E.Find = function(...) searches = searches + 1; return find(...) end
local function get(map, a, b, opts) local r; P.Find(map, a, b, function(p, y) r = { p, y } end, opts); assert(not r, 'answered inside the call'); wait(function() return r end); return r[1], r[2] end

-- one search for the same question asked twice at once, asked again, and asked from a step away
local a, b = { x = -441, y = -2596 }, { x = -1200, y = -3100 }
local got, gone = {}, false
local t = os.clock()
for i = 1, 2 do P.Find(1, a, b, function(p) got[i] = p end) end
P.Cancel(P.Find(1, a, b, function() gone = true end))
wait(function() return got[1] and got[2] end)
local first = os.clock() - t
assert(got[1] == got[2] and searches == 1 and not gone, 'not shared')
t = os.clock()
assert(get(1, { x = -440, y = -2595 }, b) == got[1] and searches == 1, 'not kept')
say('same path again: %.1f ms, first time %.1f ms', (os.clock() - t) * 1000, first * 1000)
get(1, { x = -400, y = -2596 }, b); assert(searches == 2, 'far start reused')
get(1, a, b, { drops = true }); assert(searches == 3, 'other choices reused')
-- the last one to cancel stops the search, and the next question starts a new one
P.Cancel(P.Find(1, a, { x = -900, y = -3700 }, function() gone = true end)); for _ = 1, 50 do pump() end
assert(not gone and searches == 4, 'cancel'); assert(get(1, a, { x = -900, y = -3700 }) and searches == 5, 'after cancel')
-- the first to be answered cancels another who shares the search: no error, the first runs to its end, the third is still answered
local other, whole, third
P.Find(1, a, { x = -600, y = -2750 }, function() P.Cancel(other); whole = true end)
other = P.Find(1, a, { x = -600, y = -2750 }, function() gone = true end)
P.Find(1, a, { x = -600, y = -2750 }, function(p) third = p end)
wait(function() return third end); assert(whole and not gone, 'cancelled from a callback')
-- the player's level: a new level is a new question, opts.level wins, and strong players get shorter walks
searches = 0
local far = { { 0, -441, -2596 }, { 0, 1629, -4373 }, { 0, -2321, -378 }, { 0, 315, -4692 }, { 0, -1277, 122 } }
local weak, strong, shorter, longer, pairs_ = 0, 0, 0, 0, 0
for i = 1, #far do for j = i + 1, #far do
  local s, g = { x = far[i][2], y = far[i][3] }, { x = far[j][2], y = far[j][3] }
  LEVEL = 0; local _, l0 = get(1, s, g); LEVEL = 60; local _, l60 = get(1, s, g)
  assert(l0 and l60, 'level: no path'); pairs_ = pairs_ + 1; weak, strong = weak + l0, strong + l60
  if l60 < l0 - 20 then shorter = shorter + 1 elseif l60 > l0 + 20 then longer = longer + 1 end
end end
say('level: %d walks, %.0f yards at 0, %.0f at 60, %d shorter, %d longer', pairs_, weak, strong, shorter, longer)
assert(searches == pairs_ * 2 and strong < weak and shorter > longer, 'level does nothing')
local n = searches; LEVEL = 60; get(1, a, b); LEVEL = 10; get(1, a, b, { level = 60 }); assert(searches == n + 1, 'opts.level not used')
LEVEL = 0; searches = 5
local r; P.Find(99, a, b, function(p, why) r = { p, why } end); wait(function() return r end); assert(r[1] == nil and r[2] == 'nodata')

-- Nearest picks what one Find for each place would pick, with few and with many places
local places = { { x = -956, y = -3754 }, { x = -1200, y = -3100 }, { x = 315, y = -4692 }, { x = -600, y = -2700 }, { x = 99999, y = 99999 } }
local spots, seed = {}, 7
local function rnd(k) seed = (seed * 1103515245 + 12345) % 2147483648; return seed % k end
local right, cases, slow, quick = 0, 0, 0, 0
local function pick(from, list)
  local n; local t = os.clock(); P.Nearest(1, from, list, function(i, y, p) n = { i, y, p } end); wait(function() return n end); quick = quick + os.clock() - t
  local best, bestY; t = os.clock()
  for i, g in ipairs(list) do local p, y = get(1, { x = from.x, y = from.y + 0.01 }, g); if p and (not bestY or y < bestY) then best, bestY = i, y end end
  slow = slow + os.clock() - t
  cases = cases + 1
  if n[1] == best or best and n[1] and n[2] < bestY * 1.02 + 5 then right = right + 1 else say('  missed: %s %s, best %s %s', tostring(n[1]), tostring(n[2]), tostring(best), tostring(bestY)) end
  if n[1] then assert(#n[3] > 1 and math.abs(n[3][#n[3]].x - list[n[1]].x) < 15, 'path to another place') end
end
pick(a, places)
for _ = 1, 25 do
  local from, list = { x = -900 + rnd(1700), y = -4700 + rnd(2200) }, {}
  for i = 1, 12 do list[i] = { x = from.x - 700 + rnd(1400), y = from.y - 700 + rnd(1400) } end
  pick(from, list)
end
say('nearest: %d of %d right, %.0f ms each, one Find for each place %.0f ms', right, cases, quick / cases * 1000, slow / cases * 1000)
assert(right >= cases * 0.95, 'Nearest picks wrong')

-- many questions at once, one of them called off while it runs and one while it waits: every other one is answered
local left, bad = 0, nil
local function ask(x, y, off)
  local j = P.Find(1, a, { x = x, y = y }, function(p, why) assert(not off, 'called off'); left = left - 1; if not p then bad = why end end)
  if off then P.Cancel(j) else left = left + 1 end
end
ask(-450, -2900, true); ask(1629, -4373); ask(-300, -1800); ask(-2321, -378, true); ask(-1277, 122); ask(-600, -2750)
left = left + 1; P.Nearest(1, a, places, function(i) left = left - 1; assert(i == 4) end)
wait(function() return left == 0 end); assert(not bad, 'at once: ' .. tostring(bad))

-- a player walks each path to its end, lifts too: the way left only shrinks, and every lift is passed
local rides, swims = 0, 0
local function stroll(name, map, from, to)
  local pts, yards = get(map, from, to)
  local len = 0; for i = 2, #pts do len = len + ((pts[i].x - pts[i - 1].x) ^ 2 + (pts[i].y - pts[i - 1].y) ^ 2) ^ .5 end
  assert(math.abs(len - yards) < 0.01, 'yards')
  local where, hops, last, most, lifts = P.Follow(pts), 0, 1e9, 0, nil
  local clock = 0; local real = BOX.GetTime
  BOX.GetTime = function() return clock end
  local calls, spent = 0, 0
  local function at(x, y)
    clock = clock + 0.15
    local c = os.clock(); local s = where(x, y); spent, calls = spent + os.clock() - c, calls + 1
    if s.hop ~= lifts then if lifts then hops = hops + 1 end lifts = s.hop end
    most = math.max(most, s.off); assert(s.left <= last + 8, name .. ': went back ' .. s.left .. ' after ' .. last); last = s.left
    return s
  end
  local want = 0
  for i = 2, #pts do
    local p, q = pts[i - 1], pts[i]
    if q.rideFrom or q.cls == 4 and p.z - q.z > 4 then want = want + 1 end
    if q.rideFrom and type(q.boarding) == 'table' and tonumber(q.boarding.ride) then rides = rides + 1 end
    if q.cls == 2 and q.water then swims = swims + 1 end
    if q.rideFrom then for _ = 1, 80 do at(p.x, p.y) end end
    local len = ((q.x - p.x) ^ 2 + (q.y - p.y) ^ 2) ^ .5
    for k = 1, math.max(1, math.ceil(len)) do local f = k / math.max(1, math.ceil(len)); at(p.x + (q.x - p.x) * f, p.y + (q.y - p.y) * f) end
  end
  BOX.GetTime = real
  say('  %s: %d points, %.0f yards, %d of %d lifts and drops passed, at the end %.1f left, off at most %.1f, %.4f ms a look', name, #pts, yards, hops, want, last, most, spent / calls * 1000)
  assert(last < 3 and most < 12 and hops == want, name .. ': lost the path')
end
for _, w in ipairs(WALKS) do stroll(w[1], w[2], { x = w[3][1], y = w[3][2] }, { x = w[4][1], y = w[4][2], z = w[4][3], reach = w[4][3] and 10 }) end
say('  rides %d, swims %d', rides, swims)
assert(rides >= 2 and swims >= 1, '어디?가 읽는 길의 모양이 바뀌었습니다 (rideFrom, boarding.ride, cls, water). 어디?도 고쳐야 합니다')

-- opts.water: the walk over water is quicker, its shores are where the map has them, and Follow counts down to them
local function over(map, a, b, opts) local r; P.Find(map, a, b, function(p, y, w) r = { p, y, w } end, opts)
  wait(function() for k = 1, #sleeping do if not sleeping[k].off then sleeping[k].fn() end end return r end); return r[1], r[2], r[3] end
for _, q in ipairs { { 0, 515, 1620, 907, -413 }, { 1, 3550, -5303, 1477, -4863 }, { 1, 754, -4423, 2220, -6224 } } do
  local from, to = { x = q[2], y = q[3] }, { x = q[4], y = q[5] }
  local p0, y0, w0 = over(q[1], from, to)
  local p1, y1, w1 = over(q[1], from, to, { water = true })
  assert(p0 and p1 and p0 ~= p1, 'water: no path')
  local t0, t1 = (y0 - w0) / 7 + w0 / 4.7, y1 / 7
  assert(w1 > 300 and t1 < t0 - 30, 'water: not quicker')
  local sum, stretches = 0, 0
  for i = 2, #p1 do local a, b = p1[i - 1], p1[i]
    if b.water then sum = sum + ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) ^ .5; if not a.water then stretches = stretches + 1 end end end
  assert(math.abs(sum - w1) < 1, 'water: yards')
  local where, seen, last, s = P.Follow(p1), 0, nil, nil
  local on = 0
  for i = 2, #p1 do local a, b = p1[i - 1], p1[i]; local d = ((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) ^ .5; local n = math.max(1, math.ceil(d / 2))
    for k = 1, n do local f = (k - .5) / n; s = where(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f); if s.water == 0 then on = on + d / n end end end
  assert(math.abs(on - w1) < w1 * 0.05 + 15 and (not s.water or s.wide < 60), ('water: %.0f yards on water, Follow says %.0f'):format(w1, on))
  local again, _, w2 = over(q[1], from, to, { water = true }); assert(again == p1 and w2 == w1, 'water: not kept')
  say('  water: %.0f s and %.0f yards of swimming, over water %.0f s and %.0f yards in %d stretches', t0, w0, t1, w1, stretches)
end
local off = P.Find(1, { x = 754, y = -4423 }, { x = 2200, y = -6200 }, function() error('called off, but answered') end, { water = true })
for _ = 1, 3 do pump() end; P.Cancel(off); for _ = 1, 300 do pump(); for k = 1, #sleeping do if not sleeping[k].off then sleeping[k].fn() end end end

-- Height: the floor of a creature in a tree house, of one in a city below ground, and silence about strangers and other places
local h = P.Height(2991, 4062.5, 1801.5, { npc = 257554 }); assert(h and math.abs(h - 1020.2) < 3, 'height: tree house ' .. tostring(h))
assert(P.Height(2991, 4062.5, 1801.5, { npc = 1 }) == nil and P.Height(2991, 3300, 1800, { npc = 257554 }) == nil and P.Height(99, 0, 0, { npc = 257554 }) == nil, 'height: made up')

-- WayOut: from inside caves, a building and a city below ground to ground without a roof; 'outside' under the sky; called off while it works
local function wayout(map, x, y, z, off)
  local r, slowest = nil, 0
  local j = P.WayOut(map, { x = x, y = y, z = z }, function(p, w) assert(not r, 'answered twice'); r = { p, w } end)
  assert(not r, 'answered inside the call')
  local turn = 0
  wait(function()
    turn = turn + 1
    if off and turn == 2 then P.Cancel(j) end
    if off and turn > 300 then return true end
    for k = 1, #sleeping do if not sleeping[k].off then local c = os.clock(); sleeping[k].fn(); slowest = math.max(slowest, os.clock() - c) end end
    return r
  end)
  return r and r[1], r and r[2], slowest * 1000
end
for _, q in ipairs { { 'Fargodeep Mine', 0, -9809, 145, 15 }, { 'Jasperlode Mine', 0, -9106, -580, 60 }, { 'Goldshire inn', 0, -9462, 16, 57 }, { 'Undercity', 0, 1586, 239, -52 }, { 'Skull Rock', 1, 1481, -4796, 12 } } do
  local pts, yards, slowest = wayout(q[2], q[3], q[4], q[5])
  assert(pts, q[1] .. ': ' .. tostring(yards))
  local e = pts[#pts]
  local again, more = wayout(q[2], e.x, e.y, e.z)
  assert(not again and more == 'outside', q[1] .. ': the way out ends under a roof')
  local blind, about = wayout(q[2], q[3], q[4])
  say('  out of %s: %.0f yards, without a height %s, slowest frame %.1f ms', q[1], yards, blind and ('%.0f'):format(about) or about, slowest)
  assert(blind and slowest < 50, q[1] .. ': no height, or too slow')
end
local pts, why = wayout(1, -441, -2596); assert(not pts and why == 'outside', 'a roof over the Crossroads')
pts, why = wayout(99, 0, 0); assert(not pts and why == 'nodata')
assert(not wayout(0, 1586, 239, -52, true), 'WayOut called off, but answered')

-- The other faction's towns: the fourth value says which a path goes through, and whether it starts or ends in one. The path is not changed.
do
  local function ans(start)
    local r; start(function(...) r = { ... } end)
    wait(function() for k = 1, #sleeping do if not sleeping[k].off then sleeping[k].fn() end end return r end)
    return r
  end
  local function walk(map, a, b, opts) return ans(function(d) P.Find(map, a, b, d, opts) end) end
  local function told(towns)
    local o = {}
    for i, t in ipairs(towns) do o[i] = t.name .. ' ' .. t.area .. (t.start and ' start' or '') .. (t.goal and ' goal' or '') end
    return table.concat(o, ', ')
  end
  local function is(towns, want, what) assert(type(towns) == 'table' and told(towns) == want, what .. ': ' .. (towns and told(towns) or 'no towns')) end
  local function ally() return { faction = 'Alliance' } end
  local cross, ratchet = { x = -441, y = -2596 }, { x = -956, y = -3754 }
  local r = walk(1, cross, ratchet, ally())
  is(r[4], 'The Crossroads 380 start', 'town: start')
  local own = walk(1, cross, ratchet)
  is(own[4], '', 'town: my own'); assert(r[1] ~= own[1], 'town: factions share a path')
  local back = walk(1, ratchet, cross, ally())
  is(back[4], 'The Crossroads 380 goal', 'town: goal')
  is(walk(1, { x = -522, y = -4442 }, { x = -732, y = -4652 }, ally())[4], 'Valley of Trials 363', 'town: passing')
  -- four pieces of one town come out as one
  is(walk(0, { x = -4204, y = -2336 }, { x = -4694, y = -2826 })[4], 'Dun Algaz 836', 'town: pieces')
  -- a walk that stays indoors has no list from the router
  is(walk(0, { x = -4848, y = -883, z = 501.66 }, { x = -4841, y = -861, z = 501.9 })[4], 'Ironforge 1537 start goal', 'town: indoors')
  -- kept, and asked twice at once
  local again = walk(1, cross, ratchet, ally())
  assert(again[1] == r[1] and again[4] == r[4], 'town: not kept')
  local two = {}
  for i = 1, 2 do P.Find(1, { x = -445, y = -2600 }, ratchet, function(_, _, _, t) two[i] = t end, { faction = 'Alliance', level = 2 }) end
  wait(function() return two[1] and two[2] end); assert(two[1] == two[2], 'town: not shared')
  is(two[1], 'The Crossroads 380 start', 'town: shared')
  local wade = walk(1, cross, ratchet, { faction = 'Alliance', water = true })
  is(wade[4], 'The Crossroads 380 start', 'town: water')
  local near = ans(function(d) P.Nearest(1, cross, { ratchet, { x = 315, y = -4692 } }, d, ally()) end)
  assert(near[1] == 1, 'town: nearest'); is(near[5], 'The Crossroads 380 start', 'town: Nearest')
  local out = ans(function(d) P.WayOut(0, { x = -9462, y = 16, z = 57 }, d) end)
  is(out[4], 'Goldshire 87 start goal', 'town: WayOut')
  -- no faction, and no path
  BOX.UnitFactionGroup = function() return 'Neutral' end
  is(walk(1, { x = -449, y = -2604 }, ratchet)[4], '', 'town: no faction')
  BOX.UnitFactionGroup = UnitFactionGroup
  assert(walk(99, cross, ratchet)[4] == nil, 'town: towns without a path')
  -- the client's name when it has one
  for k, q in ipairs { { function(id) return 'area ' .. id end, 'area 380' }, { function() end, 'The Crossroads' }, { function() return '' end, 'The Crossroads' } } do
    BOX.C_Map = { GetAreaInfo = q[1] }
    is(walk(1, cross, ratchet, { faction = 'Alliance', level = 10 + k })[4], q[2] .. ' 380 start', 'town: name')
  end
  -- a fault while the names are looked up costs the names, not the path
  local handler, heard = BOX.geterrorhandler, 0
  BOX.geterrorhandler = function() return function() heard = heard + 1 end end
  BOX.C_Map = { GetAreaInfo = function() error('no names') end }
  local bare = walk(1, cross, ratchet, { faction = 'Alliance', level = 14 })
  BOX.geterrorhandler = handler
  assert(bare[1] and heard == 1, 'town: a fault lost the path'); is(bare[4], '', 'town: fault')
  BOX.C_Map = nil
  -- against the ground: every few yards along the path, which town is here?
  for _, q in ipairs { { 1, 315, -4692, -2321, -378 }, { 0, 2269, 244, -600, -600 }, { 1, -1277, 122, -441, -2596 }, { 0, -4204, -2336, -4694, -2826 } } do
    for _, faction in ipairs { 'Alliance', 'Horde' } do
      local res = walk(q[1], { x = q[2], y = q[3] }, { x = q[4], y = q[5] }, { faction = faction })
      local pts, towns, there, listed = res[1], res[4], {}, {}
      assert(pts, 'town: no path')
      for i = 2, #pts do
        local u, v = pts[i - 1], pts[i]
        local n = v.rideFrom == u and 0 or math.max(1, math.ceil(((v.x - u.x) ^ 2 + (v.y - u.y) ^ 2) ^ .5 / 4))
        for k = 0, n do
          local f = n > 0 and k / n or 1
          local _, name = BOX.Terrain_NavEngine.HubAt(q[1], u.x + (v.x - u.x) * f, u.y + (v.y - u.y) * f, faction)
          if name then there[name] = true end
        end
      end
      for _, t in ipairs(towns) do assert(not listed[t.name], 'town: twice'); listed[t.name] = true end
      for name in pairs(there) do assert(listed[name], 'town: missed ' .. name) end
      -- a path that only clips the edge of a town can slip between two looks
      for name in pairs(listed) do if not there[name] then say('  town listed but not seen on the way: %s', name) end end
    end
  end
  say('towns: told')
end

-- Guide: finds, leads, finds again after the player leaves the path, says so on another continent, and stops
searches = 0
ME.x, ME.y, ME.map = -441, -2596, 1
local clock, step, why, count = 0, nil, nil, 0
BOX.GetTime = function() return clock end
local g = P.Guide(1, { x = -1200, y = -3100 }, function(s, w) step, why, count = s, w, count + 1 end)
local tick = sleeping[#sleeping]
local function go(k) for _ = 1, k do clock = clock + 0.1; if not tick.off then tick.fn() end for _ = 1, 400 do pump() end end end
tick.fn(); assert(why == 'finding', 'no word while finding')
for _ = 1, 200 do if step then break end go(1) end
assert(step and step.left > 500, 'no path')
for _ = 1, 3000 do
  local dx, dy = step.x - ME.x, step.y - ME.y; local d = (dx * dx + dy * dy) ^ .5
  if step.left < 3 then break end
  ME.x, ME.y = ME.x + dx / d * math.min(d, 2), ME.y + dy / d * math.min(d, 2); clock = clock + 0.1; tick.fn(); pump()
end
assert(step.left < 3, 'did not arrive: ' .. step.left)
ME.x, ME.y = -900, -2900; go(60); assert(step and step.off < 25, 'no new path')
ME.map = 0; go(1); assert(not step and why == 'otherplace')
ME.map = 1; go(2); assert(step, 'did not come back')
P.Cancel(g); local c = count; go(5); assert(count == c and tick.off, 'still going')
say('guide: led all the way, %d searches', searches)

-- Guide in combat, before the router is loaded: asks once, and again as soon as the fight is over, also when it ended before the answer.
-- Finding nothing out of combat still waits half a minute.
local router, calm, asks, plain = BOX.Terrain_NavEngine, BOX.InCombatLockdown, 0, P.Find
local function fight() return true end
P.Find = function(...) asks = asks + 1; return plain(...) end
local function blind(combat)
  BOX.Terrain_NavEngine, BOX.InCombatLockdown = nil, combat
  ME.x, ME.y, ME.map, step, why, asks = -441, -2596, 1, nil, nil, 0
  g = P.Guide(1, { x = -1200, y = -3100 }, function(s, w) step, why = s, w end)
  tick = sleeping[#sleeping]
  tick.fn(); assert(asks == 1, 'did not ask')
end
local function over() BOX.Terrain_NavEngine, BOX.InCombatLockdown = router, calm; go(20) end
blind(fight); go(50); assert(why == 'nodata' and asks == 1, 'combat: asked ' .. asks .. ' times')
over(); assert(step, 'combat: still waiting after the fight'); P.Cancel(g)
blind(fight); over(); assert(step, 'combat over before the answer: still waiting'); P.Cancel(g)
blind(calm); go(250); assert(why == 'nodata' and asks == 1, 'no path: did not wait'); go(70); assert(asks == 2, 'no path: never asked again')
P.Cancel(g)
P.Find = function(_, _, _, done) asks = asks + 1; C_Timer.After(0, function() done(nil, 'unreachable') end); return {} end
blind(fight); over(); assert(why == 'unreachable' and asks == 1, 'no way there: asked again after the fight'); P.Cancel(g)
P.Find = plain
say('guide: goes on as soon as the fight is over')
