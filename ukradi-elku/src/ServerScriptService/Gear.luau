--[[ Предметы: магазин, инструменты в рюкзаке и то, что они делают. Настройки — в Config.Gear. ]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bases = require(script.Parent.Bases)
local Combat = require(script.Parent.Combat)
local Config = require(ReplicatedStorage.Config)
local Net = require(script.Parent.Net)
local PlayerData = require(script.Parent.PlayerData)
local Status = require(script.Parent.Status)
local Stealing = require(script.Parent.Stealing)
local Util = require(ReplicatedStorage.Util)

local Gear = {}

local rgb = Color3.fromRGB
local RED, WHITE = rgb(225, 45, 55), rgb(255, 255, 255)

---------------------------------------------------------------- КАК ВЫГЛЯДЯТ ПРЕДМЕТЫ

local function newPart(name, shape, size, color, material)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	return part
end

-- Каждая функция собирает предмет вокруг рукоятки Handle
local function handle(tool, size, color, material)
	local part = newPart("Handle", Enum.PartType.Block, size, color, material)
	part.Parent = tool
	return function(shape, partSize, offset, partColor, partMaterial)
		local extra = newPart("Extra", shape, partSize, partColor, partMaterial)
		local weld = Instance.new("Weld")
		weld.Part0 = part
		weld.Part1 = extra
		weld.C0 = offset
		weld.Parent = extra
		extra.Parent = tool
	end
end

local Ball, Block, Cylinder = Enum.PartType.Ball, Enum.PartType.Block, Enum.PartType.Cylinder
local UP = CFrame.Angles(0, 0, math.pi / 2)
local looks = {}

function looks.bat(tool, gear)
	local add = handle(tool, Vector3.new(0.35, 2, 0.35), WHITE)
	tool.Grip = CFrame.new(0, -0.6, 0)
	if gear.id == "candy" then
		-- круглый леденец на палочке
		add(Cylinder, Vector3.new(0.5, 2.6, 2.6), CFrame.new(0, 2.2, 0) * CFrame.Angles(0, math.pi / 2, 0), gear.color)
		add(Cylinder, Vector3.new(0.54, 1.8, 1.8), CFrame.new(0, 2.2, 0) * CFrame.Angles(0, math.pi / 2, 0), WHITE)
		add(Cylinder, Vector3.new(0.58, 1, 1), CFrame.new(0, 2.2, 0) * CFrame.Angles(0, math.pi / 2, 0), gear.color)
	else
		local material = if gear.id == "icicle" then Enum.Material.Ice else Enum.Material.Metal
		add(Cylinder, Vector3.new(3.2, 0.9, 0.9), CFrame.new(0, 2.4, 0) * UP, gear.color, material)
		add(Ball, Vector3.one * 0.9, CFrame.new(0, 4, 0), gear.color, material)
		add(Cylinder, Vector3.new(0.3, 0.7, 0.7), CFrame.new(0, -0.9, 0) * UP, gear.color, material)
	end
end

function looks.snowball(tool)
	local add = handle(tool, Vector3.new(0.4, 0.4, 0.4), WHITE)
	add(Ball, Vector3.one * 1.5, CFrame.new(), WHITE, Enum.Material.Snow)
end

function looks.boots(tool)
	local add = handle(tool, Vector3.new(0.4, 0.4, 0.4), rgb(120, 85, 60))
	for _, side in { -1, 1 } do
		add(Block, Vector3.new(0.7, 1.6, 0.8), CFrame.new(side * 0.45, 0.3, 0), rgb(130, 95, 70), Enum.Material.Fabric)
		add(Block, Vector3.new(0.7, 0.6, 1.4), CFrame.new(side * 0.45, -0.7, -0.3), rgb(130, 95, 70), Enum.Material.Fabric)
		add(Block, Vector3.new(0.8, 0.3, 0.9), CFrame.new(side * 0.45, 1.1, 0), WHITE, Enum.Material.Fabric)
	end
end

function looks.trap(tool)
	local add = handle(tool, Vector3.new(0.4, 0.4, 0.4), RED)
	add(Block, Vector3.one * 1.6, CFrame.new(), RED)
	add(Block, Vector3.new(1.66, 1.66, 0.35), CFrame.new(), WHITE)
	add(Block, Vector3.new(0.35, 1.66, 1.66), CFrame.new(), WHITE)
end

function looks.cloak(tool)
	local add = handle(tool, Vector3.new(0.4, 0.4, 0.4), rgb(70, 60, 160))
	add(Cylinder, Vector3.new(1.3, 1.5, 1.5), CFrame.new(0, 0.5, 0) * UP, rgb(70, 60, 160), Enum.Material.Fabric)
	add(Cylinder, Vector3.new(0.4, 1.9, 1.9), CFrame.new(0, 0, 0) * UP, rgb(200, 210, 255), Enum.Material.Fabric)
end

---------------------------------------------------------------- ЧТО ДЕЛАЮТ ПРЕДМЕТЫ
-- Функция возвращает true, если предмет сработал и ему пора отдохнуть (cooldown).

local uses = {}

function uses.bat(player, gear, tool)
	-- стандартная анимация удара: её запускает скрипт Animate внутри персонажа
	local swing = Instance.new("StringValue")
	swing.Name = "toolanim"
	swing.Value = "Slash"
	swing.Parent = tool
	task.delay(0.5, swing.Destroy, swing)

	local root = Util.body(player)
	for _, target in Combat.findTargets(player, gear.reach, 0.2) do
		if target.hit(root.Position, gear.power, gear.stun) then
			Net.sendAll("hit", target.part.Position)
		end
	end
	return true
end

function uses.snowball(player, gear)
	local root = Util.body(player)
	local target = Combat.findTargets(player, gear.reach, 0.8)[1]
	local from = root.Position + root.CFrame.LookVector * 2 + Vector3.yAxis
	local flight = if target then target.distance / 90 else 0.6
	-- летящий снежок рисует World у каждого игрока, сервер только ждёт попадания
	Net.sendAll("snowball", from, if target then target.part else from + root.CFrame.LookVector * 55, flight)
	if target then
		task.delay(flight, function()
			if target.part:IsDescendantOf(workspace) and target.hit(from, gear.power, gear.stun) then
				Net.sendAll("hit", target.part.Position)
			end
		end)
	end
	return true
end

function uses.boots(player, gear)
	Status.boost(player, gear.speed, gear.time)
	return true
end

function uses.cloak(player, gear)
	Status.hide(player, gear.time)
	return true
end

---------------------------------------------------------------- ЛОВУШКИ

local traps = {}

local function removeTrap(index)
	traps[index].part:Destroy()
	table.remove(traps, index)
end

function uses.trap(player, gear)
	local root = Util.body(player)
	local spot = root.Position + root.CFrame.LookVector * 4
	local base = Bases.at(spot)
	if base and base.owner ~= player then
		Net.toast(player, "На чужой базе ловушку ставить нельзя", "bad")
		return false
	end
	-- старые ловушки сверх лимита исчезают
	local mine = 0
	for i = #traps, 1, -1 do
		if traps[i].owner == player then
			mine += 1
			if mine >= gear.limit then
				removeTrap(i)
			end
		end
	end

	local ground = Vector3.new(spot.X, root.Position.Y - 3, spot.Z)
	local box = newPart("Trap", Block, Vector3.one * 2, RED)
	box.Anchored = true
	box.CFrame = CFrame.new(ground + Vector3.yAxis) * CFrame.Angles(0, math.random() * math.pi, 0)
	for _, size in { Vector3.new(2.06, 2.06, 0.4), Vector3.new(0.4, 2.06, 2.06) } do
		local ribbon = newPart("Ribbon", Block, size, WHITE)
		ribbon.Anchored = true
		ribbon.CFrame = box.CFrame
		ribbon.Parent = box
	end
	box.Parent = workspace
	table.insert(traps, { owner = player, part = box, stun = gear.stun, dies = os.clock() + gear.life })
	return true
end

local function checkTrap(trap)
	local position = trap.part.Position
	for _, player in Players:GetPlayers() do
		local root = Util.body(player)
		if root and player ~= trap.owner and (root.Position - position).Magnitude < 4.5 and Status.stun(player, trap.stun) then
			Net.toast(player, "🎁 Это была ловушка!", "bad")
			Net.toast(trap.owner, `🎁 {player.DisplayName} попался в твою ловушку!`, "good")
			Stealing.giveBack(player)
			return true
		end
	end
	for _, onHit in Combat.dummiesNear(position, 4.5) do
		onHit(position, trap.stun)
		return true
	end
	return false
end

Util.every(0.15, function()
	for i = #traps, 1, -1 do
		local trap = traps[i]
		if checkTrap(trap) then
			Net.sendAll("hit", trap.part.Position)
			removeTrap(i)
		elseif os.clock() > trap.dies then
			removeTrap(i)
		end
	end
end)

---------------------------------------------------------------- РЮКЗАК

local readyAt = {}

-- У предметов с долгой перезарядкой в рюкзаке идёт обратный отсчёт
local function startCooldown(player, gear, tool)
	readyAt[player][gear.id] = os.clock() + gear.cooldown
	if gear.cooldown < 3 then
		return
	end
	local name = `{gear.icon} {gear.name}`
	for left = math.ceil(gear.cooldown), 1, -1 do
		tool.Name = `{gear.icon} {left}`
		task.wait(1)
	end
	tool.Name = name
end

local function activate(player, gear, tool)
	local ready = readyAt[player]
	if not ready or not Util.body(player) or os.clock() < (ready[gear.id] or 0) or Status.isStunned(player) then
		return
	end
	if Stealing.isCarrying(player) then
		Net.toast(player, "Руки заняты ёлкой!", "bad")
		return
	end
	if uses[gear.kind](player, gear, tool) then
		startCooldown(player, gear, tool)
	end
end

local function createTool(player, gear)
	local tool = Instance.new("Tool")
	tool.Name = `{gear.icon} {gear.name}`
	tool.ToolTip = gear.name
	tool.CanBeDropped = false
	tool:SetAttribute("Gear", gear.id)
	looks[gear.kind](tool, gear)
	tool.Activated:Connect(function()
		activate(player, gear, tool)
	end)
	tool.Equipped:Connect(function()
		if Stealing.isCarrying(player) then
			local _, humanoid = Util.body(player)
			if humanoid then
				humanoid:UnequipTools()
			end
		end
	end)
	return tool
end

-- Что должно лежать в рюкзаке: лучшая бита и всё купленное
local function wanted(profile)
	local items, bat = {}, nil
	for _, gear in Config.Gear do
		if gear.price == 0 or profile.gear[gear.id] then
			if gear.kind ~= "bat" then
				table.insert(items, gear)
			elseif not bat or gear.power > bat.power then
				bat = gear
			end
		end
	end
	if bat then
		table.insert(items, 1, bat)
	end
	return items
end

-- Выдать предметы: после возрождения или покупки
function Gear.giveTools(player)
	local profile = PlayerData.get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local character = player.Character
	if not profile or not backpack or not character then
		return
	end
	readyAt[player] = readyAt[player] or {}
	local have = {}
	for _, place in { backpack, character } do
		for _, tool in place:GetChildren() do
			local id = tool:IsA("Tool") and tool:GetAttribute("Gear")
			if id then
				have[id] = tool
			end
		end
	end
	for _, gear in wanted(profile) do
		if have[gear.id] then
			have[gear.id] = nil
		else
			createTool(player, gear).Parent = backpack
		end
	end
	-- остались только лишние: старая бита
	for _, tool in have do
		tool:Destroy()
	end
end

-- Игрок вышел: убрать его ловушки
function Gear.forget(player)
	readyAt[player] = nil
	for i = #traps, 1, -1 do
		if traps[i].owner == player then
			removeTrap(i)
		end
	end
end

Net.on("buyGear", function(player, id)
	local profile = PlayerData.get(player)
	local gear = if type(id) == "string" then Config.GearById[id] else nil
	if not profile or not gear or gear.price == 0 or profile.gear[id] then
		return
	end
	if not PlayerData.spend(player, gear.price) then
		Net.toast(player, `Не хватает {Util.money(gear.price - profile.money)}`, "bad")
		return
	end
	profile.gear[id] = true
	PlayerData.refresh(player)
	Gear.giveTools(player)
	Net.send(player, "bought")
	Net.toast(player, `{gear.icon} {gear.name} — в рюкзаке!`, "good")
end)

return Gear
