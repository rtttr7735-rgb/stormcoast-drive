--[[ Лента: какие ёлки выезжают и как их покупают. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bases = require(script.Parent.Bases)
local Config = require(ReplicatedStorage.Config)
local Events = require(script.Parent.Events)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Stealing = require(script.Parent.Stealing)
local Trees = require(script.Parent.Trees)
local Util = require(ReplicatedStorage.Util)

local Conveyor = {}

local ANNOUNCE_FROM = Config.RarityById.mythic.order -- о таких и более редких сообщаем всем

local byRarity = {}
for _, tree in Config.Trees do
	byRarity[tree.rarity] = byRarity[tree.rarity] or {}
	table.insert(byRarity[tree.rarity], tree.id)
end

---------------------------------------------------------------- ЧТО ВЫЕДЕТ

local guaranteed = {}
for _, rule in Config.Belt.Guaranteed do
	table.insert(guaranteed, { rarity = rule.rarity, every = rule.every, at = os.clock() + rule.every })
end

local function rollRarity()
	-- если пришло время гарантированной ёлки, едет она
	for _, rule in guaranteed do
		if os.clock() >= rule.at then
			rule.at = os.clock() + rule.every
			return rule.rarity
		end
	end
	local weights = {}
	for _, rarity in Config.Rarities do
		if byRarity[rarity.id] then
			weights[rarity.id] = rarity.weight * (if rarity.order > 1 then Events.luck() else 1)
		end
	end
	return Util.pick(weights)
end

local function rollMutation()
	local roll = math.random()
	for _, mutation in Config.Mutations do
		roll -= mutation.chance * Events.mutationBoost(mutation.id)
		if roll < 0 then
			return mutation.id
		end
	end
	return nil
end

-- Случайная ёлка этой редкости
function Conveyor.randomTree(rarityId)
	local list = byRarity[rarityId]
	return list[math.random(#list)]
end

---------------------------------------------------------------- ПОКУПКА

local function buy(player, model, id, mutation)
	local profile = PlayerData.get(player)
	local base = Bases.of(player)
	if not profile or not base then
		return
	end
	local price = Config.TreeById[id].price
	if Stealing.isCarrying(player) then
		Net.toast(player, "Сначала донеси украденную ёлку", "bad")
		return
	end
	local slot = Bases.freeSlot(base)
	if not slot then
		Net.toast(player, "На базе нет места! Продай ёлку или переродись", "bad")
		return
	end
	if not PlayerData.spend(player, price) then
		Net.toast(player, `Не хватает {Util.money(price - profile.money)}`, "bad")
		return
	end
	local position = Trees.position(model)
	Trees.remove(model)
	Bases.send(base, slot, id, mutation, position)
	Net.send(player, "bought")
	Net.toast(player, `🎄 {Config.nameOf(id, mutation)} скачет к тебе на базу!`, "good")
	PlayerData.discover(player, id)
end

---------------------------------------------------------------- ЛЕНТА

local points

-- headStart — сколько шагов ёлка «уже проехала»
function Conveyor.spawn(id, mutation, headStart)
	local model = Trees.create(id, mutation, "Belt", {
		cframe = CFrame.new(points[1]),
		prompt = {
			action = `Купить за {Util.money(Config.TreeById[id].price)}`,
			hold = 0.25,
			distance = 12,
			triggered = function(player, tree)
				if tree.Parent then -- вдруг кто-то купил её мгновением раньше
					buy(player, tree, id, mutation)
				end
			end,
		},
	})
	Trees.follow(model, points, Config.Belt.Speed, Trees.remove, headStart)

	local rarity = Config.RarityById[Config.TreeById[id].rarity]
	if rarity.order >= ANNOUNCE_FROM then
		Net.sendAll("announce", Config.nameOf(id, mutation), `{rarity.name} ёлка выехала на ленту!`, rarity.color)
	end
	return model
end

function Conveyor.init(belt)
	-- ленту двигает скорость детали: игроков, вставших на неё, она тоже везёт
	belt.AssemblyLinearVelocity = belt.CFrame.XVector * Config.Belt.Speed
	local reach, top = belt.Size.X / 2 - 10, belt.Size.Y / 2
	points = {
		(belt.CFrame * CFrame.new(-reach, top, 0)).Position,
		(belt.CFrame * CFrame.new(reach, top, 0)).Position,
	}

	-- при запуске лента уже наполовину занята, чтобы никто не ждал первую ёлку
	local step = Config.Belt.Speed * Config.Belt.Interval
	for distance = step, reach, step do
		Conveyor.spawn(Conveyor.randomTree(if math.random() < 0.75 then "common" else "rare"), nil, distance)
	end
	Util.every(Config.Belt.Interval, function()
		Conveyor.spawn(Conveyor.randomTree(rollRarity()), rollMutation())
	end)
end

return Conveyor
