--[[
	Данные игрока: деньги, перерождения, кражи, коллекция, предметы и ёлки на базе.
	Здесь же сохранение в DataStore.

	Всё, что нужно интерфейсу, лежит в атрибутах игрока (Money, Rebirths и так далее):
	изменилось на сервере — игрок сразу видит.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Config)
local Net = require(script.Parent.Net)
local Util = require(ReplicatedStorage.Util)

local PlayerData = {}

local STORE_NAME = "UkradiElku1" -- поменяй имя, если хочешь начать всем заново
local AUTOSAVE = 90 -- раз в сколько секунд сохранять
local LOCK_LIFE = 240 -- старше стольких секунд замок другого сервера считаем брошенным

local profiles = {}
local writing = 0

-- Эти две функции подставляет модуль Bases:
PlayerData.beforeSave = nil :: ((Player, any) -> ())? -- дописать в данные ёлки с базы
PlayerData.onMultiplier = nil :: ((Player) -> ())? -- множитель вырос, пересчитать доход

---------------------------------------------------------------- ХРАНИЛИЩЕ

-- В неопубликованной игре хранилища нет — тогда играем без сохранения
local storeReady, store = pcall(function()
	return DataStoreService:GetDataStore(STORE_NAME)
end)
if not storeReady then
	warn("[Укради Ёлку] Игра не опубликована, поэтому прогресс не сохраняется.")
end

local function keyOf(player)
	return "player_" .. player.UserId
end

--[[
	Замок не даёт двум серверам открыть одно сохранение, иначе можно размножать ёлки.
	Возвращает "ok" и данные, "busy" (данные заняты другим сервером) или "fail".
]]
local function read(player)
	local fails, waits = 0, 0
	while fails < 3 and waits < 7 do
		local busy = false
		local ok, result = pcall(function()
			return store:UpdateAsync(keyOf(player), function(saved)
				saved = saved or {}
				local lock = saved.lock
				busy = lock ~= nil and lock.job ~= game.JobId and os.time() - lock.time < LOCK_LIFE
				if busy then
					return nil -- ничего не меняем
				end
				saved.lock = { job = game.JobId, time = os.time() }
				return saved
			end)
		end)
		if ok and not busy then
			return "ok", result
		elseif ok then
			waits += 1
			task.wait(3)
		else
			fails += 1
			if fails == 3 then
				warn("[Укради Ёлку] Сохранение не загрузилось:", result)
			else
				task.wait(fails)
			end
		end
	end
	return if fails >= 3 then "fail" else "busy"
end

local function write(player, profile, leaving)
	if PlayerData.beforeSave then
		PlayerData.beforeSave(player, profile)
	end
	local index, gear = {}, {}
	for id in profile.index do
		table.insert(index, id)
	end
	for id in profile.gear do
		table.insert(gear, id)
	end
	local data = {
		money = math.floor(profile.money),
		rebirths = profile.rebirths,
		steals = profile.steals,
		index = index,
		gear = gear,
		trees = profile.trees,
		seen = os.time(),
		-- уходя, снимаем замок: другой сервер сможет открыть данные сразу
		lock = if leaving then nil else { job = game.JobId, time = os.time() },
	}

	writing += 1
	-- дожидаемся прошлого сохранения, чтобы старые данные не легли поверх новых
	while profile.busy do
		task.wait()
	end
	profile.busy = true
	for attempt = 1, 4 do
		local ok, message = pcall(function()
			store:UpdateAsync(keyOf(player), function(saved)
				local lock = saved and saved.lock
				if lock and lock.job ~= game.JobId then
					return nil -- игрок уже на другом сервере, его данные не трогаем
				end
				return data
			end)
		end)
		if ok then
			break
		elseif attempt == 4 then
			warn(`[Укради Ёлку] {player.Name}: прогресс не сохранился:`, message)
		else
			task.wait(attempt)
		end
	end
	profile.busy = false
	writing -= 1
end

---------------------------------------------------------------- ЧТО ВИДИТ ИГРОК

local function leaderstat(player, className, name)
	local board = player:FindFirstChild("leaderstats")
	if not board then
		board = Instance.new("Folder")
		board.Name = "leaderstats"
		board.Parent = player
	end
	local value = board:FindFirstChild(name)
	if not value then
		value = Instance.new(className)
		value.Name = name
		value.Parent = board
	end
	return value
end

local function keysToText(set)
	local list = {}
	for key in set do
		table.insert(list, key)
	end
	table.sort(list)
	return table.concat(list, ",")
end

local function showMoney(player, profile)
	player:SetAttribute("Money", profile.money)
	leaderstat(player, "StringValue", "Деньги").Value = Util.money(profile.money)
end

-- Обновить всё, что видит игрок
function PlayerData.refresh(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	showMoney(player, profile)
	leaderstat(player, "IntValue", "Кражи").Value = profile.steals
	leaderstat(player, "IntValue", "Перерожд.").Value = profile.rebirths
	player:SetAttribute("Steals", profile.steals)
	player:SetAttribute("Rebirths", profile.rebirths)
	player:SetAttribute("Slots", Config.slotsFor(profile.rebirths))
	player:SetAttribute("Multiplier", PlayerData.multiplier(player))
	player:SetAttribute("Index", keysToText(profile.index))
	player:SetAttribute("Gear", keysToText(profile.gear))
end

---------------------------------------------------------------- ДАННЫЕ

function PlayerData.get(player)
	return profiles[player]
end

-- Множитель дохода: перерождения и бонус коллекции
function PlayerData.multiplier(player)
	local profile = profiles[player]
	if not profile then
		return 1
	end
	local found = 0
	for _ in profile.index do
		found += 1
	end
	return Config.rebirthMult(profile.rebirths) * (1 + found * Config.IndexBonus)
end

function PlayerData.give(player, amount)
	local profile = profiles[player]
	if profile then
		profile.money += amount
		showMoney(player, profile)
	end
end

-- Заплатить. Возвращает false, если денег не хватает.
function PlayerData.spend(player, amount)
	local profile = profiles[player]
	if not profile or profile.money < amount then
		return false
	end
	profile.money -= amount
	showMoney(player, profile)
	return true
end

-- Записать ёлку в коллекцию. Каждая новая чуть увеличивает доход.
function PlayerData.discover(player, treeId)
	local profile = profiles[player]
	if not profile or profile.index[treeId] then
		return
	end
	profile.index[treeId] = true
	PlayerData.refresh(player)
	if PlayerData.onMultiplier then
		PlayerData.onMultiplier(player)
	end
	Net.toast(player, `📖 Новая ёлка в коллекции: {Config.TreeById[treeId].name}! Доход +{Config.IndexBonus * 100}%`, "good")
end

---------------------------------------------------------------- ВХОД И ВЫХОД

local function setOf(list)
	local set = {}
	for _, key in list or {} do
		set[key] = true
	end
	return set
end

-- Загрузить данные. Возвращает nil, если игрок уже вышел или его пришлось отключить.
function PlayerData.load(player)
	local status, saved = "fail", nil
	if storeReady then
		status, saved = read(player)
	end
	if not player.Parent then
		-- вышел, пока данные грузились: вернём сохранению свободу
		if status == "ok" then
			saved.lock = nil
			pcall(function()
				store:SetAsync(keyOf(player), saved)
			end)
		end
		return nil
	elseif status == "busy" then
		player:Kick("Твоё сохранение ещё занято прошлым сервером. Подожди минуту и зайди снова 🎄")
		return nil
	end

	saved = saved or {}
	local profile = {
		money = saved.money or Config.StartMoney,
		rebirths = saved.rebirths or 0,
		steals = saved.steals or 0,
		index = setOf(saved.index),
		gear = setOf(saved.gear),
		trees = saved.trees or {},
		seen = saved.seen, -- когда игрок был в игре последний раз; nil у новичка
		canSave = status == "ok",
		busy = false,
	}
	if Config.StudioMoney and RunService:IsStudio() then
		profile.money = Config.StudioMoney
	end
	profiles[player] = profile
	PlayerData.refresh(player)
	if not profile.canSave then
		Net.toast(player, "⚠️ Прогресс в этот раз не сохранится", "bad")
	end
	return profile
end

-- Игрок уходит: сохранить и забыть. Данные снимаются сразу, запись идёт в фоне.
function PlayerData.release(player)
	local profile = profiles[player]
	if not profile then
		return
	end
	if profile.canSave then
		task.spawn(write, player, profile, true)
	end
	profiles[player] = nil
end

task.spawn(function()
	while true do
		task.wait(AUTOSAVE)
		for _, player in Players:GetPlayers() do
			local profile = profiles[player]
			if profile and profile.canSave then
				task.spawn(write, player, profile, false)
			end
		end
	end
end)

-- Сервер закрывается: успеть сохранить всех
game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		PlayerData.release(player)
	end
	while writing > 0 do
		task.wait()
	end
end)

return PlayerData
