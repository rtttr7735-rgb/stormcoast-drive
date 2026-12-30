--[[ Удары: поиск целей перед игроком, отбрасывание и оглушение. ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(script.Parent.Net)
local Status = require(script.Parent.Status)
local Stealing = require(script.Parent.Stealing)
local Util = require(ReplicatedStorage.Util)

local Combat = {}

-- Кого можно бить, кроме игроков (снеговики): [деталь] = function(from, stun, attacker)
local dummies = {}

function Combat.addDummy(part, onHit)
	dummies[part] = onHit
end

function Combat.removeDummy(part)
	dummies[part] = nil
end

local walls = RaycastParams.new()
walls.FilterType = Enum.RaycastFilterType.Include
walls.RespectCanCollide = true

-- Нет ли между точками стены базы или закрытых ворот
local function isClear(from, to)
	walls.FilterDescendantsInstances = { workspace.Map.Bases }
	return workspace:Raycast(from, to - from, walls) == nil
end

-- Сбить игрока с ног. Если он нёс ёлку, она вернётся к хозяину.
-- attacker — кто ударил (или nil). Возвращает false, если игрока сейчас нельзя оглушить.
function Combat.knock(victim, from, power, stun, attacker)
	local root = Util.body(victim)
	if not root or not Status.stun(victim, stun) then
		return false
	end
	local away = (root.Position - from) * Vector3.new(1, 0, 1)
	away = if away.Magnitude > 0.1 then away.Unit else root.CFrame.LookVector
	Net.send(victim, "knock", away * power + Vector3.new(0, power * 0.6, 0), stun)
	if Stealing.giveBack(victim) and attacker then
		Net.toast(attacker, `💥 Вор {victim.DisplayName} уронил ёлку!`, "good")
	end
	return true
end

--[[
	Цели перед игроком, ближайшие первыми.
	reach — как далеко, aim — насколько точно надо смотреть на цель:
	0 — всё, что спереди, 0.9 — только узкая полоса.
]]
function Combat.findTargets(attacker, reach, aim)
	local root = Util.body(attacker)
	local found = {}
	if not root then
		return found
	end
	local look = root.CFrame.LookVector

	local function check(part, hit)
		local offset = (part.Position - root.Position) * Vector3.new(1, 0, 1)
		local distance = offset.Magnitude
		if distance <= reach and (distance < 3 or offset.Unit:Dot(look) >= aim) and isClear(root.Position, part.Position) then
			table.insert(found, { part = part, distance = distance, hit = hit })
		end
	end

	for _, player in Players:GetPlayers() do
		local body = Util.body(player)
		if body and player ~= attacker then
			check(body, function(from, power, stun)
				return Combat.knock(player, from, power, stun, attacker)
			end)
		end
	end
	for part, onHit in dummies do
		check(part, function(from, _, stun)
			return onHit(from, stun, attacker)
		end)
	end
	table.sort(found, function(a, b)
		return a.distance < b.distance
	end)
	return found
end

-- Снеговики рядом с точкой (для ловушек)
function Combat.dummiesNear(position, radius)
	local found = {}
	for part, onHit in dummies do
		if ((part.Position - position) * Vector3.new(1, 0, 1)).Magnitude <= radius then
			table.insert(found, onHit)
		end
	end
	return found
end

return Combat
