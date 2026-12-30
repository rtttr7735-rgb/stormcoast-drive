--[[
	Кража. Вор держит кнопку у чужой ёлки, хватает её и бежит к себе.
	Донёс до своей базы — ёлка его. Ударили, умер или вышел — ёлка сразу
	возвращается к хозяину.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bases = require(script.Parent.Bases)
local Config = require(ReplicatedStorage.Config)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Status = require(script.Parent.Status)
local Trees = require(script.Parent.Trees)
local Util = require(ReplicatedStorage.Util)

local Stealing = {}

local MAX_JUMP = 40 -- дальше этого за один шаг проверки вор честно не убежит

local loads = {} -- [вор] = { base, slot, model, position }

function Stealing.isCarrying(player)
	return loads[player] ~= nil
end

-- Кто сейчас несёт ёлку с этого места
function Stealing.thiefOf(slot)
	for thief, load in loads do
		if load.slot == slot then
			return thief
		end
	end
	return nil
end

local function attach(thief, root, base, slot)
	local cframe = root.CFrame * CFrame.new(0, 2.6, 0)
	local model = Trees.create(slot.id, slot.mutation, "Carried", { cframe = cframe, base = base.index })
	local weld = Instance.new("Weld")
	weld.Name = "CarryWeld"
	weld.Part0 = root
	weld.Part1 = model.PrimaryPart
	weld.C0 = CFrame.new(0, 2.6, 0)
	weld.Parent = model.PrimaryPart
	model.PrimaryPart.Anchored = false
	model:SetAttribute("Thief", thief.UserId)
	return model
end

function Stealing.start(thief, base, slot)
	local root, humanoid = Util.body(thief)
	local home = Bases.of(thief)
	if not root or not home or loads[thief] or Status.isStunned(thief) then
		return
	end
	if Bases.isLocked(base) then
		Net.toast(thief, "🔒 База закрыта", "bad")
		return
	end
	if not Bases.contains(base, root.Position, 0) then
		Net.toast(thief, "Через стену не украсть — зайди через ворота", "bad")
		return
	end
	if not Bases.freeSlot(home) then
		Net.toast(thief, "Дома нет места! Продай одну из своих ёлок", "bad")
		return
	end

	humanoid:UnequipTools()
	Status.show(thief)
	Bases.markStolen(base, slot)
	loads[thief] = {
		base = base,
		slot = slot,
		position = root.Position,
		model = attach(thief, root, base, slot),
	}
	Status.setCarrying(thief, true)
	local name = Config.nameOf(slot.id, slot.mutation)
	Net.toast(thief, `😈 У тебя {name}! Беги на свою базу!`, "good")
	Net.send(base.owner, "alarm", thief.DisplayName, name)
end

local function stop(thief)
	local load = loads[thief]
	loads[thief] = nil
	Trees.remove(load.model)
	Status.setCarrying(thief, false)
	return load
end

-- Ёлка возвращается хозяину. Возвращает false, если нести было нечего.
function Stealing.giveBack(thief)
	if not loads[thief] then
		return false
	end
	local load = stop(thief)
	local name = Config.nameOf(load.slot.id, load.slot.mutation)
	Bases.put(load.base, load.slot, load.slot.id, load.slot.mutation)
	Net.toast(load.base.owner, `✅ {name} вернулась на место`, "good")
	Net.toast(thief, `{name} вернулась к хозяину`, "bad")
	return true
end

-- Вернуть всё, что сейчас уносят с этой базы
function Stealing.returnAllTo(base)
	for thief, load in table.clone(loads) do
		if load.base == base then
			Stealing.giveBack(thief)
		end
	end
end

-- Хозяин закрыл базу, пока вор внутри: ёлка остаётся дома
Bases.onEject = function(player, base)
	if loads[player] and loads[player].base == base then
		Stealing.giveBack(player)
	end
end

local function deliver(thief, home)
	local free = Bases.freeSlot(home)
	if not free then
		Stealing.giveBack(thief)
		return
	end
	local load = stop(thief)
	local id, mutation = load.slot.id, load.slot.mutation
	local name = Config.nameOf(id, mutation)
	Bases.clear(load.base, load.slot)
	Bases.put(home, free, id, mutation)

	local profile = PlayerData.get(thief)
	if profile then
		profile.steals += 1
	end
	PlayerData.discover(thief, id)
	PlayerData.refresh(thief)
	Net.toast(thief, `🎄 {name} теперь твоя!`, "good")
	Net.send(thief, "stolen")
	Net.toast(load.base.owner, `😭 {thief.DisplayName} украл твою ёлку: {name}`, "bad")
end

Util.every(0.2, function()
	for thief, load in table.clone(loads) do
		local root = Util.body(thief)
		local home = Bases.of(thief)
		if not root or not home then
			Stealing.giveBack(thief)
			continue
		end
		local moved = (root.Position - load.position).Magnitude
		load.position = root.Position
		if moved > MAX_JUMP and not Status.wasTeleported(thief) then
			Stealing.giveBack(thief)
		elseif Bases.contains(home, root.Position, 0) then
			deliver(thief, home)
		end
	end
end)

return Stealing
