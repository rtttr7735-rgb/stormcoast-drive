--[[
	Снеговики-соседи. Пока игроков мало, они занимают пустые базы, чтобы было у кого
	воровать. Обокрали — снеговик просыпается и гонится за вором. Биту, снежок и
	ловушку он чувствует так же, как игрок. Настройки — в Config.Bots.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bases = require(script.Parent.Bases)
local Combat = require(script.Parent.Combat)
local Config = require(ReplicatedStorage.Config)
local Conveyor = require(script.Parent.Conveyor)
local Stealing = require(script.Parent.Stealing)
local Util = require(ReplicatedStorage.Util)

local Bots = {}

local CATCH = 5 -- с такого расстояния снеговик хватает вора
local HOME_DEPTH = 46 -- где он спит: сколько шагов от ворот вглубь

local rgb = Color3.fromRGB
local list = {}

---------------------------------------------------------------- МОДЕЛЬ

local function buildModel(info)
	local model = Instance.new("Model")
	model.Name = info.name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.Parent = model
	model.PrimaryPart = root

	local function add(shape, size, offset, color, material)
		local part = Instance.new("Part")
		part.Shape = shape
		part.Size = size
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = model
		return part
	end

	local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
	local snow, black = rgb(245, 250, 255), rgb(25, 25, 30)
	local up = CFrame.Angles(0, 0, math.pi / 2)
	add(Ball, Vector3.one * 4.6, CFrame.new(0, 1.9, 0), snow, Enum.Material.Snow)
	local body = add(Ball, Vector3.one * 3.6, CFrame.new(0, 4.9, 0), snow, Enum.Material.Snow)
	add(Ball, Vector3.one * 2.8, CFrame.new(0, 7.3, 0), snow, Enum.Material.Snow)
	add(Cylinder, Vector3.new(0.7, 3, 3), CFrame.new(0, 6.3, 0) * up, info.scarf, Enum.Material.Fabric)
	add(Block, Vector3.new(0.7, 1.9, 0.35), CFrame.new(0.8, 5.4, -1.75) * CFrame.Angles(-0.15, 0, 0.12), info.scarf, Enum.Material.Fabric)
	add(Cylinder, Vector3.new(1.5, 0.45, 0.45), CFrame.new(0, 7.3, -1.9) * CFrame.Angles(0, math.pi / 2, 0), rgb(255, 135, 40))
	for _, side in { -1, 1 } do
		add(Ball, Vector3.one * 0.42, CFrame.new(side * 0.55, 7.8, -1.2), black)
		-- сердитые брови
		add(Block, Vector3.new(0.75, 0.18, 0.2), CFrame.new(side * 0.55, 8.2, -1.15) * CFrame.Angles(0, 0, side * 0.45), black)
		add(Cylinder, Vector3.new(3, 0.3, 0.3), CFrame.new(side * 2.7, 5.6, 0) * CFrame.Angles(0, 0, side * 0.6), rgb(110, 75, 45), Enum.Material.Wood)
	end
	for i = 0, 2 do
		add(Ball, Vector3.one * 0.4, CFrame.new(0, 4.2 + i * 0.7, -1.75 + i * 0.05), black)
	end
	-- ведро на голове
	add(Cylinder, Vector3.new(1.7, 1.9, 1.9), CFrame.new(0, 9.1, 0) * up, info.scarf, Enum.Material.Metal)
	add(Cylinder, Vector3.new(0.25, 2.5, 2.5), CFrame.new(0, 8.4, 0) * up, info.scarf, Enum.Material.Metal)

	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromScale(9, 1.8)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 11.4, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 90
	gui.Adornee = root
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = rgb(255, 255, 255)
	text.TextScaled = true
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = rgb(15, 20, 30)
	stroke.Parent = text
	gui.Parent = model

	model:AddTag("Snowman")
	model.Parent = workspace
	return model, text, body
end

---------------------------------------------------------------- ЁЛКИ СНЕГОВИКА

local function addTree(bot)
	local free = {}
	for i = 3, 14 do
		if bot.base.slots[i].state == "empty" then
			table.insert(free, bot.base.slots[i])
		end
	end
	if #free > 0 then
		local id = Conveyor.randomTree(Util.pick(bot.info.rarities))
		Bases.put(bot.base, free[math.random(#free)], id)
	end
end

local function countTrees(bot)
	local count = 0
	for _, slot in bot.base.slots do
		if slot.state ~= "empty" then
			count += 1
		end
	end
	return count
end

---------------------------------------------------------------- ДВИЖЕНИЕ

local function say(bot, text)
	if bot.text.Text ~= text then
		bot.text.Text = text
	end
end

local function flat(vector)
	return vector * Vector3.new(1, 0, 1)
end

-- Через стены снеговик не ходит: из базы и в базу — только через ворота
local function nextPoint(from, goal)
	local inside, target = Bases.at(from), Bases.at(goal)
	if inside == target then
		return goal
	elseif inside then
		return Bases.point(inside, 0, -4).Position
	end
	local gate = Bases.point(target, 0, -4).Position
	return if flat(gate - from).Magnitude < 3 then goal else gate
end

-- Сделать шаг к цели. Возвращает оставшееся расстояние.
local function stepTo(bot, goal, seconds)
	local offset = flat(nextPoint(bot.position, goal) - bot.position)
	if offset.Magnitude > 0.05 then
		bot.position += offset.Unit * math.min(bot.info.speed * seconds, offset.Magnitude)
		bot.model.PrimaryPart.CFrame = CFrame.lookAt(bot.position, bot.position + offset)
	end
	return flat(goal - bot.position).Magnitude
end

local function findThief(bot)
	for _, slot in bot.base.slots do
		if slot.state == "stolen" then
			return Stealing.thiefOf(slot)
		end
	end
	return nil
end

local function think(bot, seconds)
	local now = os.clock()
	if now < bot.stunnedUntil then
		say(bot, `💫 {bot.info.name}`)
		return
	end

	local thief = findThief(bot)
	if thief ~= bot.thief then
		bot.thief = thief
		bot.wakesAt = now + Config.Bots.WakeUp
		bot.tiredAt = bot.wakesAt + Config.Bots.ChaseTime
	end

	local root = thief and Util.body(thief)
	if root and now < bot.wakesAt then
		say(bot, `❗ {bot.info.name}`)
	elseif root and now < bot.tiredAt then
		say(bot, "😡 А НУ ВЕРНИ ЁЛКУ!")
		if stepTo(bot, root.Position, seconds) < CATCH then
			Combat.knock(thief, bot.position, 40, 1.5)
			Stealing.giveBack(thief)
		end
	elseif flat(bot.home.Position - bot.position).Magnitude > 0.5 then
		say(bot, if root then `😴 {bot.info.name} устал` else `☃️ {bot.info.name}`)
		stepTo(bot, bot.home.Position, seconds)
		if flat(bot.home.Position - bot.position).Magnitude <= 0.5 then
			bot.model.PrimaryPart.CFrame = bot.home
		end
	else
		say(bot, `💤 {bot.info.name}`)
	end
end

-- База снеговика то открыта, то закрыта; украденные ёлки со временем вырастают снова
local function runBase(bot)
	local now = os.clock()
	if now >= bot.locksAt and not bot.thief then
		Bases.lock(bot.base, Config.Bots.LockTime)
		bot.locksAt = now + Config.Bots.LockTime + Config.Bots.OpenTime
	end
	if countTrees(bot) >= Config.Bots.Trees then
		bot.growsAt = now + Config.Bots.Regrow
	elseif now >= bot.growsAt then
		addTree(bot)
		bot.growsAt = now + Config.Bots.Regrow
	end
end

---------------------------------------------------------------- СКОЛЬКО СНЕГОВИКОВ НУЖНО

local function add()
	-- первым берём снеговика, которого ещё нет на карте
	local info = Config.Bots.List[#list % #Config.Bots.List + 1]
	for _, option in Config.Bots.List do
		local used = false
		for _, bot in list do
			used = used or bot.info == option
		end
		if not used then
			info = option
			break
		end
	end

	local bot = { info = info, stunnedUntil = 0, wakesAt = 0, tiredAt = 0, thief = nil }
	local base = Bases.claim(bot, "Снеговик " .. info.name, Config.MaxSlots)
	if not base then
		return false
	end
	bot.base = base
	bot.home = Bases.point(base, 0, HOME_DEPTH)
	bot.position = bot.home.Position
	bot.model, bot.text, bot.body = buildModel(info)
	bot.model:PivotTo(bot.home)
	bot.growsAt = 0
	bot.locksAt = os.clock() + math.random() * Config.Bots.OpenTime + 15
	for _ = 1, Config.Bots.Trees do
		addTree(bot)
	end
	Combat.addDummy(bot.body, function(_, stun)
		bot.stunnedUntil = os.clock() + stun
		return true
	end)
	table.insert(list, bot)
	return true
end

local function remove()
	-- лучше убрать того, у кого сейчас никто не ворует
	local index = #list
	for i, bot in list do
		if not findThief(bot) then
			index = i
		end
	end
	local bot = table.remove(list, index)
	Stealing.returnAllTo(bot.base)
	Combat.removeDummy(bot.body)
	bot.model:Destroy()
	Bases.release(bot.base)
end

-- Подогнать число снеговиков под число игроков
function Bots.rebalance()
	local players = #Players:GetPlayers()
	local want = math.clamp(Config.Bots.FillTo - players, 0, math.max(#Bases.all() - players, 0))
	while #list > want do
		remove()
	end
	while #list < want do
		if not add() then
			break
		end
	end
end

function Bots.list()
	return list
end

Util.every(0.05, function(seconds)
	for _, bot in list do
		think(bot, seconds)
	end
end)
Util.every(1, function()
	for _, bot in list do
		runBase(bot)
	end
end)

return Bots
