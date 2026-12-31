--[[ Состояние игрока: скорость, оглушение, ускорение, невидимость, несёт ли он ёлку. ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config)
local Util = require(ReplicatedStorage.Util)

local Status = {}

local states = {}

local function stateOf(player)
	local state = states[player]
	if not state then
		state = { stunnedUntil = 0, safeUntil = 0, boostUntil = 0, boost = 1, movedAt = 0, carrying = false }
		states[player] = state
	end
	return state
end

-- Игрок вышел
function Status.forget(player)
	states[player] = nil
end

-- Пересчитать скорость. Вызывается при каждом изменении и ещё несколько раз в секунду,
-- поэтому оглушение и ускорение заканчиваются сами.
function Status.refresh(player)
	local _, humanoid = Util.body(player)
	if not humanoid then
		return
	end
	local state = stateOf(player)
	local now = os.clock()
	local stunned = now < state.stunnedUntil
	local speed = Config.WalkSpeed
	if stunned then
		speed = 0
	elseif state.carrying then
		speed = Config.CarrySpeed
	elseif now < state.boostUntil then
		speed *= state.boost
	end
	humanoid.WalkSpeed = speed
	humanoid.UseJumpPower = true
	humanoid.JumpPower = if stunned then 0 else 50
end

Util.every(0.2, function()
	for _, player in Players:GetPlayers() do
		Status.refresh(player)
	end
end)

function Status.isStunned(player)
	return os.clock() < stateOf(player).stunnedUntil
end

-- Оглушить. Сразу после этого игрока недолго нельзя оглушить снова, чтобы его не «запинали».
function Status.stun(player, seconds)
	local state = stateOf(player)
	local now = os.clock()
	if now < state.safeUntil then
		return false
	end
	state.stunnedUntil = now + seconds
	state.safeUntil = now + seconds + 1.5
	state.boostUntil = 0
	Status.refresh(player)
	return true
end

function Status.boost(player, multiplier, seconds)
	local state = stateOf(player)
	state.boost = multiplier
	state.boostUntil = os.clock() + seconds
	Status.refresh(player)
end

function Status.setCarrying(player, carrying)
	stateOf(player).carrying = carrying
	player:SetAttribute("Carrying", carrying)
	Status.refresh(player)
end

---------------------------------------------------------------- НЕВИДИМОСТЬ

local function setVisible(character, visible)
	for _, item in character:GetDescendants() do
		if item:IsA("BasePart") or item:IsA("Decal") then
			if visible then
				-- прячем и показываем только то, что спрятали сами
				local shown = item:GetAttribute("Shown")
				if shown then
					item.Transparency = shown
					item:SetAttribute("Shown", nil)
				end
			elseif item.Transparency < 1 then
				item:SetAttribute("Shown", item.Transparency)
				item.Transparency = 1
			end
		end
	end
	character:SetAttribute("Hidden", not visible)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = if visible then Enum.HumanoidDisplayDistanceType.Viewer else Enum.HumanoidDisplayDistanceType.None
	end
end

function Status.show(player)
	local character = player.Character
	if character and character:GetAttribute("Hidden") then
		setVisible(character, true)
	end
end

function Status.hide(player, seconds)
	local _, humanoid = Util.body(player)
	local character = player.Character
	if humanoid and not character:GetAttribute("Hidden") then
		humanoid:UnequipTools()
		setVisible(character, false)
		task.delay(seconds, function()
			if player.Character == character then
				Status.show(player)
			end
		end)
	end
end

---------------------------------------------------------------- ПЕРЕНОС

-- Перенести игрока. Отметка времени нужна, чтобы защита от телепортов не приняла это за взлом.
function Status.teleport(player, cframe)
	local root = Util.body(player)
	if root then
		stateOf(player).movedAt = os.clock()
		root.AssemblyLinearVelocity = Vector3.zero
		player.Character:PivotTo(cframe)
	end
end

function Status.wasTeleported(player)
	return os.clock() - stateOf(player).movedAt < 1
end

return Status
