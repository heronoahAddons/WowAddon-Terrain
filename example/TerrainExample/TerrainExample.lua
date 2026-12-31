-- The smallest useful addon on Terrain: put a pin on the world map, and a line of text leads you there. Take the pin away to stop.
-- 지형 엔진으로 만든 가장 작은 애드온: 월드맵에 핀을 찍으면 글자가 그곳까지 안내해요. 핀을 지우면 멈춰요.

local text = UIParent:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
text:SetPoint('TOP', 0, -160)

local ARRIVED = 5 -- yards / 야드
local guide

local function stop(why)
  Terrain.Cancel(guide)
  guide = nil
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
  else
    text:SetFormattedText('%s, %d yards', turn(step), step.left)
  end
end

local events = CreateFrame('Frame')
events:RegisterEvent('USER_WAYPOINT_UPDATED')
events:SetScript('OnEvent', function()
  stop()
  local pin = C_Map.GetUserWaypoint()
  if not pin then return end
  local map, x, y = Terrain.FromMap(pin.uiMapID, pin.position.x, pin.position.y)
  if map then guide = Terrain.Guide(map, { x = x, y = y }, onStep) end
end)
