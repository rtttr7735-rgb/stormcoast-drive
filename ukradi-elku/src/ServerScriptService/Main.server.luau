--[[
	УКРАДИ ЁЛКУ — главный скрипт сервера.
	Запускает карту, ленту и снеговиков, встречает и провожает игроков.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MapBuilder = require(script.Parent.MapBuilder)

-- Карта нужна остальным модулям, поэтому она первая. Если её нет в Workspace, строим.
local map = workspace:FindFirstChild("Map")
if not map then
	MapBuilder.setupLighting()
	map = MapBuilder.build()
end

local Bases = require(script.Parent.Bases)
local Bots = require(script.Parent.Bots)
local Config = require(ReplicatedStorage.Config)
local Conveyor = require(script.Parent.Conveyor)
local Gear = require(script.Parent.Gear)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Status = require(script.Parent.Status)
local Stealing = require(script.Parent.Stealing)
local Util = require(ReplicatedStorage.Util)
require(script.Parent.Rebirth)

Players.RespawnTime = 3

Bases.init(map)
Conveyor.init(map.Belt)

---------------------------------------------------------------- КНОПКА У ЁЛКИ НА БАЗЕ

local function sell(player, base, slot)
	local name = Config.nameOf(slot.id, slot.mutation)
	local price = math.floor(Config.TreeById[slot.id].price * Config.SellShare)
	Bases.clear(base, slot)
	PlayerData.give(player, price)
	Net.send(player, "collect", price)
	Net.toast(player, `{name} продана за {Util.money(price)}`, "good")
end

Bases.onPrompt = function(player, base, slot)
	if base.owner == player then
		sell(player, base, slot)
	elseif base.owner and PlayerData.get(player) then
		Stealing.start(player, base, slot)
	end
end

---------------------------------------------------------------- ИГРОКИ

local function onCharacter(player, character)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid then
		humanoid.Died:Connect(function()
			Stealing.giveBack(player)
		end)
	end
	-- персонаж попадает в мир не сразу: сначала грузится его внешность
	while player.Character == character and not character:IsDescendantOf(workspace) do
		task.wait()
	end
	Status.refresh(player)
	Gear.giveTools(player)
	-- движок ставит его на общую точку появления, а нам нужно, чтобы он оказался дома
	for _ = 1, 6 do
		task.wait(0.1)
		local root, base = Util.body(player), Bases.of(player)
		if root and base and not Bases.contains(base, root.Position, 0) then
			Bases.bringHome(player)
		end
	end
end

-- Сколько ёлки заработали, пока игрока не было
local function offlineIncome(base, profile)
	local away = if profile.seen then os.time() - profile.seen else 0
	local perSecond = 0
	for _, slot in base.slots do
		perSecond += slot.rate
	end
	return math.floor(perSecond * math.clamp(away, 0, Config.OfflineHours * 3600) * Config.OfflineShare)
end

local function onJoin(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end

	Bots.rebalance()
	local base = Bases.claim(player, player.DisplayName, Config.StartSlots)
	if not base then
		Net.toast(player, "Все базы заняты. Как только одна освободится, она твоя!")
	end
	while not base do
		task.wait(2)
		if not player.Parent then
			return
		end
		base = Bases.claim(player, player.DisplayName, Config.StartSlots)
	end
	Bases.bringHome(player)

	local profile = PlayerData.load(player)
	if not profile then
		return
	end
	Bases.setSlotCount(base, Config.slotsFor(profile.rebirths))
	Bases.restore(base, profile.trees)
	Gear.giveTools(player)

	local earned = offlineIncome(base, profile)
	if earned > 0 then
		PlayerData.give(player, earned)
		Net.send(player, "offline", earned)
	end
	-- пока игрок осматривается, его не обворуют
	Bases.lock(base, Config.lockTimeFor(profile.rebirths))
	player:SetAttribute("Loaded", true)
end

local function onLeave(player)
	local base = Bases.of(player)
	Stealing.giveBack(player)
	if base then
		Stealing.returnAllTo(base)
	end
	PlayerData.release(player)
	if base then
		Bases.release(base)
	end
	Gear.forget(player)
	Status.forget(player)
	-- игрок ещё числится на сервере, поэтому снеговика зовём чуть позже
	task.delay(1, Bots.rebalance)
end

Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do
	task.spawn(onJoin, player)
end
Bots.rebalance()

-- Помощь: без ёлок и без денег играть нельзя, поэтому дарим на самую дешёвую ёлку
Util.every(5, function()
	for _, player in Players:GetPlayers() do
		local profile, base = PlayerData.get(player), Bases.of(player)
		local cheapest = Config.Trees[1].price
		if profile and base and profile.money < cheapest and not Bases.hasTrees(base) then
			PlayerData.give(player, cheapest)
			Net.toast(player, `🎅 Дед Мороз подарил тебе {Util.money(cheapest)} на ёлку!`, "good")
		end
	end
end)
