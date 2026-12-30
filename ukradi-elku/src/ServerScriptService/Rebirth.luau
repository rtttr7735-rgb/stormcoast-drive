--[[ Перерождение: отдать деньги и ёлки за вечный множитель. Условия — в Config.Rebirths. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bases = require(script.Parent.Bases)
local Config = require(ReplicatedStorage.Config)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Stealing = require(script.Parent.Stealing)
local Util = require(ReplicatedStorage.Util)

local Rebirth = {}

-- Сколько на базе ёлок этой редкости или выше
local function countTrees(base, rarityId)
	local need, count = Config.RarityById[rarityId].order, 0
	for _, slot in base.slots do
		if slot.state == "idle" and Config.RarityById[Config.TreeById[slot.id].rarity].order >= need then
			count += 1
		end
	end
	return count
end

function Rebirth.try(player)
	local profile = PlayerData.get(player)
	local base = Bases.of(player)
	local step = profile and Config.Rebirths[profile.rebirths + 1]
	if not base or not step then
		return false
	end
	if profile.money < step.cost then
		Net.toast(player, `Для перерождения нужно {Util.money(step.cost)}`, "bad")
		return false
	end
	if countTrees(base, step.need.rarity) < step.need.count then
		local rarity = Config.RarityById[step.need.rarity].name
		Net.toast(player, `Поставь на базу {Util.plural(step.need.count, "ёлку", "ёлки", "ёлок")} ({rarity} или реже)`, "bad")
		return false
	end

	Stealing.giveBack(player)
	Stealing.returnAllTo(base)
	for _, slot in base.slots do
		Bases.clear(base, slot)
	end
	profile.rebirths += 1
	profile.money = step.money
	PlayerData.refresh(player)
	Bases.setSlotCount(base, Config.slotsFor(profile.rebirths))
	Net.send(player, "rebirth", profile.rebirths)
	Net.sendAll("toast", `⭐ {player.DisplayName}: перерождение {profile.rebirths}!`)
	return true
end

Net.on("rebirth", Rebirth.try)

return Rebirth
