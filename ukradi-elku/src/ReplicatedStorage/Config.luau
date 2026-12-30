--[[
	УКРАДИ ЁЛКУ — НАСТРОЙКИ ИГРЫ

	Здесь собран весь баланс: цены, доход, редкости, предметы, события.
	Меняй числа и названия здесь, остальные скрипты трогать не нужно.
]]

local Config = {}

local rgb = Color3.fromRGB

---------------------------------------------------------------- ОСНОВНОЕ

Config.StartMoney = 100 -- деньги новичка
Config.StudioMoney = nil -- для проверки в Studio: поставь, например, 1e9. В настоящей игре не действует

Config.WalkSpeed = 20 -- обычная скорость
Config.CarrySpeed = 14 -- скорость с украденной ёлкой в руках

Config.LockTime = 60 -- на сколько секунд закрывается база
Config.StealHold = 1.5 -- сколько секунд держать кнопку, чтобы украсть или продать
Config.SellShare = 0.5 -- какую часть цены возвращает продажа

Config.StartSlots = 8 -- мест для ёлок у новичка, перерождения добавляют ещё
Config.MaxSlots = 16 -- столько мест построено на каждой базе

Config.OfflineHours = 3 -- сколько часов ёлки работают, пока игрока нет
Config.OfflineShare = 0.25 -- какую часть обычного дохода они при этом дают
Config.IndexBonus = 0.01 -- +1% к доходу за каждую новую ёлку в коллекции

---------------------------------------------------------------- РЕДКОСТИ
-- weight — как часто ёлки этой редкости выезжают на ленту (больше = чаще)

Config.Rarities = {
	{ id = "common", name = "Обычная", weight = 480, color = rgb(190, 200, 205) },
	{ id = "rare", name = "Редкая", weight = 270, color = rgb(80, 170, 255) },
	{ id = "epic", name = "Эпическая", weight = 150, color = rgb(190, 95, 255) },
	{ id = "legendary", name = "Легендарная", weight = 70, color = rgb(255, 195, 40) },
	{ id = "mythic", name = "Мифическая", weight = 24, color = rgb(255, 75, 95) },
	{ id = "divine", name = "Божественная", weight = 5, color = rgb(120, 255, 235) },
	{ id = "secret", name = "Секретная", weight = 1, color = rgb(255, 120, 230) },
}

---------------------------------------------------------------- МУТАЦИИ
-- Любая ёлка может выехать мутантом: цена та же, а доход выше в mult раз.

Config.Mutations = {
	{ id = "snow", name = "Снежная", mult = 1.5, chance = 0.08, color = rgb(225, 245, 255) },
	{ id = "gold", name = "Золотая", mult = 2, chance = 0.04, color = rgb(255, 205, 60) },
	{ id = "diamond", name = "Алмазная", mult = 3, chance = 0.015, color = rgb(120, 230, 255) },
	{ id = "rainbow", name = "Радужная", mult = 6, chance = 0.004, color = rgb(255, 130, 220) },
}

---------------------------------------------------------------- ЁЛКИ
--[[
	price  — цена на ленте
	income — доллары в секунду
	look   — внешность:
	    leaf, leaf2 — цвет хвои (leaf2 красит ярусы через один)
	    tiers, width, height — сколько ярусов, ширина и высота
	    balls — цвета шариков, star — цвет звезды
	    extras — украшения из TreeBuilder (шапки, крылья и так далее)
]]

local GREEN = rgb(56, 142, 76)
local BALLS = { rgb(235, 60, 60), rgb(255, 200, 60), rgb(70, 150, 255) }
local GOLD_STAR = rgb(255, 214, 70)

Config.Trees = {
	-- Обычные
	{ id = "malyshka", name = "Ёлка-Малышка", rarity = "common", price = 25, income = 1,
		look = { leaf = rgb(96, 176, 92), tiers = 2, width = 3.6, height = 3.6 } },
	{ id = "metelka", name = "Ёлка-Метёлка", rarity = "common", price = 120, income = 3,
		look = { leaf = rgb(150, 160, 70), tiers = 4, width = 2.8, height = 6.4, trunk = rgb(150, 110, 60) } },
	{ id = "lysaya", name = "Лысая Ёлка", rarity = "common", price = 300, income = 7,
		look = { leaf = rgb(170, 130, 70), tiers = 3, width = 3.8, height = 5.6, extras = { "sticks" } } },
	{ id = "dachnaya", name = "Дачная Ёлка", rarity = "common", price = 700, income = 14,
		look = { leaf = GREEN, tiers = 3, width = 4.8, height = 5.4, extras = { "strawHat" } } },

	-- Редкие
	{ id = "pacan", name = "Ёлка-Пацан", rarity = "rare", price = 1500, income = 26,
		look = { leaf = rgb(38, 72, 120), tiers = 3, width = 4.8, height = 5.4, trim = rgb(255, 255, 255), extras = { "cap" } } },
	{ id = "naryadnaya", name = "Нарядная Ёлка", rarity = "rare", price = 3000, income = 45,
		look = { leaf = GREEN, tiers = 3, width = 5.4, height = 6.2, balls = BALLS, star = GOLD_STAR } },
	{ id = "povar", name = "Ёлка-Повар", rarity = "rare", price = 5500, income = 75,
		look = { leaf = rgb(120, 190, 110), tiers = 3, width = 5, height = 5.4, extras = { "chefHat", "mustache" } } },
	{ id = "otlichnitsa", name = "Ёлка-Отличница", rarity = "rare", price = 9000, income = 110,
		look = { leaf = rgb(70, 150, 130), tiers = 3, width = 5, height = 6, extras = { "glasses", "bow" } } },

	-- Эпические
	{ id = "pirat", name = "Ёлка-Пират", rarity = "epic", price = 18e3, income = 190,
		look = { leaf = rgb(60, 90, 80), tiers = 3, width = 5.4, height = 5.8, extras = { "pirateHat", "eyePatch" } } },
	{ id = "nindzya", name = "Ёлка-Ниндзя", rarity = "epic", price = 30e3, income = 290,
		look = { leaf = rgb(38, 38, 48), tiers = 4, width = 4.8, height = 6.6, extras = { "headband", "katana" } } },
	{ id = "didzhey", name = "Ёлка-Диджей", rarity = "epic", price = 50e3, income = 440,
		look = { leaf = rgb(90, 40, 140), leaf2 = rgb(30, 160, 190), tiers = 3, width = 5.2, height = 6, extras = { "headphones", "equalizer" } } },
	{ id = "kovboy", name = "Ёлка-Ковбой", rarity = "epic", price = 80e3, income = 650,
		look = { leaf = rgb(150, 95, 50), leaf2 = rgb(120, 72, 38), tiers = 3, width = 5.2, height = 5.8, extras = { "cowboyHat", "mustache" } } },

	-- Легендарные
	{ id = "snegurochka", name = "Ёлка-Снегурочка", rarity = "legendary", price = 150e3, income = 1100,
		look = { leaf = rgb(125, 200, 245), leaf2 = rgb(235, 248, 255), tiers = 3, width = 5.4, height = 6.4, extras = { "kokoshnik", "braid" } } },
	{ id = "moroz", name = "Ёлка Дед Мороз", rarity = "legendary", price = 280e3, income = 1900,
		look = { leaf = rgb(200, 40, 45), tiers = 3, width = 5.8, height = 6.2, trim = rgb(255, 255, 255), extras = { "santaHat", "beard" } } },
	{ id = "rycar", name = "Ёлка-Рыцарь", rarity = "legendary", price = 500e3, income = 3100,
		look = { leaf = rgb(150, 158, 170), tiers = 3, width = 5.4, height = 6, material = Enum.Material.Metal, extras = { "helmet", "swordAndShield" } } },

	-- Мифические
	{ id = "vulkan", name = "Ёлка-Вулкан", rarity = "mythic", price = 1.2e6, income = 6500,
		look = { leaf = rgb(52, 40, 40), tiers = 3, width = 6, height = 6.4, material = Enum.Material.Slate, trim = rgb(255, 95, 20), trimNeon = true, extras = { "lava" } } },
	{ id = "kosmonavt", name = "Ёлка-Космонавт", rarity = "mythic", price = 2.5e6, income = 12e3,
		look = { leaf = rgb(236, 240, 245), leaf2 = rgb(255, 130, 40), tiers = 3, width = 5.4, height = 6, extras = { "spaceHelmet", "jetpack" } } },
	{ id = "robot", name = "Ёлка-Робот", rarity = "mythic", price = 5e6, income = 22e3,
		look = { leaf = rgb(95, 110, 125), leaf2 = rgb(60, 72, 86), tiers = 4, width = 5.6, height = 6.8, material = Enum.Material.DiamondPlate, eyes = "robot", extras = { "antenna", "robotArms" } } },

	-- Божественные
	{ id = "angel", name = "Ёлка-Ангел", rarity = "divine", price = 15e6, income = 55e3,
		look = { leaf = rgb(255, 250, 235), tiers = 4, width = 5.4, height = 7, trim = rgb(255, 220, 110), trimNeon = true, extras = { "halo", "wings" } } },
	{ id = "drakon", name = "Ёлка-Дракон", rarity = "divine", price = 35e6, income = 115e3,
		look = { leaf = rgb(30, 120, 70), leaf2 = rgb(20, 90, 55), tiers = 4, width = 5.8, height = 7, eyes = "dragon", extras = { "horns", "dragonWings", "dragonTail" } } },
	{ id = "imperator", name = "Ёлка-Император", rarity = "divine", price = 80e6, income = 240e3,
		look = { leaf = rgb(100, 40, 160), tiers = 4, width = 5.8, height = 7, trim = rgb(255, 205, 60), extras = { "crown", "cape" } } },

	-- Секретные
	{ id = "prishelec", name = "Ёлка-Пришелец", rarity = "secret", price = 250e6, income = 650e3,
		look = { leaf = rgb(110, 255, 120), leaf2 = rgb(40, 190, 90), tiers = 4, width = 4.6, height = 7, material = Enum.Material.Neon, eyes = "alien", extras = { "saucer", "alienAntennas" } } },
	{ id = "dyra", name = "Ёлка — Чёрная Дыра", rarity = "secret", price = 750e6, income = 1.7e6,
		look = { leaf = rgb(12, 8, 22), tiers = 4, width = 5.6, height = 7.4, trim = rgb(170, 70, 255), trimNeon = true, eyes = "void", extras = { "rings" } } },
	{ id = "ta_samaya", name = "Та Самая Ёлка", rarity = "secret", price = 2e9, income = 4e6,
		look = { leaf = rgb(24, 130, 62), leaf2 = rgb(34, 160, 78), tiers = 5, width = 6.4, height = 8.6, balls = { rgb(255, 60, 60), rgb(255, 215, 70), rgb(80, 170, 255), rgb(255, 110, 220) }, ballsNeon = true, trim = rgb(255, 214, 70), trimNeon = true, extras = { "bigStar", "gifts" } } },
}

---------------------------------------------------------------- ЛЕНТА

Config.Belt = {
	Speed = 7, -- скорость ленты
	Interval = 2.5, -- раз в сколько секунд выезжает новая ёлка
	WalkSpeed = 18, -- с какой скоростью купленная ёлка скачет на базу
	-- гарантированные ёлки: раз в every секунд обязательно выезжает такая редкость
	Guaranteed = {
		{ rarity = "legendary", every = 5 * 60 },
		{ rarity = "mythic", every = 15 * 60 },
	},
}

---------------------------------------------------------------- ПРЕДМЕТЫ ИЗ МАГАЗИНА
--[[
	kind — что предмет делает:
	    bat      — бьёт тех, кто перед тобой (игрок получает только лучшую биту)
	    snowball — летит далеко и сбивает с ног
	    boots    — ускоряет на время
	    trap     — ставит ловушку на землю
	    cloak    — делает невидимым на время
]]

Config.Gear = {
	{ id = "candy", kind = "bat", name = "Леденец", icon = "🍭", price = 0, power = 45, stun = 1.6, cooldown = 1, reach = 9,
		color = rgb(255, 60, 70), about = "Бей вора: он уронит твою ёлку, и она вернётся на место." },
	{ id = "snowball", kind = "snowball", name = "Снежок", icon = "❄️", price = 2500, power = 35, stun = 1.3, cooldown = 4, reach = 80,
		about = "Летит далеко и сам наводится на того, кто впереди." },
	{ id = "icicle", kind = "bat", name = "Ледяная бита", icon = "🧊", price = 12e3, power = 70, stun = 2.2, cooldown = 0.9, reach = 10,
		color = rgb(130, 220, 255), about = "Бьёт сильнее леденца и оглушает дольше." },
	{ id = "boots", kind = "boots", name = "Валенки-скороходы", icon = "👢", price = 30e3, speed = 1.7, time = 6, cooldown = 18,
		about = "Бегом! Скорость ×1,7 на 6 секунд. С ёлкой в руках не работают." },
	{ id = "trap", kind = "trap", name = "Подарок-ловушка", icon = "🎁", price = 75e3, stun = 3.5, cooldown = 10, limit = 3, life = 150,
		about = "Поставь у базы: кто наступит, замрёт на 3,5 секунды." },
	{ id = "cloak", kind = "cloak", name = "Шапка-невидимка", icon = "🎩", price = 250e3, time = 8, cooldown = 30,
		about = "8 секунд тебя никто не видит. Кража снимает невидимость." },
	{ id = "goldbat", kind = "bat", name = "Золотая бита", icon = "🏆", price = 2e6, power = 110, stun = 3, cooldown = 0.8, reach = 12,
		color = rgb(255, 205, 60), about = "Лучшая бита в игре. Вор улетит в сугроб." },
}

---------------------------------------------------------------- ПЕРЕРОЖДЕНИЯ
--[[
	Перерождение забирает деньги и все ёлки, но навсегда даёт:
	    mult  — множитель дохода
	    money — деньги на новый старт
	    +1 место для ёлок и +10 секунд к блокировке базы (см. Config.RebirthLock)
	Чтобы переродиться, нужны cost долларов и need.count ёлок редкости need.rarity
	(или выше) на базе.
]]

Config.RebirthLock = 10

Config.Rebirths = {
	{ cost = 250e3, need = { rarity = "epic", count = 1 }, mult = 1.5, money = 1e3 },
	{ cost = 1.5e6, need = { rarity = "legendary", count = 1 }, mult = 2, money = 5e3 },
	{ cost = 7.5e6, need = { rarity = "legendary", count = 2 }, mult = 2.5, money = 25e3 },
	{ cost = 30e6, need = { rarity = "mythic", count = 1 }, mult = 3, money = 100e3 },
	{ cost = 120e6, need = { rarity = "mythic", count = 2 }, mult = 4, money = 500e3 },
	{ cost = 500e6, need = { rarity = "divine", count = 1 }, mult = 5, money = 2e6 },
	{ cost = 2e9, need = { rarity = "divine", count = 2 }, mult = 7, money = 10e6 },
	{ cost = 10e9, need = { rarity = "secret", count = 1 }, mult = 10, money = 50e6 },
}

---------------------------------------------------------------- СОБЫТИЯ
--[[
	Раз в Every секунд на сервере начинается случайное событие на Time секунд.
	mutation — во сколько раз чаще мутации, luck — во сколько раз чаще редкие ёлки,
	only — если указано, растёт шанс только этой мутации.
]]

Config.Events = {
	Every = 420,
	Time = 90,
	List = {
		{ id = "blizzard", name = "МЕТЕЛЬ", about = "Снежных ёлок в 5 раз больше!", mutation = 5, only = "snow", color = rgb(190, 230, 255) },
		{ id = "goldrush", name = "ЗОЛОТАЯ ЛИХОРАДКА", about = "Золотых ёлок в 6 раз больше!", mutation = 6, only = "gold", color = rgb(255, 205, 60) },
		{ id = "newyear", name = "НОВОГОДНЯЯ НОЧЬ", about = "Редкие ёлки и мутации в 3 раза чаще!", mutation = 3, luck = 3, color = rgb(255, 120, 200) },
	},
}

---------------------------------------------------------------- СНЕГОВИКИ-СОСЕДИ
--[[
	Пока игроков мало, пустые базы занимают снеговики, чтобы было у кого воровать.
	Обокрал снеговика — он просыпается и бежит за тобой.
]]

Config.Bots = {
	FillTo = 4, -- вместе с игроками занято столько баз (0 = снеговики выключены)
	Trees = 5, -- сколько ёлок стоит у снеговика
	Regrow = 40, -- через сколько секунд вместо украденной появится новая
	WakeUp = 1.5, -- сколько секунд снеговик просыпается
	ChaseTime = 25, -- через столько секунд погони он устаёт
	OpenTime = 50, -- сколько секунд база снеговика открыта
	LockTime = 25, -- и сколько закрыта
	List = {
		{ name = "Снежок", speed = 15, rarities = { common = 70, rare = 30 }, scarf = rgb(70, 160, 255) },
		{ name = "Пломбир", speed = 16.5, rarities = { common = 30, rare = 60, epic = 10 }, scarf = rgb(80, 200, 110) },
		{ name = "Генерал Сугроб", speed = 18, rarities = { rare = 60, epic = 36, legendary = 4 }, scarf = rgb(230, 60, 60) },
	},
}

---------------------------------------------------------------- ЗВУКИ
-- Встроенные звуки Roblox. Свои вставляй так: "rbxassetid://НОМЕР"

Config.Sounds = {
	click = "rbxasset://sounds/clickfast.wav",
	money = "rbxasset://sounds/electronicpingshort.wav",
	buy = "rbxasset://sounds/switch.wav",
	good = "rbxasset://sounds/victory.wav",
	bad = "rbxasset://sounds/uuhhh.mp3",
	hit = "rbxasset://sounds/swordslash.wav",
	alarm = "rbxasset://sounds/bass.wav",
}

---------------------------------------------------------------- ПОИСК ПО ID (не меняй)

local function indexById(list)
	local map = {}
	for order, item in list do
		item.order = order
		map[item.id] = item
	end
	return map
end

Config.RarityById = indexById(Config.Rarities)
Config.MutationById = indexById(Config.Mutations)
Config.TreeById = indexById(Config.Trees)
Config.GearById = indexById(Config.Gear)
Config.EventById = indexById(Config.Events.List)

-- Доход ёлки в секунду с учётом мутации (без множителей игрока)
function Config.incomeOf(treeId, mutationId)
	local mutation = Config.MutationById[mutationId]
	return Config.TreeById[treeId].income * (if mutation then mutation.mult else 1)
end

-- «Золотая Ёлка-Пират»
function Config.nameOf(treeId, mutationId)
	local mutation = Config.MutationById[mutationId]
	local name = Config.TreeById[treeId].name
	return if mutation then `{mutation.name} {name}` else name
end

-- Сколько мест и какой множитель даёт число перерождений
function Config.slotsFor(rebirths)
	return math.min(Config.StartSlots + rebirths, Config.MaxSlots)
end

function Config.rebirthMult(rebirths)
	local step = Config.Rebirths[math.min(rebirths, #Config.Rebirths)]
	return if step then step.mult else 1
end

function Config.lockTimeFor(rebirths)
	return Config.LockTime + Config.RebirthLock * rebirths
end

return Config
