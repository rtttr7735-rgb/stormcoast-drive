--[[ Сценарии проверки игры. Запускает их tests.luau. ]]

local roblox = require("@lune/roblox")

local Engine = require("./sim/engine")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local data = Engine.data

local scenarios = {}
local order = {}

local function scenario(name, callback)
	scenarios[name] = callback
	table.insert(order, name)
end

---------------------------------------------------------------- ПОМОЩНИКИ

local server = {} -- серверные модули: server.Bases, server.Stealing, ...
local Config

local function check(condition, message)
	if not condition then
		error("ПРОВЕРКА: " .. message, 2)
	end
end

local function equal(actual, expected, message)
	if actual ~= expected then
		error(`ПРОВЕРКА: {message}: ожидалось {expected}, получено {actual}`, 2)
	end
end

local function near(actual, expected, allowed, message)
	if math.abs(actual - expected) > allowed then
		error(`ПРОВЕРКА: {message}: ожидалось около {expected}, получено {actual}`, 2)
	end
end

local function start()
	Engine.mount("src")
	Engine.startServer()
	local folder = Engine.service("ServerScriptService")
	for _, module in folder:GetChildren() do
		if module.ClassName == "ModuleScript" then
			server[module.Name] = Engine.require(module)
		end
	end
	Config = Engine.require(Engine.service("ReplicatedStorage").Config)
end

-- Выполнить код от имени сервера
local function as(callback, ...)
	return Engine.as(Engine.serverContext, callback, ...)
end

local function join(name, withClient, userId)
	local player = Engine.addPlayer(name, withClient, userId)
	check(Engine.waitUntil(function()
		return player:GetAttribute("Loaded")
	end, 10), `{name}: данные не загрузились`)
	check(Engine.waitUntil(function()
		local root, base = Engine.rootOf(player), server.Bases.of(player)
		return root and root:IsDescendantOf(Engine.workspace) and server.Bases.contains(base, root.Position, 0)
	end, 10), `{name}: игрок не попал на свою базу`)
	Engine.run(0.7)
	return player
end

local function baseOf(player)
	return server.Bases.of(player)
end

local function money(player)
	return player:GetAttribute("Money")
end

-- Место перед ёлкой на базе: у плиты, где забирают деньги
local function front(slot)
	return slot.pad.Position
end

local function gate(base)
	return server.Bases.point(base, 0, -5).Position
end

local function put(player, index, id, mutation)
	local base = baseOf(player)
	as(server.Bases.put, base, base.slots[index], id, mutation)
	return base.slots[index]
end

local function promptOf(model)
	return model:FindFirstChildWhichIsA("ProximityPrompt", true)
end

-- Дойти до чужой ёлки через ворота и схватить её
local function grab(thief, base, slot)
	check(Engine.walk(thief, gate(base)), "вор не дошёл до ворот")
	check(Engine.walk(thief, server.Bases.point(base, 0, 10).Position), "вор не вошёл на базу")
	check(Engine.walk(thief, front(slot)), "вор не дошёл до ёлки")
	return Engine.usePrompt(thief, promptOf(slot.model))
end

local function runHome(thief)
	local home = baseOf(thief)
	local root = Engine.rootOf(thief)
	local inside = server.Bases.at(root.Position)
	if inside then
		Engine.walk(thief, server.Bases.point(inside, 0, 10).Position)
		Engine.walk(thief, gate(inside))
	end
	Engine.walk(thief, gate(home))
	Engine.walk(thief, server.Bases.point(home, 0, 10).Position)
	Engine.run(0.5)
end

local function unlock(player)
	as(server.Bases.unlock, baseOf(player))
end

local function noBots()
	Config.Bots.FillTo = 0
	as(server.Bots.rebalance)
end

local function treesInState(state)
	local list = {}
	for _, model in Engine.service("CollectionService"):GetTagged("Tree") do
		if model:GetAttribute("State") == state then
			table.insert(list, model)
		end
	end
	return list
end

---------------------------------------------------------------- СЦЕНАРИИ

scenario("запуск", function()
	start()
	equal(#server.Bases.all(), 8, "баз на карте")
	equal(#server.Bots.list(), Config.Bots.FillTo, "снеговиков на пустом сервере")
	local before = #treesInState("Belt")
	check(before >= 5, "лента пуста в начале")
	Engine.run(120, 0.1)
	local after = #treesInState("Belt")
	check(after >= 12 and after <= 24, `на ленте {after} ёлок, ждали 12–24`)
	for _, model in treesInState("Belt") do
		check(math.abs(model.PrimaryPart.Position.X) <= 153, "ёлка уехала за край ленты")
	end
end)

scenario("появление", function()
	-- внешность грузится то мгновенно, то долго: игрок всё равно должен оказаться дома с леденцом
	for _, avatarTime in { 0, 0.05, 2.5 } do
		Engine.avatarTime = avatarTime
		if not server.Bases then
			start()
		end
		local anna = join("Anna")
		check(anna.Backpack:FindFirstChild("🍭 Леденец"), "нет леденца")
		for _ = 1, 2 do
			anna.Character.Humanoid.Health = 0
			Engine.run(3.2 + avatarTime)
			Engine.run(0.8)
			local root = Engine.rootOf(anna)
			check(root and server.Bases.contains(baseOf(anna), root.Position, 0), `после возрождения игрок не дома (внешность грузилась {avatarTime} с)`)
			check(anna.Backpack:FindFirstChild("🍭 Леденец"), "после возрождения нет леденца")
			equal(#anna.Backpack:GetChildren(), 1, "предметов в рюкзаке")
			equal(anna.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "скорость после возрождения")
		end
		Engine.removePlayer(anna)
		Engine.run(2)
	end
end)

scenario("покупка", function()
	start()
	local anna = join("Anna")
	local base = baseOf(anna)
	check(base, "у игрока нет базы")
	equal(money(anna), Config.StartMoney, "деньги новичка")
	check(server.Bases.contains(base, Engine.rootOf(anna).Position, 0), "игрок появился не на своей базе")
	check(server.Bases.isLocked(base), "база новичка сначала закрыта")

	local model = as(server.Conveyor.spawn, "malyshka", nil, 120)
	Engine.walk(anna, gate(base))
	-- издалека купить нельзя, даже если подделать нажатие
	Engine.Instances.fire(promptOf(model), "Triggered", anna)
	Engine.flush()
	if (Engine.rootOf(anna).Position - model.PrimaryPart.Position).Magnitude > 25 then
		equal(money(anna), Config.StartMoney, "ёлку купили издалека")
	end
	local at = server.Trees.position(model)
	Engine.teleport(anna, at + Vector3.new(3, 0, 8))
	check(Engine.usePrompt(anna, promptOf(model)), "кнопка покупки недоступна рядом с ёлкой")
	equal(money(anna), Config.StartMoney - 25, "цена ёлки")
	equal(base.slots[1].state, "coming", "ёлка пошла на место")
	check(Engine.waitUntil(function()
		return base.slots[1].state == "idle"
	end, 30, 0.1), "ёлка не дошла до места")
	check(anna:GetAttribute("Index") == "malyshka", "ёлка не попала в коллекцию")

	-- доход: 1 в секунду и +1% за одну ёлку в коллекции
	local slot = base.slots[1]
	Engine.run(20, 0.1)
	local before = money(anna)
	Engine.teleport(anna, front(slot))
	Engine.run(0.5)
	near(money(anna) - before, 20, 3, "доход за 20 секунд")

	-- продажа: половина цены
	Engine.run(0.5)
	before = money(anna)
	check(Engine.usePrompt(anna, promptOf(slot.model)), "кнопка продажи недоступна")
	near(money(anna) - before, 12, 3, "деньги за продажу")
	equal(slot.state, "empty", "место после продажи")
end)

scenario("покупка: отказы", function()
	start()
	local anna = join("Anna")
	local base = baseOf(anna)
	local function tryBuy(id)
		local model = as(server.Conveyor.spawn, id, nil, 120)
		Engine.teleport(anna, server.Trees.position(model) + Vector3.new(2, 0, 7))
		Engine.usePrompt(anna, promptOf(model))
		return model
	end
	tryBuy("robot")
	equal(money(anna), Config.StartMoney, "купили ёлку, на которую не хватает денег")
	for i = 1, base.slotCount do
		put(anna, i, "malyshka")
	end
	as(server.PlayerData.give, anna, 1e6)
	local before = money(anna)
	tryBuy("metelka")
	check(money(anna) >= before, "купили ёлку без свободного места")
	-- двое нажали на одну ёлку одновременно: достаётся одному
	local boris = join("Boris")
	as(server.PlayerData.give, boris, 1e6)
	local clara = join("Clara")
	as(server.PlayerData.give, clara, 1e6)
	local model = as(server.Conveyor.spawn, "metelka", nil, 120)
	for _, player in { boris, clara } do
		Engine.teleport(player, server.Trees.position(model) + Vector3.new(2, 0, 7))
	end
	local prompt = promptOf(model)
	Engine.Instances.fire(prompt, "Triggered", boris)
	Engine.Instances.fire(prompt, "Triggered", clara)
	Engine.run(0.2)
	local bought = 0
	for _, player in { boris, clara } do
		if baseOf(player).slots[1].state ~= "empty" then
			bought += 1
		end
	end
	equal(bought, 1, "сколько игроков купили одну ёлку")
end)

scenario("кража", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local slot = put(anna, 4, "pirat", "gold")
	unlock(anna)
	Engine.run(10, 0.1)
	check(grab(boris, baseOf(anna), slot), "кнопка кражи недоступна")
	check(server.Stealing.isCarrying(boris), "вор ничего не несёт")
	equal(boris:GetAttribute("Carrying"), true, "атрибут Carrying")
	local humanoid = boris.Character.Humanoid
	equal(humanoid.WalkSpeed, Config.CarrySpeed, "скорость с ёлкой")
	equal(slot.state, "stolen", "место обокраденного")
	local carried = treesInState("Carried")[1]
	check(carried, "нет ёлки в руках")
	near((carried.PrimaryPart.Position - Engine.rootOf(boris).Position).Magnitude, 2.6, 0.1, "ёлка над головой")
	-- пока несёт — не может купить и взять вторую
	put(anna, 5, "malyshka")
	Engine.usePrompt(boris, promptOf(baseOf(anna).slots[5].model))
	equal(baseOf(anna).slots[5].state, "idle", "взял вторую ёлку")

	runHome(boris)
	check(not server.Stealing.isCarrying(boris), "ёлка не доставлена")
	equal(slot.state, "empty", "место обокраденного после кражи")
	local mine = baseOf(boris).slots[1]
	equal(mine.state, "idle", "место вора")
	equal(mine.id, "pirat", "какая ёлка украдена")
	equal(mine.mutation, "gold", "мутация украденной ёлки")
	equal(boris:GetAttribute("Steals"), 1, "счётчик краж")
	equal(boris.leaderstats["Кражи"].Value, 1, "таблица лидеров")
	equal(#treesInState("Carried"), 0, "лишние ёлки в руках")
	Engine.run(0.5)
	equal(boris.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "скорость после кражи")
end)

scenario("кража: владелец бьёт вора", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local base = baseOf(anna)
	local slot = put(anna, 4, "pirat")
	unlock(anna)
	check(grab(boris, base, slot), "кнопка кражи недоступна")
	Engine.walk(boris, server.Bases.point(base, 0, 12).Position)
	Engine.teleport(anna, server.Bases.point(base, 0, 18).Position)
	Engine.face(anna, Engine.rootOf(boris).Position)
	Engine.equip(anna, "🍭 Леденец")
	Engine.useTool(anna)
	Engine.run(0.1)
	check(not server.Stealing.isCarrying(boris), "после удара вор всё ещё несёт ёлку")
	equal(slot.state, "idle", "ёлка не вернулась")
	check(slot.model and slot.model.Parent, "модель ёлки не вернулась")
	equal(boris.Character.Humanoid.WalkSpeed, 0, "вор не оглушён")
	Engine.run(2)
	equal(boris.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "вор так и остался оглушённым")
end)

scenario("кража: смерть, выход, телепорт", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local base = baseOf(anna)
	local slot = put(anna, 4, "pirat")
	unlock(anna)

	check(grab(boris, base, slot), "кража 1")
	boris.Character.Humanoid.Health = 0
	Engine.run(0.3)
	equal(slot.state, "idle", "вор умер, а ёлка не вернулась")
	Engine.run(4)
	equal(boris.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "скорость после возрождения")
	check(server.Bases.contains(baseOf(boris), Engine.rootOf(boris).Position, 0), "возродился не дома")
	check(boris.Backpack:FindFirstChild("🍭 Леденец"), "после возрождения нет леденца")

	-- упал за край карты: персонаж исчез целиком
	check(grab(boris, base, slot), "кража 2")
	boris.Character:Destroy()
	Engine.run(0.5)
	equal(slot.state, "idle", "персонаж исчез, а ёлка не вернулась")
	as(function()
		boris:LoadCharacterAsync()
	end)
	Engine.run(1)

	-- мгновенно оказался у себя — это взлом, ёлка возвращается
	check(grab(boris, base, slot), "кража 3")
	Engine.teleport(boris, server.Bases.point(baseOf(boris), 0, 10).Position)
	Engine.run(0.5)
	equal(slot.state, "idle", "телепорт с ёлкой засчитан")
	equal(boris:GetAttribute("Steals"), 0, "телепорт засчитан как кража")

	check(grab(boris, base, slot), "кража 4")
	Engine.removePlayer(boris)
	Engine.run(1.5)
	equal(slot.state, "idle", "вор вышел, а ёлка не вернулась")
	equal(#treesInState("Carried"), 0, "ёлка вора осталась висеть")
end)

scenario("кража: владелец вышел", function()
	start()
	noBots()
	local anna, boris = join("Anna", false, 501), join("Boris")
	local slot = put(anna, 4, "pirat")
	unlock(anna)
	check(grab(boris, baseOf(anna), slot), "кража")
	Engine.removePlayer(anna)
	Engine.run(2)
	check(not server.Stealing.isCarrying(boris), "вор несёт ёлку вышедшего игрока")
	equal(#treesInState("Carried"), 0, "ёлка осталась в руках")
	anna = join("Anna", false, 501)
	local kept = 0
	for _, item in baseOf(anna).slots do
		if item.id == "pirat" then
			kept += 1
		end
	end
	equal(kept, 1, "ёлка владельца после возвращения")
end)

scenario("блокировка", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local base = baseOf(anna)
	local slot = put(anna, 4, "pirat")
	-- закрытая база: чужого выносит наружу
	check(server.Bases.isLocked(base), "база закрыта при входе")
	Engine.run(1)
	Engine.teleport(boris, server.Bases.point(base, 0, 20).Position)
	Engine.run(0.5)
	check(not server.Bases.contains(base, Engine.rootOf(boris).Position, 0), "чужак остался на закрытой базе")
	check(base.gate.CanCollide, "ворота закрытой базы не держат")
	-- через минуту открывается
	Engine.run(Config.LockTime, 0.1)
	check(not server.Bases.isLocked(base), "база не открылась")
	check(not base.gate.CanCollide, "ворота остались закрыты")

	-- вор внутри, хозяйка закрывает: ёлка остаётся
	check(grab(boris, base, slot), "кража с открытой базы")
	Engine.teleport(anna, base.lockPad.Position)
	Engine.run(0.5)
	check(server.Bases.isLocked(base), "плита не закрыла базу")
	check(not server.Stealing.isCarrying(boris), "вор унёс ёлку с закрытой базы")
	equal(slot.state, "idle", "ёлка на месте")
	check(server.Bases.contains(base, Engine.rootOf(anna).Position, 0), "хозяйку выкинуло с её базы")
	near(base.lockedUntil - (Engine.epoch + Engine.now), Config.LockTime, 1.5, "время блокировки")
end)

scenario("кража через стену", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local base = baseOf(anna)
	local slot = put(anna, 4, "pirat")
	unlock(anna)
	local beyond = slot.pedestal.CFrame * CFrame.new(0, 0, 6)
	check(not server.Bases.contains(base, beyond.Position, 0), "точка должна быть за стеной")
	Engine.teleport(boris, beyond.Position)
	Engine.usePrompt(boris, promptOf(slot.model))
	Engine.run(0.2)
	check(not server.Stealing.isCarrying(boris), "украл через стену")
	-- и бить через стену нельзя
	Engine.teleport(anna, front(slot))
	Engine.face(boris, Engine.rootOf(anna).Position)
	Engine.equip(boris, "🍭 Леденец")
	Engine.useTool(boris)
	Engine.run(0.2)
	equal(anna.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "ударил через стену")
end)

scenario("перерождение", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local base = baseOf(anna)
	local remotes = Engine.service("ReplicatedStorage").Remotes
	local function ask()
		-- как если бы игрок нажал кнопку
		Engine.Instances.getSignal(data(remotes.ToServer), "OnServerEvent"):Fire(anna, "rebirth")
		Engine.run(0.1)
	end
	ask()
	equal(anna:GetAttribute("Rebirths"), 0, "переродилась без денег")
	as(server.PlayerData.give, anna, Config.Rebirths[1].cost)
	ask()
	equal(anna:GetAttribute("Rebirths"), 0, "переродилась без нужной ёлки")
	put(anna, 1, "pirat")
	local stolen = put(anna, 2, "nindzya")
	unlock(anna)
	check(grab(boris, base, stolen), "кража")
	ask()
	equal(anna:GetAttribute("Rebirths"), 1, "перерождение не сработало")
	equal(money(anna), Config.Rebirths[1].money, "деньги после перерождения")
	equal(anna:GetAttribute("Multiplier"), Config.Rebirths[1].mult, "множитель")
	equal(base.slotCount, Config.StartSlots + 1, "места после перерождения")
	check(not server.Stealing.isCarrying(boris), "ёлка перерождённой осталась у вора")
	for _, slot in base.slots do
		equal(slot.state, "empty", `место {slot.index} после перерождения`)
	end
	put(anna, 1, "malyshka")
	near(base.slots[1].rate, 1.5, 0.001, "доход с множителем")
end)

scenario("снеговики", function()
	start()
	local anna = join("Anna")
	equal(#server.Bots.list(), Config.Bots.FillTo - 1, "снеговиков при одном игроке")
	-- самый быстрый снеговик ловит вора
	local bot
	for _, item in server.Bots.list() do
		if not bot or item.info.speed > bot.info.speed then
			bot = item
		end
	end
	local base = bot.base
	bot.locksAt = math.huge
	as(server.Bases.unlock, base)
	for _, slot in base.slots do
		as(server.Bases.clear, base, slot)
	end
	as(server.Bases.put, base, base.slots[13], "pirat")
	local slot = base.slots[13]
	check(grab(anna, base, slot), "кража у снеговика")
	check(Engine.waitUntil(function()
		return not server.Stealing.isCarrying(anna)
	end, 15), "снеговик не догнал вора, который стоит на месте")
	equal(slot.state, "idle", "ёлка не вернулась к снеговику")
	-- и возвращается спать
	check(Engine.waitUntil(function()
		return (bot.home.Position - bot.position).Magnitude < 1
	end, 30), "снеговик не вернулся домой")

	-- удар оглушает снеговика
	Engine.teleport(anna, bot.position + Vector3.new(4, 0, 0))
	Engine.run(1.2)
	Engine.face(anna, bot.position)
	Engine.equip(anna, "🍭 Леденец")
	Engine.useTool(anna)
	Engine.run(0.1)
	check(bot.stunnedUntil > Engine.now, "снеговик не почувствовал удар")

	-- украденное вырастает снова
	slot = base.slots[4]
	as(server.Bases.put, base, slot, "malyshka")
	Engine.run(3)
	bot.stunnedUntil = Engine.now + 100
	check(grab(anna, base, slot), "вторая кража")
	runHome(anna)
	equal(anna:GetAttribute("Steals"), 1, "кража у снеговика засчитана")
	bot.stunnedUntil = 0
	bot.growsAt = Engine.now + Config.Bots.Regrow
	local before = 0
	for _, item in base.slots do
		before += if item.state ~= "empty" then 1 else 0
	end
	Engine.run(Config.Bots.Regrow + 2, 0.1)
	local after = 0
	for _, item in base.slots do
		after += if item.state ~= "empty" then 1 else 0
	end
	check(after > before, "у снеговика не выросла новая ёлка")
end)

scenario("снеговики уступают место игрокам", function()
	start()
	for i = 1, 8 do
		join("Player" .. i)
		equal(#server.Bots.list(), math.max(Config.Bots.FillTo - i, 0), `снеговиков при {i} игроках`)
		check(baseOf(Engine.service("Players"):GetPlayers()[i]), `игроку {i} не досталась база`)
	end
	local owners = {}
	for _, base in server.Bases.all() do
		check(base.owner and not owners[base.owner], "у базы нет хозяина или он занял две")
		owners[base.owner] = true
	end
	-- девятый ждёт, пока кто-то выйдет
	local ninth = Engine.addPlayer("Ninth")
	Engine.run(5, 0.1)
	check(not baseOf(ninth), "девятому досталась несуществующая база")
	Engine.removePlayer(Engine.service("Players"):GetPlayers()[1])
	Engine.run(5, 0.1)
	check(baseOf(ninth), "девятый не дождался базы")
	check(ninth:GetAttribute("Loaded"), "данные девятого не загрузились")
	-- все вышли — снеговики вернулись
	for _, player in Engine.service("Players"):GetPlayers() do
		Engine.removePlayer(player)
	end
	Engine.run(3, 0.1)
	equal(#server.Bots.list(), Config.Bots.FillTo, "снеговики после ухода игроков")
end)

scenario("предметы", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local remotes = Engine.service("ReplicatedStorage").Remotes
	local function buy(id)
		Engine.Instances.getSignal(data(remotes.ToServer), "OnServerEvent"):Fire(anna, "buyGear", id)
		Engine.run(0.1)
	end
	buy("snowball")
	check(not anna.Backpack:FindFirstChild("❄️ Снежок"), "предмет достался бесплатно")
	buy("нет такого")
	buy(nil)
	buy({})
	as(server.PlayerData.give, anna, 1e7)
	for _, gear in Config.Gear do
		buy(gear.id)
	end
	near(money(anna), Config.StartMoney + 1e7 - 2500 - 12e3 - 30e3 - 75e3 - 250e3 - 2e6, 1, "деньги после покупок")
	local tools = {}
	for _, tool in anna.Backpack:GetChildren() do
		table.insert(tools, tool.Name)
	end
	equal(table.concat(tools, "|"), "❄️ Снежок|👢 Валенки-скороходы|🎁 Подарок-ловушка|🎩 Шапка-невидимка|🏆 Золотая бита", "рюкзак")

	-- снежок сбивает на расстоянии
	Engine.teleport(anna, Vector3.new(0, 0, 12))
	Engine.teleport(boris, Vector3.new(40, 0, 14))
	Engine.face(anna, Vector3.new(40, 0, 14))
	Engine.run(1.2)
	Engine.equip(anna, "❄️ Снежок")
	Engine.useTool(anna)
	Engine.run(0.2)
	equal(boris.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "снежок долетел мгновенно")
	Engine.run(0.5)
	equal(boris.Character.Humanoid.WalkSpeed, 0, "снежок не попал")
	check(anna.Character:FindFirstChild("❄️ 4") or anna.Character:FindFirstChild("❄️ 3"), "нет обратного отсчёта у снежка")
	Engine.run(5)
	check(anna.Character:FindFirstChild("❄️ Снежок"), "после перезарядки имя снежка не вернулось")

	-- валенки ускоряют и сами выключаются
	Engine.equip(anna, "👢 Валенки-скороходы")
	Engine.useTool(anna)
	Engine.run(0.3)
	near(anna.Character.Humanoid.WalkSpeed, Config.WalkSpeed * 1.7, 0.01, "скорость в валенках")
	Engine.run(6)
	equal(anna.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "валенки не выключились")

	-- ловушка держит, хозяйку не трогает
	Engine.teleport(anna, Vector3.new(-40, 0, 14))
	Engine.face(anna, Vector3.new(0, 0, 14))
	Engine.equip(anna, "🎁 Подарок-ловушка")
	Engine.useTool(anna)
	Engine.run(1)
	local trap = Engine.workspace:FindFirstChild("Trap")
	check(trap, "ловушка не появилась")
	Engine.teleport(anna, trap.Position)
	Engine.run(1)
	check(trap.Parent, "ловушка сработала на хозяйку")
	Engine.teleport(boris, trap.Position + Vector3.new(2, 0, 0))
	Engine.run(0.4)
	equal(boris.Character.Humanoid.WalkSpeed, 0, "ловушка не сработала")
	check(not trap.Parent, "ловушка осталась после срабатывания")
	Engine.run(4)
	equal(boris.Character.Humanoid.WalkSpeed, Config.WalkSpeed, "ловушка не отпустила")

	-- невидимка прячет и показывает обратно
	Engine.equip(anna, "🎩 Шапка-невидимка")
	Engine.useTool(anna)
	Engine.run(0.2)
	equal(anna.Character.Head.Transparency, 1, "невидимка не прячет")
	Engine.run(8.2)
	equal(anna.Character.Head.Transparency, 0, "невидимка не закончилась")
	equal(anna.Character.HumanoidRootPart.Transparency, 1, "невидимый корень персонажа стал видимым")
	for _, tool in anna.Backpack:GetChildren() do
		equal(tool.Handle.Transparency, 0, `предмет {tool.Name} остался невидимым`)
	end
end)

scenario("вор и предметы", function()
	start()
	noBots()
	local anna, boris = join("Anna"), join("Boris")
	local base = baseOf(anna)
	local slot = put(anna, 4, "pirat")
	unlock(anna)
	Engine.equip(boris, "🍭 Леденец")
	check(grab(boris, base, slot), "кража")
	check(not boris.Character:FindFirstChildOfClass("Tool"), "вор держит предмет вместе с ёлкой")
	Engine.run(0.1)
	Engine.equip(boris, "🍭 Леденец")
	Engine.run(0.2)
	check(not boris.Character:FindFirstChildOfClass("Tool"), "вор достал предмет с ёлкой в руках")
	-- ловушка у ворот отбирает ёлку
	local gear = Config.GearById.trap
	as(function()
		server.PlayerData.get(anna).gear.trap = true
		server.Gear.giveTools(anna)
	end)
	Engine.teleport(anna, server.Bases.point(base, 0, 14).Position)
	Engine.face(anna, gate(base))
	Engine.equip(anna, "🎁 Подарок-ловушка")
	Engine.useTool(anna)
	Engine.walk(boris, server.Bases.point(base, 0, 12).Position, 6)
	Engine.run(0.3)
	check(not server.Stealing.isCarrying(boris), "ловушка не остановила вора")
	equal(slot.state, "idle", "ёлка после ловушки")
	check(gear.stun > 1, "ловушка держит слишком мало")
end)

scenario("события", function()
	start()
	noBots()
	local function share(kind, seconds)
		local counts = { total = 0 }
		local connection = Engine.service("CollectionService"):GetInstanceAddedSignal("Tree"):Connect(function(model)
			if model:GetAttribute("State") == "Belt" then
				counts.total += 1
				local mutation = model:GetAttribute("Mutation")
				if mutation == kind then
					counts[kind] = (counts[kind] or 0) + 1
				end
			end
		end)
		Engine.run(seconds, 0.25)
		connection.Disconnect()
		return counts
	end
	Config.Belt.Interval = 0.25
	as(server.Events.start, "goldrush")
	equal(Engine.workspace:GetAttribute("Event"), "goldrush", "атрибут события")
	check(server.Events.mutationBoost("gold") == 6 and server.Events.mutationBoost("snow") == 1, "событие усиливает не ту мутацию")
	share("gold", Config.Events.Time + 1)
	equal(Engine.workspace:GetAttribute("Event"), nil, "событие не закончилось")
	equal(server.Events.mutationBoost("gold"), 1, "бонус события остался")
	Engine.run(Config.Events.Every, 0.25)
	check(Engine.workspace:GetAttribute("EventEnds") > Engine.epoch + Engine.now - 200, "событие не началось само")
end)

scenario("сохранение", function()
	start()
	local anna = join("Anna", false, 777)
	as(server.PlayerData.give, anna, 5e6)
	Engine.Instances.getSignal(data(Engine.service("ReplicatedStorage").Remotes.ToServer), "OnServerEvent"):Fire(anna, "buyGear", "boots")
	put(anna, 3, "pirat", "rainbow")
	put(anna, 5, "malyshka")
	Engine.run(100, 0.1) -- за это время проходит и автосохранение
	local before = money(anna)
	Engine.removePlayer(anna)
	Engine.run(1)
	local saved = Engine.dataStore.UkradiElku1.player_777
	check(saved and not string.find(saved, '"lock"'), "сохранение осталось под замком")

	-- прошёл час
	Engine.epoch += 3600
	anna = join("Anna", false, 777)
	local base = baseOf(anna)
	local pirate
	for _, slot in base.slots do
		if slot.id == "pirat" then
			pirate = slot
		end
	end
	check(pirate and pirate.mutation == "rainbow", "ёлка или её мутация потерялась")
	equal(pirate.index, 3, "место ёлки")
	check(pirate.stored > 0, "деньги на плите потерялись")
	check(anna.Backpack:FindFirstChild("👢 Валенки-скороходы"), "предмет потерялся")
	local income = (190 * 6 + 1)
	near(money(anna) - before, income * 3600 * Config.OfflineShare, income * 60, "доход за час без игрока")
end)

scenario("сохранение: сбои", function()
	-- неопубликованная игра и Studio без доступа к API: играть можно, сохранения нет
	Engine.dataStoreMode = Engine.testMode or "ok"
	start()
	local anna = join("Anna", false, 42)
	check(baseOf(anna), "база не выдана")

	-- два первых обращения к хранилищу падают, третье проходит
	Engine.dataStoreMode = "flaky"
	Engine.flakyLeft = 2
	local boris = join("Boris", false, 43)
	check(server.PlayerData.get(boris).canSave, "после временного сбоя сохранение не заработало")

	-- хранилище не отвечает совсем
	Engine.dataStoreMode = "noapi"
	local clara = join("Clara", false, 44)
	check(not server.PlayerData.get(clara).canSave, "данные не загрузились, но их собираются сохранять")
	equal(money(clara), Config.StartMoney, "игра без сохранения")
	Engine.removePlayer(clara)
	Engine.run(1)
	equal(Engine.dataStore.UkradiElku1.player_44, nil, "записали данные, которые не смогли загрузить")
	Engine.dataStoreMode = "ok"

	-- данные заняты другим сервером: ждём, потом вежливо отключаем
	local lock = { job = "другой сервер", time = Engine.epoch + Engine.now }
	local serde = require("@lune/serde")
	Engine.dataStore.UkradiElku1.player_45 = serde.encode("json", { money = 999, lock = lock })
	local dima = Engine.addPlayer("Dima", false, 45)
	Engine.run(30, 0.1)
	check(dima.Parent == nil, "игрок с чужим замком остался в игре")
	check(string.find(Engine.dataStore.UkradiElku1.player_45, "999"), "чужие данные испорчены")
	-- а брошенный замок не мешает
	lock.time -= 1000
	Engine.dataStore.UkradiElku1.player_45 = serde.encode("json", { money = 999, lock = lock })
	dima = join("Dima", false, 45)
	equal(money(dima), 999, "данные после брошенного замка")
end)

scenario("неопубликованная игра", function()
	Engine.dataStoreMode = "unpublished"
	start()
	local anna = join("Anna")
	equal(money(anna), Config.StartMoney, "деньги без хранилища")
	Engine.run(100, 0.1)
	Engine.removePlayer(anna)
	Engine.run(1)
	check(#Engine.warnings >= 1, "нет предупреждения, что игра не сохраняется")
end)

scenario("закрытие сервера", function()
	start()
	local players = {}
	for i = 1, 3 do
		players[i] = join("P" .. i, false, 900 + i)
		as(server.PlayerData.give, players[i], i * 1000)
	end
	put(players[1], 2, "robot")
	local closed, seconds = Engine.closeServer()
	check(closed and seconds < 20, "сервер не успел закрыться")
	for i = 1, 3 do
		local saved = Engine.dataStore.UkradiElku1["player_" .. 900 + i]
		check(saved and string.find(saved, tostring(Config.StartMoney + i * 1000)), `данные игрока {i} не сохранились`)
		check(not string.find(saved, '"lock"'), `замок игрока {i} остался`)
	end
	check(string.find(Engine.dataStore.UkradiElku1.player_901, "robot"), "ёлка не сохранилась")
end)

---------------------------------------------------------------- ЭКРАН ИГРОКА

local function find(parent, path)
	local current = parent
	for name in string.gmatch(path, "[^/]+") do
		local child = current:FindFirstChild(name)
		check(child, `в {current:GetFullName()} нет «{name}»`)
		current = child
	end
	return current
end

scenario("интерфейс", function()
	start()
	noBots()
	local anna = join("Anna", true)
	local screen = find(anna, "PlayerGui/Interface")
	Engine.run(1)
	equal(find(screen, "Side/MoneyCard/Money").Text, "$100", "деньги на экране")
	check(find(screen, "Top/Lock").Visible, "не видно, закрыта ли база")
	check(string.find(find(screen, "Top/Lock").Text, "закрыта: 0:5", 1, true), "таймер базы: " .. find(screen, "Top/Lock").Text)
	check(find(screen, "Hint").Visible, "нет подсказки новичку")

	-- все окна открываются и закрываются
	for caption, name in { ["Магазин"] = "shop", ["Перерождение"] = "rebirth", ["Коллекция"] = "collection", ["Помощь"] = "help" } do
		Engine.click(find(screen, "Side/" .. caption))
		Engine.run(0.5)
		check(find(screen, name).Visible, `окно {name} не открылось`)
		Engine.click(find(screen, name .. "/Close"))
		check(not find(screen, name).Visible, `окно {name} не закрылось`)
	end
	-- второе нажатие на ту же кнопку закрывает окно, другая кнопка переключает
	Engine.click(find(screen, "Side/Магазин"))
	Engine.click(find(screen, "Side/Помощь"))
	check(find(screen, "help").Visible and not find(screen, "shop").Visible, "открыты два окна сразу")
	Engine.click(find(screen, "Side/Помощь"))
	check(not find(screen, "help").Visible, "окно не закрылось той же кнопкой")

	-- покупка в магазине
	as(server.PlayerData.give, anna, 3000)
	Engine.click(find(screen, "Side/Магазин"))
	Engine.run(0.5)
	local buy = find(screen, "shop/Body/List/snowball/Buy")
	equal(buy.Text, "$2.5K", "цена снежка")
	Engine.click(buy)
	Engine.run(0.7)
	equal(buy.Text, "Куплено", "кнопка после покупки")
	check(anna.Backpack:FindFirstChild("❄️ Снежок"), "купленного предмета нет в рюкзаке")
	Engine.click(find(screen, "shop/Close"))

	-- коллекция показывает найденное
	as(server.PlayerData.discover, anna, "pirat")
	Engine.click(find(screen, "Side/Коллекция"))
	Engine.run(0.5)
	equal(find(screen, "collection/Body/Holder/List/pirat/Title").Text, "Ёлка-Пират", "открытая ёлка")
	equal(find(screen, "collection/Body/Holder/List/robot/Title").Text, "???", "неоткрытая ёлка")
	Engine.click(find(screen, "collection/Close"))

	-- перерождение кнопкой
	put(anna, 1, "pirat")
	as(server.PlayerData.give, anna, Config.Rebirths[1].cost)
	Engine.run(0.5)
	check(find(screen, "Side/Перерождение/Badge").Visible, "нет значка доступного перерождения")
	Engine.click(find(screen, "Side/Перерождение"))
	Engine.run(0.5)
	Engine.click(find(screen, "rebirth/Body/Go"))
	Engine.run(1)
	equal(anna:GetAttribute("Rebirths"), 1, "перерождение кнопкой")
	check(not find(screen, "rebirth").Visible, "окно перерождения не закрылось")
	check(find(screen, "Announcement/Title"), "нет поздравления")
	Engine.run(6)
	-- за это время на ленту могла выехать редкая ёлка: у неё своё объявление
	local left = screen:FindFirstChild("Announcement")
	check(not left or not string.find(left.Title.Text, "ПЕРЕРОЖДЕНИЕ", 1, true), "объявление не исчезло")
	equal(#find(screen, "Toasts"):GetChildren(), 2, "старые сообщения не исчезли (остаются UIListLayout и UIScale)")
end)

scenario("мир у игрока", function()
	start()
	noBots()
	local anna, boris = join("Anna", true), join("Boris")
	local base = baseOf(anna)
	-- ёлка скачет по пути, а потом стоит на месте
	local model = as(server.Conveyor.spawn, "pirat", "rainbow", 120)
	Engine.run(1)
	local expected = server.Trees.position(model)
	near((model.PrimaryPart.Position - expected).Magnitude, 0.3, 0.7, "ёлка на ленте не там, где считает сервер")
	as(server.PlayerData.give, anna, 1e6)
	Engine.teleport(anna, server.Trees.position(model) + Vector3.new(0, 0, 8))
	check(Engine.usePrompt(anna, promptOf(model)), "кнопка покупки")
	check(Engine.waitUntil(function()
		return base.slots[1].state == "idle"
	end, 30), "ёлка не дошла")
	Engine.run(2)
	local slot = base.slots[1]
	near((slot.model.PrimaryPart.Position - server.Bases.slotCFrame(slot).Position).Magnitude, 0.12, 0.2, "ёлка уплыла со своего места")
	equal(promptOf(slot.model).ActionText, "Продать за $9K", "кнопка у своей ёлки")
	-- деньги на плите и сбор
	check(string.find(slot.pad.Info.Text.Text, "^%$"), "нет денег на плите: " .. slot.pad.Info.Text.Text)
	local before = money(anna)
	Engine.teleport(anna, front(slot))
	Engine.run(1)
	check(money(anna) > before, "деньги не собрались")
	-- ворота закрытой базы хозяйку пропускают
	as(server.Bases.lock, base, 30)
	Engine.run(0.5)
	check(not base.gate.CanCollide, "хозяйку не пускают её ворота")
	check(string.find(base.gate.LockTimer.Text.Text, "🔒 0:", 1, true), "нет таймера на воротах")

	-- кража: дорожка домой, чужие кнопки выключены
	local theirs = put(boris, 1, "didzhey")
	unlock(boris)
	check(grab(anna, baseOf(boris), theirs), "кража")
	Engine.run(0.3)
	check(Engine.rootOf(anna):FindFirstChildOfClass("Beam"), "нет дорожки домой")
	check(not Engine.service("ProximityPromptService").Enabled, "кнопки мешают нести ёлку")
	check(treesInState("Carried")[1]:FindFirstChildOfClass("Highlight"), "ёлка в руках не подсвечена")
	runHome(anna)
	equal(anna:GetAttribute("Steals"), 1, "кража засчитана")
	Engine.run(0.5)
	check(not Engine.rootOf(anna):FindFirstChildOfClass("Beam"), "дорожка осталась после кражи")
	check(Engine.service("ProximityPromptService").Enabled, "кнопки не включились обратно")

	-- тревога, удар и снежок
	unlock(anna)
	check(grab(boris, base, slot), "кража у игрока с экраном")
	Engine.run(0.3)
	check(string.find(find(anna, "PlayerGui/Interface/Announcement/Title").Text, "КРАДУТ", 1, true), "нет тревоги")
	as(server.Combat.knock, anna, Vector3.zero, 45, 1.6)
	Engine.run(0.3)
	check(anna.Character.Humanoid.PlatformStand, "удар не сбил с ног")
	Engine.run(2)
	check(not anna.Character.Humanoid.PlatformStand, "игрок не встал после удара")
	as(function()
		server.Net.sendAll("snowball", Vector3.new(0, 4, 0), Engine.rootOf(boris), 0.5)
		server.Net.sendAll("snowball", Vector3.new(0, 4, 0), Vector3.new(9, 4, 0), 0.5)
	end)
	Engine.run(0.3)
	check(Engine.workspace:FindFirstChild("Snowball"), "снежок не виден")
	Engine.run(1)
	check(not Engine.workspace:FindFirstChild("Snowball"), "снежок завис в воздухе")

	-- события меняют погоду и возвращают её обратно
	local clock = Engine.service("Lighting").ClockTime
	for _, event in Config.Events.List do
		as(server.Events.start, event.id)
		Engine.run(5)
		check(find(anna, "PlayerGui/Interface/Top/Event").Visible, "нет плашки события")
		Engine.run(Config.Events.Time, 0.1)
		check(not find(anna, "PlayerGui/Interface/Top/Event").Visible, "плашка события осталась")
		Engine.run(4)
		near(Engine.service("Lighting").ClockTime, clock, 0.01, "время суток после события")
	end
	check(not Engine.workspace:FindFirstChild("Burst"), "вспышки не убираются")
end)

scenario("экран: возвращение и загрузка", function()
	start()
	local anna = join("Anna", true, 5)
	put(anna, 1, "robot")
	Engine.run(1)
	Engine.removePlayer(anna)
	Engine.run(1)
	Engine.epoch += 7200
	anna = join("Anna", true, 5)
	Engine.run(1)
	local screen = find(anna, "PlayerGui/Interface")
	check(find(screen, "offline").Visible, "нет окна «пока тебя не было»")
	check(string.find(find(screen, "offline/Body/Amount").Text, "%$39%.%dM"), "сумма: " .. find(screen, "offline/Body/Amount").Text)
	Engine.click(find(screen, "offline/Body/Ok"))
	check(not find(screen, "offline").Visible, "окно не закрылось")
	-- телефон: подсказка без буквы E, окна помещаются на экран
	Engine.removePlayer(anna)
	Engine.touch = true
	Engine.viewport = roblox.Vector2.new(740, 360)
	local boris = join("Boris", true)
	Engine.run(1)
	local hint = find(boris, "PlayerGui/Interface/Hint").Text
	check(string.find(hint, "зажми кнопку", 1, true), "подсказка для телефона: " .. hint)
	screen = find(boris, "PlayerGui/Interface")
	for _, name in { "shop", "rebirth", "collection", "help", "offline" } do
		local window = find(screen, name)
		local scale = window:FindFirstChildOfClass("UIScale").Scale
		check(window.Size.X.Offset * scale <= 740 and window.Size.Y.Offset * scale <= 304, `окно {name} не помещается на телефон`)
	end
end)

scenario("долгая игра", function()
	-- полчаса с тремя игроками, которые то выходят, то заходят
	start()
	local names = { "Anna", "Boris", "Clara" }
	local here = {}
	for round = 1, 12 do
		for i, name in names do
			if not here[name] then
				here[name] = join(name, false, 100 + i)
			elseif (round + i) % 4 == 0 then
				Engine.removePlayer(here[name])
				here[name] = nil
			end
		end
		Engine.run(150, 0.25)
	end
	local count = #Engine.workspace:GetDescendants()
	check(count < 12000, `в мире накопилось {count} объектов`)
end)

---------------------------------------------------------------- ЗАПУСК

return {
	names = order,
	run = function(name, mode)
		Engine.deferred = mode ~= "immediate"
		local ok, message = xpcall(scenarios[name], function(message)
			return tostring(message) .. "\n" .. debug.traceback()
		end)
		if not ok then
			print(message)
		end
		if #Engine.errors > 0 then
			print(`Ошибок в скриптах игры: {#Engine.errors}`)
			ok = false
		end
		for i, warning in Engine.warnings do
			if string.find(warning, "Infinite yield", 1, true) then
				print(warning)
				ok = false
			elseif i <= 3 and not ok then
				print("[warn] " .. warning)
			end
		end
		return ok
	end,
}
