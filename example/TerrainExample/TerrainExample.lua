-- Everything starts with /terrain, so this addon takes one command and leaves the others alone.
--   /terrain walk    put a pin on the world map first, then follow the text
--   /terrain water   the same for a player who can walk on water, with the shores
--   /terrain out     inside a cave or a building: the way outside
--   /terrain stop    stop
-- Making your own addon from this? Use your addon's name in place of /terrain.
--
-- 명령어는 모두 /terrain 으로 시작해요. 다른 애드온이 쓸 말을 빼앗지 않으려고 하나만 써요.
--   /terrain walk    월드맵에 핀을 먼저 찍고, 나오는 글자를 따라가세요
--   /terrain water   물 위를 걸을 수 있을 때의 길과 물가를 보여 줘요
--   /terrain out     동굴이나 건물 안에서 밖으로 안내해요
--   /terrain stop    멈춰요
-- 이 파일로 내 애드온을 만들 때는 /terrain 대신 내 애드온 이름을 쓰세요.

local text = UIParent:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
text:SetPoint('TOP', 0, -160)

local ARRIVED = 5 -- yards / 야드
local job, ticker -- what is running now / 지금 하는 안내

local function stop(why)
  Terrain.Cancel(job)
  if ticker then ticker:Cancel() end
  job, ticker = nil, nil
  text:SetText(why or '')
end

-- x grows north and y grows west, and GetPlayerFacing counts from north towards west, so the two fit together as they are.
-- x 는 북쪽, y 는 서쪽으로 커지고 GetPlayerFacing 도 북쪽에서 서쪽으로 돌아서 그대로 빼면 돼요.
local function turn(step)
  local facing = GetPlayerFacing()
  local x, y = UnitPosition('player')
  if not facing or not x then return '' end
  local angle = (math.atan2(step.y - y, step.x - x) - facing + math.pi) % (2 * math.pi) - math.pi
  if math.abs(angle) < 0.4 then return 'straight on' end
  if math.abs(angle) > 2.6 then return 'turn around' end
  return angle > 0 and 'left' or 'right'
end

local function onStep(step, why)
  if not step then
    text:SetText(why == 'finding' and 'Looking for a path...' or 'No path: ' .. tostring(why))
  elseif step.left < ARRIVED then
    stop('You are there!')
  elseif step.hop and step.hop.away < 20 then
    text:SetText((step.hop.lift and 'Take the lift ' or 'Jump ') .. (step.hop.up and 'up' or 'down'))
  elseif step.water and step.wide > 10 then
    text:SetFormattedText(step.water > 0 and '%s, %d yards, water in %d' or '%s, %d yards, on water', turn(step), step.left, step.water)
  else
    text:SetFormattedText('%s, %d yards', turn(step), step.left)
  end
end

local commands = {}

function commands.walk(opts)
  local pin = C_Map.GetUserWaypoint()
  if not pin then return print('Put a pin on the map first. / 지도에 핀을 먼저 찍어 주세요.') end
  local map, x, y = Terrain.FromMap(pin.uiMapID, pin.position.x, pin.position.y)
  if not map then return print('This map has no paths. / 이 지도에서는 길을 찾을 수 없어요.') end
  job = Terrain.Guide(map, { x = x, y = y }, onStep, opts)
end

function commands.water() commands.walk({ water = true }) end

function commands.out()
  local x, y, _, map = UnitPosition('player')
  if not x then return print('Not here. / 여기에서는 안 돼요.') end
  text:SetText('Looking for the way out...')
  job = Terrain.WayOut(map, { x = x, y = y }, function(points, why)
    if not points then return stop(why == 'outside' and 'You are outside.' or 'No way out: ' .. tostring(why)) end
    local where = Terrain.Follow(points)
    ticker = C_Timer.NewTicker(0.1, function()
      local px, py = UnitPosition('player')
      if px then onStep(where(px, py)) end
    end)
  end)
end

function commands.stop() end -- every command stops what was running first / 어떤 명령이든 하던 안내를 먼저 멈춰요

SLASH_TERRAIN1 = '/terrain'
SlashCmdList.TERRAIN = function(msg)
  local command = commands[msg:lower():match('%a+')]
  if not command then
    return print('/terrain walk · water · out · stop')
  end
  stop()
  command()
end
