-- Put a pin on the world map, type /walk, and follow the text. Type /walk again to stop.
-- /walk water shows the way for a player who can walk on water, with the shores.
-- Inside a cave or a building, /wayout leads you outside.
-- 월드맵에 핀을 찍고 /walk 를 입력한 뒤 글자를 따라가세요. 다시 입력하면 멈춰요.
-- /walk water 는 물 위를 걸을 수 있을 때의 길과 물가를 보여 줘요.
-- 동굴이나 건물 안에서 /wayout 을 입력하면 밖으로 안내해요.

local text = UIParent:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
text:SetPoint('TOP', 0, -160)

local ARRIVED = 5 -- yards / 야드
local guide, leaving -- what /walk and /wayout are doing / 지금 하는 안내

local function stop(why)
  Terrain.Cancel(guide)
  if leaving then
    Terrain.Cancel(leaving.job)
    if leaving.ticker then leaving.ticker:Cancel() end
  end
  guide, leaving = nil, nil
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

SLASH_TERRAINEXAMPLE1 = '/walk'
SlashCmdList.TERRAINEXAMPLE = function(msg)
  if guide or leaving then return stop() end
  local pin = C_Map.GetUserWaypoint()
  if not pin then return print('Put a pin on the map first. / 지도에 핀을 먼저 찍어 주세요.') end
  local map, x, y = Terrain.FromMap(pin.uiMapID, pin.position.x, pin.position.y)
  if not map then return print('This map has no paths. / 이 지도에서는 길을 찾을 수 없어요.') end
  guide = Terrain.Guide(map, { x = x, y = y }, onStep, { water = msg == 'water' })
end

SLASH_TERRAINWAYOUT1 = '/wayout'
SlashCmdList.TERRAINWAYOUT = function()
  if guide or leaving then return stop() end
  local x, y, _, map = UnitPosition('player')
  if not x then return print('Not here. / 여기에서는 안 돼요.') end
  leaving = {}
  text:SetText('Looking for the way out...')
  leaving.job = Terrain.WayOut(map, { x = x, y = y }, function(points, why)
    if not points then return stop(why == 'outside' and 'You are outside.' or 'No way out: ' .. tostring(why)) end
    local where = Terrain.Follow(points)
    leaving.ticker = C_Timer.NewTicker(0.1, function()
      local px, py = UnitPosition('player')
      if px then onStep(where(px, py)) end
    end)
  end)
end
