--[[
	Строит карту: лента, базы, лес, фонари, большая ёлка.

	В готовом файле игры карта уже построена и лежит в Workspace → Map, её можно
	двигать и менять мышкой. Если удалить Map, при запуске она построится заново.

	Остальным скриптам важны только имена деталей внутри Base1…Base8 (Floor, Gate,
	Lasers, LockPad, Sign, Slots) и лента Belt. Украшения можно менять как угодно.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config)

local MapBuilder = {}

local rgb = Color3.fromRGB
local FONT = Enum.Font.GothamBlack

local BASE_WIDTH, BASE_DEPTH = 46, 64
local BASES_PER_SIDE = 4
local BASE_STEP = 62 -- расстояние между соседними базами
local ROAD_HALF = 22 -- от середины ленты до ворот
local BELT_LENGTH = 300
local BELT_WIDTH = 12
local GATE_WIDTH = 16

local SNOW, WOOD, DARK_WOOD = rgb(242, 247, 252), rgb(128, 86, 54), rgb(92, 60, 38)
local RED, WHITE = rgb(214, 48, 52), rgb(255, 255, 255)
local WARM = rgb(255, 214, 140)

local BASE_COLORS = {
	rgb(224, 68, 68), rgb(240, 150, 50), rgb(245, 210, 70), rgb(90, 200, 90),
	rgb(70, 200, 210), rgb(80, 130, 240), rgb(160, 95, 235), rgb(240, 110, 185),
}
local LIGHTS = { rgb(255, 70, 70), rgb(255, 205, 60), rgb(80, 210, 110), rgb(80, 160, 255) }

---------------------------------------------------------------- ДЕТАЛИ

local function part(parent, name, size, cframe, color, material)
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.CFrame = cframe
	item.Color = color
	item.Material = material or Enum.Material.SmoothPlastic
	item.Anchored = true
	item.Parent = parent
	return item
end

-- Украшение: сквозь него можно пройти
local function decor(parent, size, cframe, color, material, shape)
	local item = part(parent, "Decor", size, cframe, color, material)
	item.CanCollide = false
	item.CanTouch = false
	item.CanQuery = false
	if shape then
		item.Shape = shape
	end
	return item
end

local function ball(parent, diameter, position, color, material)
	return decor(parent, Vector3.one * diameter, CFrame.new(position), color, material, Enum.PartType.Ball)
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

-- Вертикальный цилиндр
local function post(parent, height, diameter, cframe, color, material)
	return decor(parent, Vector3.new(height, diameter, diameter), cframe * UPRIGHT, color, material, Enum.PartType.Cylinder)
end

local function pyramid(parent, width, height, cframe, color, material)
	local half = width / 2
	for i = 0, 3 do
		local item = Instance.new("CornerWedgePart")
		item.Name = "Decor"
		item.Size = Vector3.new(half, height, half)
		item.CFrame = cframe * CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(-half / 2, height / 2, half / 2)
		item.Color = color
		item.Material = material or Enum.Material.SmoothPlastic
		item.Anchored = true
		item.CanCollide = false
		item.CanTouch = false
		item.CanQuery = false
		item.Parent = parent
	end
end

-- Невидимая стена
local function wall(parent, name, size, cframe)
	local item = part(parent, name, size, cframe, WHITE)
	item.Transparency = 1
	item.CastShadow = false
	return item
end

local function lamp(parent, position, brightness, range)
	local bulb = ball(parent, 1.8, position, WARM, Enum.Material.Neon)
	bulb.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = WARM
	light.Brightness = brightness
	light.Range = range
	light.Parent = bulb
end

---------------------------------------------------------------- НАДПИСИ

local function label(parent, text, color)
	local item = Instance.new("TextLabel")
	item.Name = "Text"
	item.Size = UDim2.fromScale(1, 1)
	item.BackgroundTransparency = 1
	item.Font = FONT
	item.Text = text
	item.TextColor3 = color or WHITE
	item.TextScaled = true
	item.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Color = rgb(20, 25, 35)
	stroke.Thickness = 2.5
	stroke.Parent = item
	return item
end

-- Надпись, которая висит в воздухе и смотрит на игрока. Размер — в шагах (studs).
local function floating(parent, width, height, lift, text, color, distance)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Info"
	gui.Size = UDim2.fromScale(width, height)
	gui.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = distance
	gui.Parent = parent
	return label(gui, text, color)
end

local function board(parent, face, text, color)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = face
	gui.LightInfluence = 0.3
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = parent
	return label(gui, text, color)
end

---------------------------------------------------------------- БАЗА

-- Стена из брёвен: center — середина низа стены, length — вдоль оси X у center
local function logWall(parent, center, length, rows)
	for row = 1, rows do
		local log = part(parent, "Log", Vector3.new(length, 2, 2), center * CFrame.new(0, row * 1.75 - 0.8, 0),
			if row % 2 == 0 then WOOD else DARK_WOOD, Enum.Material.Wood)
		log.Shape = Enum.PartType.Cylinder
	end
	decor(parent, Vector3.new(length + 0.4, 0.5, 2.3), center * CFrame.new(0, rows * 1.75 + 0.35, 0), SNOW, Enum.Material.Snow)
	-- сквозь щели и через верх не пролезть
	wall(parent, "Wall", Vector3.new(length, 44, 1.6), center * CFrame.new(0, 22, 0))
end

local function buildSlot(parent, index, floor, x, z, facing)
	local slot = Instance.new("Model")
	slot.Name = "Slot" .. index
	local place = floor * CFrame.new(x, 0, z) * CFrame.Angles(0, facing, 0)

	local pedestal = part(slot, "Pedestal", Vector3.new(5.2, 0.8, 5.2), place * CFrame.new(0, 0.4, 0), rgb(126, 134, 148), Enum.Material.Slate)
	decor(slot, Vector3.new(5.5, 0.16, 5.5), place * CFrame.new(0, 0.74, 0), SNOW, Enum.Material.Snow)
	slot.PrimaryPart = pedestal

	local pad = part(slot, "Pad", Vector3.new(4.4, 0.24, 3.4), place * CFrame.new(0, 0.12, -4.7), rgb(70, 215, 105), Enum.Material.Neon)
	pad.CanCollide = false
	decor(slot, Vector3.new(4.8, 0.14, 3.8), place * CFrame.new(0, 0.07, -4.7), rgb(40, 90, 55))
	floating(pad, 4.6, 1.15, 1.5, "", rgb(140, 255, 150), 55)

	slot.Parent = parent
end

local function buildBase(parent, index, floorCFrame, color)
	local base = Instance.new("Model")
	base.Name = "Base" .. index

	local function place(x, y, z)
		return floorCFrame * CFrame.new(x, y, z)
	end

	-- пол: его размер и поворот задают границы базы, перёд (-Z) смотрит на ленту
	local floor = part(base, "Floor", Vector3.new(BASE_WIDTH, 0.4, BASE_DEPTH), place(0, -0.1, 0), rgb(196, 206, 220), Enum.Material.Ice)
	base.PrimaryPart = floor
	base:SetAttribute("Color", color)
	decor(base, Vector3.new(9, 0.12, BASE_DEPTH), place(0, 0.12, 0), color, Enum.Material.Fabric)
	for _, side in { -1, 1 } do
		decor(base, Vector3.new(0.5, 0.14, BASE_DEPTH), place(side * 4.7, 0.12, 0), WHITE, Enum.Material.Fabric)
	end

	local halfWidth, halfDepth = BASE_WIDTH / 2, BASE_DEPTH / 2
	local postX = GATE_WIDTH / 2 + 0.6 -- столбы ворот; в них упирается передняя стена
	local walls = Instance.new("Folder")
	walls.Name = "Walls"
	walls.Parent = base
	logWall(walls, place(0, 0, halfDepth) , BASE_WIDTH, 5)
	for _, side in { -1, 1 } do
		logWall(walls, place(side * halfWidth, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), BASE_DEPTH, 5)
		-- передняя стена ниже, а сверху прозрачный лёд: ёлки видно с дороги
		local length = halfWidth - postX
		local center = place(side * (postX + length / 2), 0, -halfDepth)
		logWall(walls, center, length, 2)
		local ice = decor(walls, Vector3.new(length, 5.6, 0.5), center * CFrame.new(0, 6.6, 0), rgb(170, 225, 255), Enum.Material.Glass)
		ice.Transparency = 0.6
	end

	-- ворота: полосатые столбы-леденцы и вывеска
	for _, side in { -1, 1 } do
		for i = 0, 7 do
			post(walls, 1.5, 2.6, place(side * postX, 0.75 + i * 1.5, -halfDepth), if i % 2 == 0 then RED else WHITE)
		end
		ball(walls, 3, place(side * postX, 17.4, -halfDepth).Position, color, Enum.Material.Neon)
	end
	local sign = part(base, "Sign", Vector3.new(GATE_WIDTH + 4, 3.6, 0.7), place(0, 14, -halfDepth), DARK_WOOD, Enum.Material.WoodPlanks)
	sign.CanCollide = false
	board(sign, Enum.NormalId.Front, "Свободная база", WHITE)
	board(sign, Enum.NormalId.Back, "Выход к ленте", WHITE).Parent.Name = "BackGui"
	decor(base, Vector3.new(GATE_WIDTH + 4.6, 0.6, 1.4), place(0, 16, -halfDepth), SNOW, Enum.Material.Snow)

	-- лазеры закрытой базы (сервер включает и выключает их)
	wall(base, "Gate", Vector3.new(postX * 2, 44, 0.8), place(0, 22, -halfDepth)).CanCollide = false
	local lasers = Instance.new("Folder")
	lasers.Name = "Lasers"
	for i = 1, 6 do
		local laser = decor(lasers, Vector3.new(GATE_WIDTH, 0.4, 0.4), place(0, i * 1.75 - 0.4, -halfDepth), rgb(255, 60, 60), Enum.Material.Neon, Enum.PartType.Cylinder)
		laser.Name = "Laser"
		laser.Transparency = 1
		laser.CastShadow = false
	end
	lasers.Parent = base

	-- кнопка блокировки
	local lockPad = part(base, "LockPad", Vector3.new(7, 0.3, 5), place(13, 0.15, -halfDepth + 5.5), rgb(70, 150, 255), Enum.Material.Neon)
	lockPad.CanCollide = false
	decor(base, Vector3.new(7.6, 0.2, 5.6), lockPad.CFrame * CFrame.new(0, -0.06, 0), rgb(30, 60, 110))
	floating(lockPad, 8, 1.7, 2.6, "🔒 ЗАКРЫТЬ БАЗУ", WHITE, 90)

	-- места для ёлок: чётные справа, нечётные слева, от ворот вглубь
	local slots = Instance.new("Folder")
	slots.Name = "Slots"
	slots.Parent = base
	for i = 1, Config.MaxSlots do
		local side = if i % 2 == 0 then 1 else -1
		local row = (i - 1) // 2
		buildSlot(slots, i, floorCFrame, side * 18.6, -halfDepth + 13 + row * 6.9, side * math.pi / 2)
	end

	base.Parent = parent
end

---------------------------------------------------------------- УКРАШЕНИЯ

local function fir(parent, position, height, spin)
	local place = CFrame.new(position) * CFrame.Angles(0, spin, 0)
	local green = rgb(40, 96, 66):Lerp(rgb(70, 130, 92), spin % 1)
	post(parent, height * 0.2, height * 0.09, place * CFrame.new(0, height * 0.08, 0), DARK_WOOD, Enum.Material.Wood)
	for i = 0, 2 do
		local width = height * (0.56 - i * 0.15)
		pyramid(parent, width, height * 0.4, place * CFrame.new(0, height * (0.14 + i * 0.22), 0), if i == 2 then SNOW else green)
	end
end

local function giantTree(parent, position)
	local tree = Instance.new("Folder")
	tree.Name = "GiantTree"
	local place = CFrame.new(position)
	post(tree, 8, 7, place * CFrame.new(0, 4, 0), DARK_WOOD, Enum.Material.Wood)
	local random = Random.new(7)
	for i = 0, 5 do
		local width, height, y = 44 - i * 6.6, 17, 6 + i * 8.6
		pyramid(tree, width, height, place * CFrame.new(0, y, 0) * CFrame.Angles(0, i * 0.35, 0), rgb(28, 112, 62):Lerp(rgb(52, 150, 86), i / 5))
		for k = 0, 7 do
			local spot = place * CFrame.new(0, y + 1.5, 0) * CFrame.Angles(0, i * 0.35 + k * math.pi / 4, 0)
			-- у углов ярус шире, чем посередине сторон
			local reach = width / 2 * (if k % 2 == 1 then 1.32 else 0.93)
			ball(tree, random:NextNumber(1.9, 2.8), (spot * CFrame.new(0, 0, reach)).Position, LIGHTS[(k + i) % #LIGHTS + 1], Enum.Material.Neon)
		end
	end
	local star = place * CFrame.new(0, 69, 0) * CFrame.Angles(0, math.pi / 2, 0)
	for _, angle in { 0, math.pi / 4 } do
		decor(tree, Vector3.new(7, 7, 1.6), star * CFrame.Angles(0, 0, angle), rgb(255, 214, 80), Enum.Material.Neon)
	end
	for i = 0, 8 do
		local angle = i * math.pi * 2 / 9
		local size = random:NextNumber(4, 7)
		local box = place * CFrame.Angles(0, angle, 0) * CFrame.new(0, size / 2, 25)
		local color = BASE_COLORS[i % #BASE_COLORS + 1]
		decor(tree, Vector3.one * size, box, color)
		decor(tree, Vector3.new(size * 1.03, size * 1.03, size * 0.2), box, WHITE)
		decor(tree, Vector3.new(size * 0.2, size * 1.03, size * 1.03), box, WHITE)
	end
	tree.Parent = parent
end

-- Домик-тоннель, из которого выезжают (или в который уезжают) ёлки
local function tunnel(parent, x, direction, text)
	local place = CFrame.new(x, 0, 0) * CFrame.Angles(0, if direction > 0 then -math.pi / 2 else math.pi / 2, 0)
	for _, side in { -1, 1 } do
		part(parent, "Tunnel", Vector3.new(3, 16, 18), place * CFrame.new(side * 9, 8, 9), WOOD, Enum.Material.WoodPlanks)
		for i = 0, 8 do
			post(parent, 1.8, 2.4, place * CFrame.new(side * 9, 0.9 + i * 1.8, -0.4), if i % 2 == 0 then RED else WHITE)
		end
	end
	part(parent, "Tunnel", Vector3.new(21, 2, 18), place * CFrame.new(0, 17, 9), WOOD, Enum.Material.WoodPlanks)
	part(parent, "Tunnel", Vector3.new(15, 16, 1), place * CFrame.new(0, 8, 17), rgb(18, 20, 40))
	decor(parent, Vector3.new(15, 15.6, 0.4), place * CFrame.new(0, 8, 14), rgb(70, 60, 190), Enum.Material.Neon).Transparency = 0.35
	pyramid(parent, 26, 9, place * CFrame.new(0, 18, 8), SNOW, Enum.Material.Snow)
	local sign = decor(parent, Vector3.new(20, 3.4, 0.8), place * CFrame.new(0, 17.4, -0.6), DARK_WOOD, Enum.Material.WoodPlanks)
	board(sign, Enum.NormalId.Front, text, rgb(255, 225, 130))
end

local function buildDecor(map)
	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	folder.Parent = map

	local random = Random.new(2027)
	local edge = ROAD_HALF + BASE_DEPTH

	-- лес за базами и по краям
	for i = 0, 25 do
		for _, side in { -1, 1 } do
			local x = -200 + i * 16 + random:NextNumber(-5, 5)
			local z = side * (edge + 14 + (i % 2) * 15 + random:NextNumber(0, 8))
			fir(folder, Vector3.new(x, 0, z), random:NextNumber(14, 25), random:NextNumber(0, 6))
		end
	end
	for i = 0, 4 do
		for _, side in { -1, 1 } do
			fir(folder, Vector3.new(side * random:NextNumber(178, 200), 0, side * 18 + i * 14 * side), random:NextNumber(15, 24), random:NextNumber(0, 6))
		end
	end
	-- ёлочки между базами
	for i = 0, BASES_PER_SIDE do
		for _, side in { -1, 1 } do
			local x = (i - BASES_PER_SIDE / 2) * BASE_STEP
			fir(folder, Vector3.new(x, 0, side * (ROAD_HALF + 10)), 12, i)
			fir(folder, Vector3.new(x + 2, 0, side * (ROAD_HALF + 32)), 16, i + 0.5)
			ball(folder, 9, Vector3.new(x - 2, -2, side * (ROAD_HALF + 20)), SNOW, Enum.Material.Snow)
		end
	end

	-- фонари с гирляндами вдоль дороги
	for _, side in { -1, 1 } do
		local previous
		for i = 0, 4 do
			local spot = Vector3.new((i - 2) * BASE_STEP, 0, side * (ROAD_HALF - 5))
			post(folder, 13, 0.7, CFrame.new(spot + Vector3.new(0, 6.5, 0)), rgb(50, 55, 70), Enum.Material.Metal)
			lamp(folder, spot + Vector3.new(0, 13.6, 0), 1.6, 34)
			pyramid(folder, 3, 1.4, CFrame.new(spot + Vector3.new(0, 14.4, 0)), SNOW, Enum.Material.Snow)
			if previous then
				for k = 1, 11 do
					local t = k / 12
					local sag = math.sin(t * math.pi) * 3
					ball(folder, 0.85, previous:Lerp(spot, t) + Vector3.new(0, 13 - sag, 0), LIGHTS[k % #LIGHTS + 1], Enum.Material.Neon)
				end
			end
			previous = spot
		end
	end

	-- горы на горизонте
	for i = 0, 13 do
		local angle = i / 14 * math.pi * 2
		local size = random:NextNumber(130, 210)
		local spot = Vector3.new(math.cos(angle) * 420, -6, math.sin(angle) * 330)
		pyramid(folder, size, size * 0.62, CFrame.new(spot) * CFrame.Angles(0, angle, 0), rgb(205, 220, 238), Enum.Material.Snow)
	end

	giantTree(folder, Vector3.new(-215, 0, 0))
	giantTree(folder, Vector3.new(215, 0, 0))
end

---------------------------------------------------------------- СВЕТ

local function effect(className, properties)
	local item = Lighting:FindFirstChildOfClass(className) or Instance.new(className)
	for key, value in properties do
		item[key] = value
	end
	item.Parent = Lighting
end

function MapBuilder.setupLighting()
	Lighting.ClockTime = 16.6
	Lighting.Brightness = 2.2
	Lighting.Ambient = rgb(112, 118, 140)
	Lighting.OutdoorAmbient = rgb(136, 146, 172)
	Lighting.EnvironmentDiffuseScale = 0.5
	Lighting.EnvironmentSpecularScale = 0.5
	Lighting.GlobalShadows = true
	effect("Atmosphere", { Density = 0.27, Offset = 0.2, Color = rgb(205, 218, 238), Decay = rgb(150, 165, 195), Glare = 0, Haze = 1.1 })
	effect("BloomEffect", { Intensity = 0.4, Size = 20, Threshold = 1.8 })
	effect("ColorCorrectionEffect", { Saturation = 0.1, Contrast = 0.04 })
end

---------------------------------------------------------------- ВСЯ КАРТА

function MapBuilder.build()
	-- убираем стандартную площадку из нового места, она спорит с нашим снегом
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	local map = Instance.new("Model")
	map.Name = "Map"
	map.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- карта у игрока всегда вся целиком

	part(map, "Ground", Vector3.new(520, 8, 400), CFrame.new(0, -4.3, 0), SNOW, Enum.Material.Snow)
	part(map, "Road", Vector3.new(BELT_LENGTH, 0.4, ROAD_HALF * 2), CFrame.new(0, -0.2, 0), rgb(214, 222, 234), Enum.Material.Snow)

	-- лента: ёлки едут вдоль её оси X, слева направо
	local belt = part(map, "Belt", Vector3.new(BELT_LENGTH + 24, 0.6, BELT_WIDTH), CFrame.new(0, 0.1, 0), rgb(74, 80, 98), Enum.Material.Metal)
	for _, side in { -1, 1 } do
		part(map, "Rail", Vector3.new(BELT_LENGTH, 0.8, 0.8), CFrame.new(0, 0.2, side * (BELT_WIDTH / 2 + 0.4)), RED, Enum.Material.Metal)
	end
	local stripes = Instance.new("Folder")
	stripes.Name = "Stripes"
	for i = 0, 29 do
		local stripe = decor(stripes, Vector3.new(0.9, 0.06, BELT_WIDTH - 1.6), CFrame.new((i - 14.5) * 10, belt.Position.Y + 0.32, 0), rgb(120, 128, 152))
		stripe.Name = "Stripe"
		stripe.CastShadow = false
	end
	stripes.Parent = map

	local bases = Instance.new("Folder")
	bases.Name = "Bases"
	bases.Parent = map
	for i = 1, BASES_PER_SIDE * 2 do
		local side = if i <= BASES_PER_SIDE then 1 else -1
		local column = (i - 1) % BASES_PER_SIDE
		local x = (column - (BASES_PER_SIDE - 1) / 2) * BASE_STEP
		local center = Vector3.new(x, 0, side * (ROAD_HALF + BASE_DEPTH / 2))
		buildBase(bases, i, CFrame.lookAt(center, center - Vector3.zAxis * side), BASE_COLORS[i])
	end

	tunnel(map, -BELT_LENGTH / 2 + 8, 1, "🎄 ВОЛШЕБНЫЙ ЛЕС 🎄")
	tunnel(map, BELT_LENGTH / 2 - 8, -1, "🎅 К ДЕДУ МОРОЗУ")

	-- общая точка появления: сервер сразу переносит игрока на его базу
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Size = Vector3.new(8, 0.4, 8)
	spawn.CFrame = CFrame.new(0, 0, 14)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = map

	-- края карты
	local border = Instance.new("Folder")
	border.Name = "Border"
	border.Parent = map
	local edgeX, edgeZ = BELT_LENGTH / 2 + 14, ROAD_HALF + BASE_DEPTH + 6
	for _, side in { -1, 1 } do
		wall(border, "Border", Vector3.new(2, 80, edgeZ * 2), CFrame.new(side * edgeX, 40, 0))
		wall(border, "Border", Vector3.new(edgeX * 2, 80, 2), CFrame.new(0, 40, side * edgeZ))
	end

	buildDecor(map)
	map.Parent = workspace
	return map
end

return MapBuilder
