--[[
	Собирает модели ёлок из обычных деталей, без чужих моделей и картинок.
	Как выглядит каждая ёлка, описано в Config.Trees (поле look).

	Ёлка смотрит в сторону -Z. Все детали приварены к невидимой детали Root,
	которая стоит на земле: двигаешь Root — едет вся ёлка.
]]

local Config = require(script.Parent.Config)

local TreeBuilder = {}

local rgb = Color3.fromRGB
local BLACK, WHITE = rgb(25, 25, 30), rgb(255, 255, 255)
local RED, GOLD = rgb(215, 45, 50), rgb(255, 205, 60)
local WOOD, STRAW, STEEL = rgb(105, 70, 42), rgb(228, 196, 116), rgb(175, 182, 192)
local NEON = Enum.Material.Neon
local METAL = Enum.Material.Metal
local GLASS = Enum.Material.Glass

local function at(x, y, z)
	return CFrame.new(x, y, z)
end

local function turn(x, y, z)
	return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0))
end

---------------------------------------------------------------- СБОРЩИК

local Builder = {}
Builder.__index = Builder

-- Добавить деталь. offset — где она стоит относительно Root.
function Builder:add(className, size, offset, color, material)
	local part = Instance.new(className)
	part.Size = size
	part.CFrame = offset -- Root заготовки стоит в начале координат
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true

	local weld = Instance.new("Weld")
	weld.Part0 = self.root
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part

	part.Parent = self.model

	-- запоминаем макушку, чтобы табличка с именем висела над шапкой
	local up, right, look = offset.UpVector.Y, offset.RightVector.Y, offset.LookVector.Y
	local reach = (math.abs(right) * size.X + math.abs(up) * size.Y + math.abs(look) * size.Z) / 2
	self.maxY = math.max(self.maxY, offset.Y + reach)
	return part
end

function Builder:block(size, offset, color, material)
	return self:add("Part", size, offset, color, material)
end

function Builder:ball(diameter, offset, color, material)
	local part = self:add("Part", Vector3.one * diameter, offset, color, material)
	part.Shape = Enum.PartType.Ball
	return part
end

-- Цилиндр, который стоит вертикально (вдоль оси Y у offset)
function Builder:cylinder(height, diameter, offset, color, material)
	local part = self:add("Part", Vector3.new(height, diameter, diameter), offset * turn(0, 0, 90), color, material)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Четырёхгранная пирамида: offset — центр её основания, вершина смотрит вверх
function Builder:cone(width, height, offset, color, material)
	local half = width / 2
	local parts = {}
	for i = 0, 3 do
		local corner = offset * turn(0, i * 90) * at(-half / 2, height / 2, half / 2)
		table.insert(parts, self:add("CornerWedgePart", Vector3.new(half, height, half), corner, color, material))
	end
	return parts
end

-- Точка на переднем склоне яруса: x — вбок, y — высота, out — насколько торчит наружу
function Builder:front(tierNumber, x, y, out)
	local tier = self.tiers[tierNumber]
	local depth = tier.width / 2 * (1 - (y - tier.y) / tier.height)
	return at(x, y, -depth - out)
end

---------------------------------------------------------------- ГЛАЗА

local eyes = {}

function eyes.normal(b, x, size)
	b:ball(size, b:front(1, x, b.faceY, 0), WHITE)
	b:ball(size * 0.5, b:front(1, x * 0.92, b.faceY, size * 0.32), BLACK)
end

function eyes.robot(b, x, size)
	b:block(Vector3.new(size * 1.05, size * 0.75, 0.3), b:front(1, x, b.faceY, 0.15), BLACK)
	b:block(Vector3.new(size * 0.8, size * 0.5, 0.2), b:front(1, x, b.faceY, 0.28), rgb(60, 235, 255), NEON)
end

function eyes.dragon(b, x, size)
	b:ball(size * 1.1, b:front(1, x, b.faceY, 0), rgb(255, 215, 40), NEON)
	b:block(Vector3.new(size * 0.18, size * 0.8, 0.1), b:front(1, x, b.faceY, size * 0.52), BLACK)
end

function eyes.alien(b, x, size)
	b:ball(size * 1.35, b:front(1, x * 1.15, b.faceY, 0), BLACK)
	b:ball(size * 0.35, b:front(1, x * 1.05, b.faceY + size * 0.25, size * 0.5), WHITE, NEON)
end

function eyes.void(b, x, size)
	b:ball(size, b:front(1, x, b.faceY, 0), rgb(205, 130, 255), NEON)
end

---------------------------------------------------------------- УКРАШЕНИЯ
-- b.hat — где сидит шапка, b.s — её размер, b.tip — сколько макушки торчит выше,
-- b.faceY — высота глаз

local extras = {}

function extras.sticks(b)
	for i, angle in { 20, 95, 170, 245, 310 } do
		local height = b.base + 0.7 + i * 0.75
		b:cylinder(1.9, 0.16, at(0, height, 0) * turn(0, angle) * turn(0, 0, -62) * at(0, 1, 0), WOOD, Enum.Material.Wood)
	end
end

function extras.strawHat(b)
	local s = b.s
	b:cylinder(0.18 * s, 3.3 * s, b.hat, STRAW, Enum.Material.Fabric)
	b:cylinder(b.tip, 1.8 * s, b.hat * at(0, b.tip / 2, 0), STRAW, Enum.Material.Fabric)
	b:cylinder(0.28 * s, 1.88 * s, b.hat * at(0, 0.24 * s, 0), RED)
end

function extras.cap(b)
	local s = b.s
	b:ball(2.3 * s, b.hat * at(0, b.tip - 1.1 * s, 0), rgb(62, 64, 74), Enum.Material.Fabric)
	b:block(Vector3.new(1.8, 0.16, 1.4) * s, b.hat * at(0, 0.1 * s, -1.45 * s) * turn(-8), WHITE)
	b:ball(0.4 * s, b.hat * at(0, b.tip + 0.06, 0), WHITE)
end

function extras.chefHat(b)
	local s = b.s
	b:cylinder(1.3 * s, 1.7 * s, b.hat * at(0, 0.6 * s, 0), WHITE)
	for i = 0, 3 do
		b:ball(1.35 * s, b.hat * turn(0, i * 90 + 45) * at(0.55 * s, 1.6 * s, 0), WHITE)
	end
end

function extras.mustache(b)
	for _, side in { -1, 1 } do
		local place = b:front(1, side * 0.42, b.faceY - b.eye * 0.62, 0.18)
		b:block(Vector3.new(0.95, 0.3, 0.25), place * turn(0, 0, side * -16), rgb(70, 42, 24))
	end
end

function extras.glasses(b)
	local d = b.eye * 1.35
	for _, side in { -1, 1 } do
		local place = b:front(1, side * b.eyeX, b.faceY, b.eye * 0.25)
		b:cylinder(0.1, d, place * turn(90), BLACK)
		b:cylinder(0.12, d * 0.86, place * turn(90), rgb(190, 235, 255), GLASS).Transparency = 0.35
	end
	b:block(Vector3.new(b.eyeX * 0.7, 0.12, 0.12), b:front(1, 0, b.faceY, b.eye * 0.3), BLACK)
end

function extras.bow(b)
	local s = b.s
	for _, side in { -1, 1 } do
		b:cone(1.1 * s, 1.35 * s, b.hat * at(side * 1.35 * s, 0.9 * s, -0.2 * s) * turn(0, 0, side * 90), rgb(255, 120, 170))
	end
	b:ball(0.6 * s, b.hat * at(0, 0.9 * s, -0.2 * s), rgb(230, 70, 130))
end

function extras.pirateHat(b)
	local s = b.s
	b:block(Vector3.new(3.4, 0.4, 1.7) * s, b.hat * at(0, 0.1 * s, 0), BLACK)
	b:block(Vector3.new(2.3 * s, b.tip, 1.3 * s), b.hat * at(0, b.tip / 2, 0), BLACK)
	b:block(Vector3.new(3.44, 0.12, 1.74) * s, b.hat * at(0, 0.34 * s, 0), GOLD)
	b:ball(0.62 * s, b.hat * at(0, 0.95 * s, -0.62 * s), WHITE)
	for _, side in { -1, 1 } do
		b:block(Vector3.new(1.2, 0.14, 0.1) * s, b.hat * at(0, 0.66 * s, -0.7 * s) * turn(0, 0, side * 28), WHITE)
	end
end

function extras.eyePatch(b)
	b:cylinder(0.2, b.eye * 1.15, b:front(1, b.eyeX, b.faceY, b.eye * 0.42) * turn(90), BLACK)
	b:block(Vector3.new(b.eyeX * 4.6, 0.14, 0.1), b:front(1, 0, b.faceY + 0.12, b.eye * 0.3) * turn(0, 0, 10), BLACK)
end

function extras.headband(b)
	local tier = b.tiers[2]
	local width = tier.width * 0.78 + 0.3
	local y = tier.y + tier.height * 0.24
	b:block(Vector3.new(width, 0.5, width), at(0, y, 0), RED)
	b:block(Vector3.new(0.9, 0.4, 0.1), at(0, y, -width / 2 - 0.04), STEEL, METAL)
	for _, side in { -1, 1 } do
		b:block(Vector3.new(0.4, 1.8, 0.08), at(side * 0.34, y - 0.7, width / 2 + 0.3) * turn(-22, 0, side * 14), RED)
	end
end

function extras.katana(b)
	local place = at(0, b.base + b.look.height * 0.5, b.look.width * 0.36) * turn(0, 0, 42)
	b:block(Vector3.new(0.3, 3.8, 0.1), place * at(0, 0.7, 0), rgb(225, 232, 240), METAL)
	b:cylinder(0.12, 0.8, place * at(0, -1.25, 0), GOLD)
	b:cylinder(1.1, 0.28, place * at(0, -1.85, 0), RED)
end

function extras.headphones(b)
	local s = b.s
	local neon = rgb(60, 255, 210)
	for _, side in { -1, 1 } do
		b:cylinder(0.5 * s, 1.3 * s, b.hat * at(side * 1.15 * s, 0, 0) * turn(0, 0, 90), rgb(35, 35, 45))
		b:cylinder(0.12 * s, 0.95 * s, b.hat * at(side * 1.42 * s, 0, 0) * turn(0, 0, 90), neon, NEON)
		b:block(Vector3.new(0.25, 1.6, 0.4) * s, b.hat * at(side * 1.05 * s, 0.9 * s, 0), rgb(35, 35, 45))
	end
	b:block(Vector3.new(2.35, 0.28, 0.45) * s, b.hat * at(0, 1.75 * s, 0), rgb(35, 35, 45))
end

function extras.equalizer(b)
	local y = b.tiers[2].y + 0.35
	for i, height in { 0.5, 0.95, 0.7, 1.1, 0.6 } do
		local color = Color3.fromHSV(0.35 + i * 0.09, 0.8, 1)
		b:block(Vector3.new(0.24, height, 0.15), b:front(2, (i - 3) * 0.36, y + height / 2, 0.22), color, NEON)
	end
end

function extras.cowboyHat(b)
	local s = b.s
	local leather = rgb(122, 78, 40)
	b:cylinder(0.2 * s, 3.7 * s, b.hat, leather, Enum.Material.Fabric)
	b:cylinder(b.tip, 1.9 * s, b.hat * at(0, b.tip / 2, 0), leather, Enum.Material.Fabric)
	b:cylinder(0.26 * s, 1.98 * s, b.hat * at(0, 0.24 * s, 0), rgb(60, 36, 18))
	b:block(Vector3.new(0.55, 0.55, 0.1) * s, b.hat * at(0, 0.6 * s, -0.96 * s) * turn(0, 0, 45), GOLD, METAL)
end

function extras.kokoshnik(b)
	local s = b.s
	local center = b.hat * at(0, 0.55 * s, 0.25 * s)
	b:cylinder(0.3 * s, 3.7 * s, center * turn(90), rgb(45, 110, 225))
	b:cylinder(0.34 * s, 2.8 * s, center * turn(90), rgb(205, 235, 255))
	for i = 0, 6 do
		local angle = 180 / 6 * i
		b:ball(0.5 * s, center * turn(0, 0, angle) * at(1.85 * s, 0, 0), WHITE, NEON)
	end
end

function extras.braid(b)
	-- коса лежит на нижнем ярусе и свисает с его края
	local x = -b.look.width * 0.27
	for i = 0, 5 do
		local y = b.faceY - i * 0.36
		local place = b:front(1, x, math.max(y, b.base), 0.15)
		b:ball(0.8 - i * 0.05, at(x, y, place.Z), if i < 5 then rgb(245, 214, 120) else rgb(45, 110, 225))
	end
end

function extras.santaHat(b)
	local s = b.s
	b:cylinder(0.55 * s, 2.3 * s, b.hat, WHITE, Enum.Material.Fabric)
	b:cone(1.95 * s, 2.5 * s, b.hat * at(0, 0.2 * s, 0) * turn(0, 0, -10), RED, Enum.Material.Fabric)
	b:ball(0.8 * s, b.hat * at(0, 0.2 * s, 0) * turn(0, 0, -10) * at(0, 2.55 * s, 0), WHITE, Enum.Material.Fabric)
end

function extras.beard(b)
	-- борода из комков ваты: чем ниже ряд, тем он уже
	for row, count in { 3, 2, 1 } do
		local y = b.faceY - b.eye * 0.3 - row * 0.52
		local place = b:front(1, 0, math.max(y, b.base), 0.05)
		for i = 1, count do
			b:ball(1.1, at((i - (count + 1) / 2) * 0.72, y, place.Z), WHITE, Enum.Material.Fabric)
		end
	end
	for _, side in { -1, 1 } do
		local place = b:front(1, side * 0.46, b.faceY - b.eye * 0.6, 0.6)
		b:block(Vector3.new(0.95, 0.32, 0.3), place * turn(0, 0, side * -14), rgb(235, 240, 245))
	end
end

function extras.helmet(b)
	local s = b.s
	b:cylinder(1.6 * s, 2.1 * s, b.hat * at(0, 0.5 * s, 0), STEEL, METAL)
	b:ball(2.1 * s, b.hat * at(0, 1.2 * s, 0), STEEL, METAL)
	b:block(Vector3.new(1.5, 0.24, 0.3) * s, b.hat * at(0, 0.6 * s, -0.96 * s), BLACK)
	for i = 0, 3 do
		b:ball((0.95 - i * 0.12) * s, b.hat * at(0, (2.3 - i * 0.28) * s, i * 0.55 * s), RED)
	end
end

function extras.swordAndShield(b)
	local x = b.look.width * 0.52
	local shield = at(-x, b.faceY, -b.look.width * 0.34)
	b:block(Vector3.new(1.9, 2.3, 0.18), shield, GOLD, METAL)
	b:block(Vector3.new(1.6, 2, 0.26), shield, rgb(40, 90, 190))
	b:block(Vector3.new(0.3, 1.6, 0.32), shield, WHITE)
	b:block(Vector3.new(1.2, 0.3, 0.32), shield * at(0, 0.3, 0), WHITE)
	local sword = at(x, b.faceY - 0.4, -b.look.width * 0.3)
	b:block(Vector3.new(0.42, 3.4, 0.12), sword * at(0, 2, 0), rgb(225, 232, 240), METAL)
	b:block(Vector3.new(1.4, 0.24, 0.3), sword * at(0, 0.3, 0), GOLD, METAL)
	b:cylinder(0.8, 0.26, sword * at(0, -0.2, 0), WOOD)
end

function extras.lava(b)
	local top = b.tiers[#b.tiers]
	local tip = b:cone(top.width * 0.62, top.height * 0.6, at(0, top.y + top.height * 0.44, 0), rgb(255, 110, 20), NEON)[1]
	local fire = Instance.new("Fire")
	fire.Size = 5
	fire.Heat = 12
	fire.Parent = tip
	for i = 0, 5 do
		local tier = b.tiers[1 + i % 2]
		local place = turn(0, i * 60 + 30) * at(0, tier.y + tier.height * 0.3, -tier.width * 0.38)
		b:ball(0.55, place, rgb(255, 160, 40), NEON)
	end
end

function extras.spaceHelmet(b)
	local center = b:front(1, 0, b.faceY + 0.05, -0.35)
	b:ball(b.eyeX * 2 + b.eye * 1.75, center, rgb(150, 215, 255), GLASS).Transparency = 0.62
	b:cylinder(0.3, b.eyeX * 2 + b.eye * 1.95, center * at(0, 0, 0.25) * turn(90), rgb(150, 156, 166), METAL)
	b:cylinder(1.1, 0.12, at(0, b.top + 0.4, 0), STEEL, METAL)
	b:ball(0.45, at(0, b.top + 1.05, 0), rgb(255, 60, 60), NEON)
end

function extras.jetpack(b)
	local z = b.look.width * 0.42
	for _, side in { -1, 1 } do
		b:cylinder(2.5, 1, at(side * 0.62, b.faceY + 0.5, z), rgb(205, 210, 218), METAL)
		b:ball(1, at(side * 0.62, b.faceY + 1.75, z), RED)
		b:cone(0.8, 1.3, at(side * 0.62, b.faceY - 0.8, z) * turn(180), rgb(255, 150, 40), NEON)
	end
end

function extras.antenna(b)
	b:cylinder(1.4, 0.16, at(0, b.top + 0.5, 0), STEEL, METAL)
	b:ball(0.6, at(0, b.top + 1.35, 0), rgb(255, 50, 50), NEON)
	b:block(Vector3.new(b.eyeX * 1.6, 0.16, 0.2), b:front(1, 0, b.faceY - b.eye * 0.85, 0.2), rgb(60, 235, 255), NEON)
end

function extras.robotArms(b)
	for _, side in { -1, 1 } do
		local shoulder = at(side * b.look.width * 0.46, b.faceY + 0.3, 0)
		b:ball(0.8, shoulder, STEEL, METAL)
		b:cylinder(1.7, 0.4, shoulder * turn(0, 0, side * 28) * at(0, -0.85, 0), rgb(120, 130, 140), METAL)
		b:block(Vector3.new(0.75, 0.55, 0.9), shoulder * turn(0, 0, side * 28) * at(0, -1.85, 0), rgb(255, 180, 40))
	end
end

function extras.halo(b)
	for i = 0, 9 do
		b:block(Vector3.new(0.95, 0.18, 0.24), at(0, b.top + 0.85, 0) * turn(0, i * 36) * at(0, 0, 1.35), rgb(255, 225, 90), NEON)
	end
end

function extras.wings(b)
	for _, side in { -1, 1 } do
		for i, length in { 3.4, 2.9, 2.2 } do
			local root = at(side * 0.7, b.base + b.look.height * 0.5 - i * 0.55, b.look.width * 0.3)
			local place = root * turn(0, side * 22) * turn(0, 0, side * (44 - i * 16)) * at(side * length / 2, 0, 0)
			b:block(Vector3.new(length, 0.75, 0.18), place, WHITE)
		end
	end
end

function extras.horns(b)
	for _, side in { -1, 1 } do
		b:cone(0.75, 1.9, at(side * 0.55, b.top - 1.15, 0) * turn(0, 0, side * -32), rgb(240, 225, 190))
	end
	for i = 1, 3 do
		b:cone(0.6, 0.9, at(0, b.base + b.look.height * (0.24 + i * 0.17), b.look.width * (0.44 - i * 0.09)) * turn(60), rgb(255, 120, 40))
	end
end

function extras.dragonWings(b)
	local color = rgb(150, 30, 45)
	for _, side in { -1, 1 } do
		local root = at(side * 0.9, b.base + b.look.height * 0.42, b.look.width * 0.28) * turn(0, side * 22)
		b:block(Vector3.new(3.8, 0.32, 0.32), root * turn(0, 0, side * 32) * at(side * 1.9, 0, 0), rgb(90, 18, 30))
		-- перепонка: клин острым углом наружу
		b:add("WedgePart", Vector3.new(0.14, 1.9, 3), root * at(side * 1.6, 0.05, 0.02) * turn(0, side * -90), color)
		b:add("WedgePart", Vector3.new(0.14, 1.5, 3), root * at(side * 1.6, 0.05 - 1.7, 0.02) * turn(0, side * -90) * turn(0, 0, 180), color)
	end
end

function extras.dragonTail(b)
	for i = 0, 3 do
		b:ball(1.25 - i * 0.22, at(math.sin(i) * 0.4, 1.15 - i * 0.18, b.look.width * 0.42 + i * 0.75), b.look.leaf)
	end
	b:cone(0.8, 1.2, at(math.sin(4) * 0.4, 0.5, b.look.width * 0.42 + 2.9) * turn(90), rgb(255, 120, 40))
end

function extras.crown(b)
	local s = b.s
	b:cylinder(0.7 * s, 2.2 * s, b.hat * at(0, 0.2 * s, 0), GOLD, METAL)
	b:ball(1.8 * s, b.hat * at(0, 0.65 * s, 0), rgb(150, 30, 60))
	for i = 0, 5 do
		local place = b.hat * turn(0, i * 60) * at(0, 0.5 * s, -0.95 * s)
		b:cone(0.6 * s, 1.15 * s, place, GOLD, METAL)
		if i % 2 == 0 then
			b:ball(0.34 * s, place * at(0, -0.28 * s, -0.16 * s), rgb(255, 50, 90), NEON)
		end
	end
end

function extras.cape(b)
	local width, height = b.look.width * 0.86, b.look.height * 0.66
	local place = at(0, b.base + b.look.height * 0.36, b.look.width * 0.42) * turn(-14)
	b:block(Vector3.new(width, height, 0.2), place, rgb(190, 25, 45), Enum.Material.Fabric)
	b:cylinder(width * 0.9, 0.55, place * at(0, height / 2, 0) * turn(0, 0, 90), WHITE, Enum.Material.Fabric)
end

function extras.saucer(b)
	local y = b.base + b.look.height * 0.5
	b:cylinder(0.4, b.look.width + 2, at(0, y, 0), rgb(150, 160, 175), METAL)
	b:cylinder(0.7, b.look.width + 0.6, at(0, y, 0), rgb(95, 105, 125), METAL)
	for i = 0, 7 do
		local color = if i % 2 == 0 then rgb(255, 235, 60) else rgb(255, 70, 200)
		b:ball(0.55, at(0, y, 0) * turn(0, i * 45) * at(0, 0, b.look.width / 2 + 0.85), color, NEON)
	end
end

function extras.alienAntennas(b)
	for _, side in { -1, 1 } do
		local place = at(0, b.top - 0.7, 0) * turn(0, 0, side * -28)
		b:cylinder(2, 0.14, place * at(0, 1, 0), rgb(40, 190, 90))
		b:ball(0.55, place * at(0, 2.1, 0), rgb(255, 235, 60), NEON)
	end
end

function extras.rings(b)
	local center = at(0, b.base + b.look.height * 0.45, 0)
	for i, tilt in { 16, -20 } do
		b:cylinder(0.07, b.look.width + 2.6 - i * 0.7, center * turn(tilt, 0, tilt * 0.6), rgb(165, 80, 255), NEON).Transparency = 0.6
	end
	for i = 0, 6 do
		b:ball(0.28, center * turn(16, 0, 9.6) * turn(0, i * 51) * at(0, 0, b.look.width / 2 + 0.75), WHITE, NEON)
	end
end

function extras.bigStar(b)
	local center = at(0, b.top + 0.75, 0)
	for _, angle in { 0, 45 } do
		b:block(Vector3.new(1.6, 1.6, 0.45), center * turn(0, 0, angle), GOLD, NEON)
	end
	b:ball(1.1, center, rgb(255, 245, 190), NEON)
end

function extras.gifts(b)
	local place = b.look.width * 0.44
	local list = {
		{ -place, -place, 1.3, RED, GOLD }, { place, -place, 1.1, rgb(60, 130, 235), WHITE },
		{ place, place, 1.4, rgb(150, 60, 210), GOLD }, { -place, place, 1.2, rgb(40, 165, 90), RED },
	}
	for _, gift in list do
		local size = gift[3]
		local center = at(gift[1], size / 2, gift[2]) * turn(0, gift[1] * 12)
		b:block(Vector3.one * size, center, gift[4])
		b:block(Vector3.new(size * 1.04, size * 1.04, size * 0.22), center, gift[5])
		b:block(Vector3.new(size * 0.22, size * 1.04, size * 1.04), center, gift[5])
	end
end

TreeBuilder.extras = extras

---------------------------------------------------------------- СБОРКА ЁЛКИ

local function newModel(name)
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- ёлку видно всегда и целиком
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Massless = true
	root.CFrame = CFrame.new()
	root.Parent = model
	model.PrimaryPart = root
	return model, root
end

local function build(treeId, mutationId)
	local info = Config.TreeById[treeId]
	local look = info.look
	local model, root = newModel(treeId)
	local b = setmetatable({ model = model, root = root, look = look, tiers = {}, maxY = 0 }, Builder)

	b.base = 1.5 -- на этой высоте начинается хвоя
	b.eye = math.clamp(look.width * 0.185, 0.6, 1.05)
	b.eyeX = math.clamp(look.width * 0.12, 0.36, 0.68)

	-- валенки и ствол
	local trunk = look.trunk or WOOD
	for _, side in { -1, 1 } do
		b:block(Vector3.new(0.85, 0.75, 1.25), at(side * 0.55, 0.375, -0.12), rgb(92, 84, 80), Enum.Material.Fabric)
	end
	b:cylinder(b.base, math.clamp(look.width * 0.24, 0.8, 1.4), at(0, b.base / 2 + 0.5, 0), trunk, Enum.Material.Wood)

	-- ярусы хвои
	local count = look.tiers
	local step = look.height / (count + 0.6)
	local fluffy = if table.find(look.extras or {}, "sticks") then 0.85 else 1.6 -- лысая ёлка с просветами
	for i = 1, count do
		table.insert(b.tiers, {
			y = b.base + (i - 1) * step,
			width = look.width * (1 - 0.85 * (i - 1) / count),
			height = step * fluffy,
		})
	end
	local last = b.tiers[count]
	b.top = last.y + last.height
	b.faceY = b.tiers[1].y + b.tiers[1].height * 0.42
	b.hat = at(0, last.y + last.height * 0.42, 0)
	b.tip = last.height * 0.58
	b.s = math.max(last.width * 0.58 / 1.35, 0.8)
	if fluffy < 1 then
		b:cylinder(look.height, 0.55, at(0, b.base + look.height / 2, 0), trunk, Enum.Material.Wood)
	end

	for i, tier in b.tiers do
		local color = if look.leaf2 and i % 2 == 0 then look.leaf2 else look.leaf
		local material = look.material or Enum.Material.SmoothPlastic
		local reflectance, transparency = 0, 0
		if mutationId == "gold" then
			color, material, reflectance = rgb(255, 196, 40):Lerp(rgb(255, 222, 110), i / count), Enum.Material.Foil, 0.1
		elseif mutationId == "diamond" then
			color, material, reflectance, transparency = rgb(95, 215, 255):Lerp(WHITE, i / count * 0.4), GLASS, 0.25, 0.12
		elseif mutationId == "rainbow" then
			color, material = Color3.fromHSV((i - 1) / count, 0.72, 1), NEON
		end
		for _, part in b:cone(tier.width, tier.height, at(0, tier.y, 0), color, material) do
			part.Name = "Leaf"
			part.Reflectance = reflectance
			part.Transparency = transparency
			part:SetAttribute("Tier", i)
		end

		if mutationId == "snow" then
			-- снежная шапка на каждом ярусе
			b:cone(tier.width * 0.62 + 0.16, tier.height * 0.62 + 0.12, at(0, tier.y + tier.height * 0.4, 0), WHITE, Enum.Material.Snow)
		end
		if look.trim then
			local size = tier.width + 0.12
			b:block(Vector3.new(size, 0.2, size), at(0, tier.y, 0), look.trim, if look.trimNeon then NEON else nil)
		end
		if look.balls then
			for corner = 0, 3 do
				local color2 = look.balls[(i + corner) % #look.balls + 1]
				local place = at(0, tier.y - 0.12, 0) * turn(0, corner * 90 + 45) * at(0, 0, tier.width * 0.68)
				b:ball(0.66, place, color2, if look.ballsNeon then NEON else nil)
			end
		end
	end

	if look.star then
		local center = at(0, b.top + 0.35, 0)
		b:block(Vector3.new(1, 1, 0.3), center, look.star, NEON)
		b:block(Vector3.new(1, 1, 0.3), center * turn(0, 0, 45), look.star, NEON)
	end

	-- лицо
	local drawEye = eyes[look.eyes or "normal"]
	drawEye(b, -b.eyeX, b.eye)
	drawEye(b, b.eyeX, b.eye)
	if not look.eyes then
		b:block(Vector3.new(b.eye * 0.7, 0.16, 0.12), b:front(1, 0, b.faceY - b.eye * 0.72, 0.06), rgb(120, 25, 35))
	end

	for _, name in look.extras or {} do
		local draw = extras[name]
		if draw then
			draw(b)
		else
			warn(`TreeBuilder: нет украшения «{name}» (ёлка {treeId})`)
		end
	end

	if mutationId then
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(Config.MutationById[mutationId].color)
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
		sparkles.LightEmission = 0.7
		sparkles.Lifetime = NumberRange.new(1, 1.8)
		sparkles.Rate = 7
		sparkles.Speed = NumberRange.new(1, 2.5)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Parent = root
	end

	model:SetAttribute("TreeId", treeId)
	model:SetAttribute("Mutation", mutationId)
	model:SetAttribute("Height", b.maxY)
	return model
end

---------------------------------------------------------------- ДЛЯ ДРУГИХ СКРИПТОВ

local templates = {}

-- Готовая модель ёлки (каждый раз новая копия)
function TreeBuilder.new(treeId, mutationId)
	local key = `{treeId}:{mutationId or ""}`
	if not templates[key] then
		templates[key] = build(treeId, mutationId)
	end
	return templates[key]:Clone()
end

return TreeBuilder
