--[[
	Живые ёлки на карте. Модель ёлки строит TreeBuilder, а здесь к ней добавляются
	табличка, кнопка действия и движение.

	Состояние ёлки (атрибут State) не меняется: когда ёлка переходит из одного
	состояния в другое, старая модель удаляется и ставится новая.
	    Belt — едет по ленте,  Walk — скачет к хозяину,
	    Slot — стоит на базе,  Carried — её несёт вор
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config)
local TreeBuilder = require(ReplicatedStorage.TreeBuilder)
local Util = require(ReplicatedStorage.Util)

local Trees = {}

local folder = Instance.new("Folder")
folder.Name = "Trees"
folder.Parent = workspace

local moving = {}

---------------------------------------------------------------- ТАБЛИЧКА

local function addLabel(model, lines)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Label"
	gui.Size = UDim2.fromScale(8, #lines * 0.95)
	gui.StudsOffsetWorldSpace = Vector3.new(0, model:GetAttribute("Height") + 0.6 + #lines * 0.475, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 75
	for i, line in lines do
		local label = Instance.new("TextLabel")
		label.Name = "Line" .. i
		label.Size = UDim2.fromScale(1, 1 / #lines)
		label.Position = UDim2.fromScale(0, (i - 1) / #lines)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.Text = line.text
		label.TextColor3 = line.color
		label.TextScaled = true
		label.Parent = gui
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(15, 20, 30)
		stroke.Thickness = 1.5
		stroke.Parent = label
	end
	gui.Adornee = model.PrimaryPart
	gui.Parent = model
end

local MONEY = Color3.fromRGB(120, 255, 130)
local PRICE = Color3.fromRGB(255, 225, 90)
local ALARM = Color3.fromRGB(255, 80, 80)

local function labelLines(id, mutationId, state)
	local info = Config.TreeById[id]
	local rarity = Config.RarityById[info.rarity]
	local mutation = Config.MutationById[mutationId]
	local lines = {}
	if state == "Carried" then
		table.insert(lines, { text = "🚨 УКРАЛИ! 🚨", color = ALARM })
	elseif mutation then
		table.insert(lines, { text = mutation.name, color = mutation.color })
	end
	table.insert(lines, { text = info.name, color = Color3.new(1, 1, 1) })
	if state ~= "Carried" then
		table.insert(lines, { text = rarity.name, color = rarity.color })
		table.insert(lines, { text = `{Util.money(Config.incomeOf(id, mutationId))}/с`, color = MONEY })
	end
	if state == "Belt" then
		table.insert(lines, { text = Util.money(info.price), color = PRICE })
	end
	return lines
end

---------------------------------------------------------------- СОЗДАНИЕ

--[[
	options:
	    cframe — где поставить
	    base   — номер базы хозяина
	    prompt — { action, hold, distance, triggered } — кнопка у ёлки
]]
function Trees.create(id, mutationId, state, options)
	local model = TreeBuilder.new(id, mutationId)
	model:SetAttribute("State", state)
	model:SetAttribute("Base", options.base)
	local root = model.PrimaryPart
	root.Anchored = true
	model:PivotTo(options.cframe)
	addLabel(model, labelLines(id, mutationId, state))

	local button = options.prompt
	if button then
		local point = Instance.new("Attachment")
		point.Name = "PromptPoint"
		point.Position = Vector3.new(0, 2.5, 0)
		point.Parent = root
		local prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = Config.nameOf(id, mutationId)
		prompt.ActionText = button.action
		prompt.HoldDuration = button.hold
		prompt.MaxActivationDistance = button.distance
		prompt.RequiresLineOfSight = false
		prompt.Parent = point
		prompt.Triggered:Connect(function(player)
			-- движок не проверяет расстояние сам, поэтому проверяем мы (с запасом на задержку сети)
			local body = Util.body(player)
			if body and (body.Position - Trees.position(model)).Magnitude <= button.distance + 8 then
				button.triggered(player, model)
			end
		end)
	end

	model:AddTag("Tree")
	model.Parent = folder
	return model
end

function Trees.remove(model)
	if model then
		moving[model] = nil
		model:Destroy()
	end
end

---------------------------------------------------------------- ДВИЖЕНИЕ
-- Точный путь лежит в атрибутах ёлки, и у игрока она движется плавно (см. World).
-- Сервер переставляет её редко: ему важно только знать, где она.

local function pathCFrame(path, now)
	local point, direction = Util.pathPoint(path.points, (now - path.start) * path.speed)
	return CFrame.lookAt(point, point + Vector3.new(direction.X, 0, direction.Z))
end

-- Пустить ёлку по точкам points. headStart — сколько шагов она «уже прошла».
function Trees.follow(model, points, speed, onArrive, headStart)
	local start = workspace:GetServerTimeNow() - (headStart or 0) / speed
	Util.savePath(model, points, speed, start)
	moving[model] = {
		points = points,
		speed = speed,
		start = start,
		finish = start + Util.pathLength(points) / speed,
		onArrive = onArrive,
	}
end

function Trees.position(model)
	local path = moving[model]
	if path then
		return pathCFrame(path, workspace:GetServerTimeNow()).Position
	end
	return model.PrimaryPart.Position
end

Util.every(0.2, function()
	local now = workspace:GetServerTimeNow()
	local arrived = {}
	for model, path in moving do
		if now >= path.finish then
			table.insert(arrived, model)
		else
			model.PrimaryPart.CFrame = pathCFrame(path, now)
		end
	end
	for _, model in arrived do
		local path = moving[model]
		if path then
			moving[model] = nil
			path.onArrive(model)
		end
	end
end)

return Trees
