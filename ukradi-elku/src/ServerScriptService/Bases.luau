--[[
	Базы: кто хозяин, какие ёлки стоят, сколько они заработали, закрыта ли база.

	Хозяин базы (owner) — игрок или снеговик (таблица из модуля Bots).
	У каждого места для ёлки (slot) есть состояние state:
	    empty  — пусто
	    coming — ёлка куплена и скачет сюда
	    idle   — ёлка стоит и зарабатывает
	    stolen — ёлку сейчас уносит вор (место пока числится за хозяином)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Status = require(script.Parent.Status)
local Trees = require(script.Parent.Trees)
local Util = require(ReplicatedStorage.Util)

local Bases = {}

-- Эти функции подставляют другие модули:
Bases.onPrompt = nil :: ((Player, any, any) -> ())? -- нажали кнопку у ёлки (Main)
Bases.onEject = nil :: ((Player, any) -> ())? -- чужака выгоняют с закрытой базы (Stealing)

local bases = {}
-- В таком порядке базы раздаются: соседи оказываются рядом друг с другом
local ORDER = { 2, 6, 3, 7, 1, 5, 4, 8 }

local function now()
	return workspace:GetServerTimeNow()
end

local function isPlayer(owner)
	return typeof(owner) == "Instance"
end

---------------------------------------------------------------- ПОИСК

function Bases.all()
	return bases
end

function Bases.of(owner)
	for _, base in bases do
		if base.owner == owner then
			return base
		end
	end
	return nil
end

function Bases.count()
	local count = 0
	for _, base in bases do
		if base.owner then
			count += 1
		end
	end
	return count
end

-- Точка внутри базы? margin > 0 — считать только середину, без краёв
function Bases.contains(base, position, margin)
	local spot = base.floor.CFrame:PointToObjectSpace(position)
	local half = base.floor.Size / 2
	return math.abs(spot.X) < half.X - margin and math.abs(spot.Z) < half.Z - margin
end

-- База, внутри которой находится точка
function Bases.at(position)
	for _, base in bases do
		if Bases.contains(base, position, 0) then
			return base
		end
	end
	return nil
end

-- Точка на базе: x — вбок, z — вглубь от ворот
function Bases.point(base, x, z)
	return base.floor.CFrame * CFrame.new(x, 0.1, z - base.floor.Size.Z / 2)
end

function Bases.freeSlot(base)
	for i = 1, base.slotCount do
		if base.slots[i].state == "empty" then
			return base.slots[i]
		end
	end
	return nil
end

function Bases.hasTrees(base)
	for _, slot in base.slots do
		if slot.state ~= "empty" then
			return true
		end
	end
	return false
end

---------------------------------------------------------------- ДЕНЬГИ
-- Деньги копятся на зелёной плите у каждой ёлки: slot.stored — сколько было в момент
-- slot.since, дальше прибавляется slot.rate в секунду. Игрок считает так же (атрибуты плиты).

local function settle(slot)
	local time = now()
	slot.stored += (time - slot.since) * slot.rate
	slot.since = time
end

local function updateRate(base, slot)
	settle(slot)
	if slot.state == "idle" and isPlayer(base.owner) then
		slot.rate = Config.incomeOf(slot.id, slot.mutation) * PlayerData.multiplier(base.owner)
	else
		slot.rate = 0
	end
	slot.pad:SetAttribute("Stored", slot.stored)
	slot.pad:SetAttribute("Since", slot.since)
	slot.pad:SetAttribute("Rate", slot.rate)
end

-- Пересчитать доход всех ёлок: вызывается, когда меняется множитель хозяина
function Bases.updateRates(base)
	for _, slot in base.slots do
		updateRate(base, slot)
	end
end

local function takeCash(base, slot)
	settle(slot)
	local cash = math.floor(slot.stored)
	if cash >= 1 and isPlayer(base.owner) then
		slot.stored -= cash
		updateRate(base, slot)
		PlayerData.give(base.owner, cash)
		return cash
	end
	return 0
end

---------------------------------------------------------------- ЁЛКИ НА МЕСТАХ

local function setSlot(base, slot, state, id, mutation)
	Trees.remove(slot.model)
	slot.model = nil
	slot.state = state
	slot.id = id
	slot.mutation = mutation
	updateRate(base, slot)
end

function Bases.slotCFrame(slot)
	return slot.pedestal.CFrame * CFrame.new(0, slot.pedestal.Size.Y / 2, 0)
end

-- Поставить ёлку на место
function Bases.put(base, slot, id, mutation)
	setSlot(base, slot, "idle", id, mutation)
	slot.model = Trees.create(id, mutation, "Slot", {
		cframe = Bases.slotCFrame(slot),
		base = base.index,
		prompt = {
			action = "Украсть", -- хозяину кнопка показывает «Продать», это делает World
			hold = Config.StealHold,
			distance = 9,
			triggered = function(player)
				if Bases.onPrompt and slot.state == "idle" then
					Bases.onPrompt(player, base, slot)
				end
			end,
		},
	})
end

function Bases.clear(base, slot)
	takeCash(base, slot)
	slot.stored = 0
	setSlot(base, slot, "empty")
end

-- Вор схватил ёлку: место числится за хозяином, пока вор её не донёс
function Bases.markStolen(base, slot)
	setSlot(base, slot, "stolen", slot.id, slot.mutation)
end

-- Купленная ёлка сама скачет на своё место
function Bases.send(base, slot, id, mutation, from)
	setSlot(base, slot, "coming", id, mutation)
	local goal = Bases.slotCFrame(slot)
	local depth = base.floor.CFrame:PointToObjectSpace(goal.Position).Z + base.floor.Size.Z / 2
	local points = {
		from,
		Bases.point(base, 0, -6).Position,
		Bases.point(base, 0, depth).Position,
		goal.Position,
	}
	slot.model = Trees.create(id, mutation, "Walk", { cframe = CFrame.new(from), base = base.index })
	Trees.follow(slot.model, points, Config.Belt.WalkSpeed, function()
		Bases.put(base, slot, id, mutation)
	end)
end

---------------------------------------------------------------- БЛОКИРОВКА

function Bases.isLocked(base)
	return now() < base.lockedUntil
end

-- Точка перед воротами, лицом к базе
local function outside(base)
	return Bases.point(base, math.random(-6, 6), -9) * CFrame.new(0, 3, 0) * CFrame.Angles(0, math.pi, 0)
end

local function ejectStrangers(base)
	for _, player in Players:GetPlayers() do
		local root = Util.body(player)
		if root and player ~= base.owner and Bases.contains(base, root.Position, 1.5) then
			if Bases.onEject then
				Bases.onEject(player, base)
			end
			Status.teleport(player, outside(base))
			Net.toast(player, "🔒 База закрыта", "bad")
		end
	end
end

local function setLock(base, lockedUntil)
	base.lockedUntil = lockedUntil
	base.closed = lockedUntil > 0
	base.model:SetAttribute("LockedUntil", lockedUntil)
	base.gate.CanCollide = base.closed -- хозяина его ворота пропускают, это делает World
	for _, laser in base.lasers do
		laser.Transparency = if base.closed then 0.1 else 1
	end
end

function Bases.lock(base, seconds)
	setLock(base, now() + seconds)
	ejectStrangers(base)
end

function Bases.unlock(base)
	setLock(base, 0)
end

---------------------------------------------------------------- ХОЗЯЕВА

local function setSlotCount(base, count)
	base.slotCount = count
	for i, slot in base.slots do
		local open = i <= count
		for _, part in slot.folder:GetChildren() do
			if part:IsA("BasePart") then
				part.Transparency = if open then 0 elseif part == slot.pedestal then 0.7 else 1
			end
		end
		slot.pad:SetAttribute("Open", open)
	end
end
Bases.setSlotCount = setSlotCount

local function setSign(base, text)
	base.sign.Gui.Text.Text = text
end

-- Занять свободную базу. Возвращает nil, если свободных нет.
function Bases.claim(owner, name, slotCount)
	for _, index in ORDER do
		local base = bases[index]
		if base and not base.owner then
			base.owner = owner
			base.model:SetAttribute("Owner", name)
			setSign(base, "🎄 " .. name)
			setSlotCount(base, slotCount)
			if isPlayer(owner) then
				owner:SetAttribute("Base", base.index)
			end
			return base
		end
	end
	return nil
end

function Bases.release(base)
	base.owner = nil
	for _, slot in base.slots do
		slot.stored = 0
		setSlot(base, slot, "empty")
	end
	base.model:SetAttribute("Owner", nil)
	setSign(base, "Свободная база")
	setSlotCount(base, Config.StartSlots)
	Bases.unlock(base)
end

-- Поставить игрока на его базу лицом к воротам
function Bases.bringHome(player)
	local base = Bases.of(player)
	if base then
		Status.teleport(player, Bases.point(base, 0, 16) * CFrame.new(0, 3, 0))
	end
end

---------------------------------------------------------------- СОХРАНЕНИЕ

function Bases.restore(base, list)
	for _, item in list do
		local slot = base.slots[item.slot]
		if not (slot and slot.index <= base.slotCount and slot.state == "empty") then
			slot = Bases.freeSlot(base)
		end
		-- ёлку могли убрать из Config: такие пропускаем
		if slot and Config.TreeById[item.id] then
			Bases.put(base, slot, item.id, if Config.MutationById[item.mutation] then item.mutation else nil)
			slot.stored = item.cash or 0
			updateRate(base, slot)
		end
	end
end

local function export(base)
	local list = {}
	for _, slot in base.slots do
		if slot.state ~= "empty" then
			settle(slot)
			table.insert(list, {
				slot = slot.index,
				id = slot.id,
				mutation = slot.mutation,
				cash = math.floor(slot.stored),
			})
		end
	end
	return list
end

PlayerData.beforeSave = function(player, profile)
	local base = Bases.of(player)
	if base then
		profile.trees = export(base)
	end
end

PlayerData.onMultiplier = function(player)
	local base = Bases.of(player)
	if base then
		Bases.updateRates(base)
	end
end

---------------------------------------------------------------- ПЛИТЫ
-- Проверяем, где стоит хозяин, а не ждём Touched: так плиты срабатывают всегда.

local function standsOn(part, position)
	local spot = part.CFrame:PointToObjectSpace(position)
	return math.abs(spot.X) <= part.Size.X / 2 + 0.6
		and math.abs(spot.Z) <= part.Size.Z / 2 + 0.6
		and spot.Y > -1 and spot.Y < 8
end

local function visit(base, player, position)
	if standsOn(base.lockPad, position) and not Bases.isLocked(base) then
		local profile = PlayerData.get(player)
		local seconds = Config.lockTimeFor(if profile then profile.rebirths else 0)
		Bases.lock(base, seconds)
		Net.toast(player, `🔒 База закрыта на {seconds} секунд`, "good")
	end
	for _, slot in base.slots do
		if standsOn(slot.pad, position) then
			local cash = takeCash(base, slot)
			if cash > 0 then
				Net.send(player, "collect", cash, slot.pad)
			end
		end
	end
end

Util.every(0.2, function()
	for _, base in bases do
		if base.closed and not Bases.isLocked(base) then
			Bases.unlock(base)
			Net.toast(base.owner, "🔓 База открылась! Наступи на синюю плиту, чтобы закрыть её", "bad")
		end
	end
	for _, player in Players:GetPlayers() do
		local root = Util.body(player)
		local base = root and Bases.at(root.Position)
		if base then
			if base.owner == player then
				visit(base, player, root.Position)
			elseif Bases.isLocked(base) and not Status.wasTeleported(player) then
				ejectStrangers(base)
			end
		end
	end
end)

---------------------------------------------------------------- ЗАПУСК

function Bases.init(map)
	for _, model in map.Bases:GetChildren() do
		local index = tonumber(string.match(model.Name, "%d+"))
		local base = {
			index = index,
			model = model,
			floor = model.Floor,
			gate = model.Gate,
			lasers = model.Lasers:GetChildren(),
			lockPad = model.LockPad,
			sign = model.Sign,
			owner = nil,
			closed = false,
			lockedUntil = 0,
			slotCount = 0,
			slots = {},
		}
		for _, folder in model.Slots:GetChildren() do
			local slotIndex = tonumber(string.match(folder.Name, "%d+"))
			base.slots[slotIndex] = {
				index = slotIndex,
				folder = folder,
				pedestal = folder.Pedestal,
				pad = folder.Pad,
				state = "empty",
				id = nil,
				mutation = nil,
				model = nil,
				stored = 0,
				since = now(),
				rate = 0,
			}
			folder.Pad:AddTag("CashPad")
			folder.Pad:SetAttribute("Base", index)
		end
		bases[index] = base
		model:SetAttribute("Index", index)
		model:AddTag("Base")
		Bases.release(base)
	end
end

return Bases
