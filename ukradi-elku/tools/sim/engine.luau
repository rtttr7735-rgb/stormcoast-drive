--[[
	Мини-движок для проверки игры без Studio: время, потоки, игроки, сеть,
	хранилище данных. Запускает настоящие скрипты игры из папки src.

	Время здесь виртуальное: Engine.run(60) за секунду «проживает» минуту игры.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Instances = require("./instances")
local Signal = Instances.Signal
local data = Instances.data

local CFrame, Vector3, Vector2, Enum = roblox.CFrame, roblox.Vector3, roblox.Vector2, roblox.Enum

local Engine = {
	now = 0,
	epoch = 1798588800, -- 30 декабря 2026
	deferred = true, -- режим сигналов: true — Deferred, false — Immediate
	latency = 0.05, -- задержка сети для RemoteEvent
	avatarTime = 0.3, -- сколько грузится внешность персонажа при появлении
	dataStoreMode = "ok", -- ok | unpublished | noapi | flaky
	dataStore = {}, -- содержимое DataStore: [имя][ключ] = json
	studio = false,
	errors = {},
	warnings = {},
	prints = {},
	quiet = true,
}

---------------------------------------------------------------- ПОТОКИ И ВРЕМЯ

local serverContext = { kind = "server", name = "сервер", modules = {} }
local current = serverContext
local contextOf = setmetatable({}, { __mode = "k" })
local sleeping, deferredQueue = {}, {}
local sequence = 0

Engine.serverContext = serverContext
function Instances.currentContext()
	return current
end

local function report(message, thread)
	local trace = if thread then debug.traceback(thread) else ""
	local text = `[{current.name}, {string.format("%.2f", Engine.now)} с] {message}\n{trace}`
	table.insert(Engine.errors, text)
	print("ОШИБКА " .. text)
end

local function resume(thread, ...)
	local previous = current
	current = contextOf[thread] or previous
	local ok, message = coroutine.resume(thread, ...)
	if not ok then
		report(tostring(message), thread)
	end
	current = previous
end

local function newThread(context, callback)
	local thread = coroutine.create(callback)
	contextOf[thread] = context
	return thread
end

local function sleep(thread, seconds, ...)
	sequence += 1
	table.insert(sleeping, { at = Engine.now + seconds, order = sequence, thread = thread, args = table.pack(...) })
end

local flushing = false
local function flush()
	if flushing then
		return
	end
	flushing = true
	local handled = 0
	while #deferredQueue > 0 do
		local batch = deferredQueue
		deferredQueue = {}
		for _, item in batch do
			handled += 1
			assert(handled < 200000, "похоже на бесконечный цикл событий")
			if item.connection and not item.connection.Connected then
				continue
			end
			if coroutine.status(item.thread) == "suspended" then
				resume(item.thread, table.unpack(item.args, 1, item.args.n))
			end
		end
	end
	flushing = false
end
Engine.flush = flush

function Instances.fireHandler(connection, ...)
	local thread = newThread(connection.context, connection.callback)
	if Engine.deferred then
		table.insert(deferredQueue, { thread = thread, connection = connection, args = table.pack(...) })
	else
		resume(thread, ...)
	end
end

function Instances.waitForSignal(signal)
	local thread = coroutine.running()
	local connection
	connection = signal:Connect(function(...)
		connection.Disconnect()
		resume(thread, ...)
	end)
	return coroutine.yield()
end

local taskLibrary = {}

function taskLibrary.spawn(target, ...)
	local thread = if type(target) == "thread" then target else newThread(current, target)
	resume(thread, ...)
	return thread
end

function taskLibrary.defer(target, ...)
	local thread = if type(target) == "thread" then target else newThread(current, target)
	table.insert(deferredQueue, { thread = thread, args = table.pack(...) })
	return thread
end

function taskLibrary.delay(seconds, target, ...)
	assert(type(seconds) == "number", "task.delay: первым нужно число секунд")
	local thread = if type(target) == "thread" then target else newThread(current, target)
	sleep(thread, math.max(seconds, 0), ...)
	return thread
end

function taskLibrary.wait(seconds)
	assert(seconds == nil or type(seconds) == "number", "task.wait: нужно число секунд")
	local started = Engine.now
	sleep(coroutine.running(), math.max(seconds or 0, 0))
	coroutine.yield()
	return Engine.now - started
end

function taskLibrary.cancel(thread)
	assert(type(thread) == "thread", "task.cancel ждёт поток")
	pcall(coroutine.close, thread)
end

function Instances.waitForChild(instance, name, timeout)
	assert(type(name) == "string", "WaitForChild ждёт строку")
	local started = Engine.now
	local warned = false
	while true do
		local child = instance:FindFirstChild(name)
		if child then
			return child
		end
		local waited = Engine.now - started
		if timeout and waited >= timeout then
			return nil
		end
		if not timeout and waited > 5 and not warned then
			warned = true
			table.insert(Engine.warnings, `Infinite yield possible on '{instance:GetFullName()}:WaitForChild("{name}")'`)
		end
		taskLibrary.wait()
	end
end

---------------------------------------------------------------- СЕРВИСЫ

local game = Instances.create("DataModel")
data(game).name = "Game"
Engine.game = game

local function getService(name)
	local info = Instances.classInfo(name)
	assert(info.tags.Service, `'{name}' is not a valid Service name`)
	for _, child in data(game).children do
		if data(child).class == name then
			return child
		end
	end
	local service = Instances.create(name)
	Instances.setParent(service, game)
	return service
end
Engine.service = getService

local workspace = getService("Workspace")
Engine.workspace = workspace
local camera = Instances.create("Camera")
camera.Parent = workspace
data(workspace).props.CurrentCamera = camera
data(workspace).props.Terrain = Instances.create("Terrain")
Engine.viewport = Vector2.new(1280, 720)
Instances.getters("Camera", {
	ViewportSize = function()
		return Engine.viewport
	end,
})

for _, name in {
	"Players", "Lighting", "ReplicatedStorage", "ServerScriptService", "ServerStorage", "StarterGui",
	"StarterPlayer", "SoundService", "RunService", "TweenService", "CollectionService",
} do
	getService(name)
end

local closeCallbacks = {}
Instances.methods("ServiceProvider", {
	GetService = function(_, name)
		return getService(name)
	end,
	FindService = function(_, name)
		return getService(name)
	end,
})
Instances.methods("DataModel", {
	BindToClose = function(_, callback)
		assert(current.kind == "server", "BindToClose вызывают только на сервере")
		table.insert(closeCallbacks, { callback = callback, context = current })
	end,
	IsLoaded = function()
		return true
	end,
})
Instances.getters("DataModel", {
	JobId = function()
		return if Engine.studio then "" else "sim-server"
	end,
	PlaceId = function()
		return 1
	end,
	GameId = function()
		return 1
	end,
})

-- Где луч входит в коробку детали: доля пути от 0 до 1 или nil, если мимо.
-- Цилиндры и клинья тоже считаются коробками, для проверки стен этого хватает.
local function rayEnters(part, origin, direction)
	local cframe, half = part.CFrame, part.Size / 2
	local from, step = cframe:PointToObjectSpace(origin), cframe:VectorToObjectSpace(direction)
	local near, far = -math.huge, 1
	for _, axis in { "X", "Y", "Z" } do
		local start, move, limit = from[axis], step[axis], half[axis]
		if math.abs(move) < 1e-9 then
			if math.abs(start) > limit then
				return nil
			end
		else
			local a, b = (-limit - start) / move, (limit - start) / move
			near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
		end
	end
	-- луч, который начался внутри детали, движок с ней не сталкивает
	return if near >= 0 and near <= far then near else nil
end

local RAYCAST_FIELDS = { FilterType = true, FilterDescendantsInstances = true, RespectCanCollide = true, CollisionGroup = true, IgnoreWater = true }
local function newRaycastParams()
	local fields = { FilterType = Enum.RaycastFilterType.Exclude, FilterDescendantsInstances = {}, RespectCanCollide = false }
	return setmetatable({}, {
		__index = function(_, key)
			assert(RAYCAST_FIELDS[key], `у RaycastParams нет поля {key}`)
			return fields[key]
		end,
		__newindex = function(_, key, value)
			assert(RAYCAST_FIELDS[key], `у RaycastParams нет поля {key}`)
			fields[key] = value
		end,
	})
end

Instances.methods("Workspace", {
	GetServerTimeNow = function()
		return Engine.epoch + Engine.now
	end,
	Raycast = function(self, origin, direction, params)
		assert(typeof(origin) == "Vector3" and typeof(direction) == "Vector3", "Raycast ждёт два Vector3")
		params = params or newRaycastParams()
		local filter = params.FilterDescendantsInstances
		local include = params.FilterType == Enum.RaycastFilterType.Include
		local best, bestPart
		local function check(part)
			if not data(part).info.isA.BasePart then
				return
			end
			if if params.RespectCanCollide then part.CanCollide else part.CanQuery then
				local at = rayEnters(part, origin, direction)
				if at and (not best or at < best) then
					best, bestPart = at, part
				end
			end
		end
		if include then
			for _, instance in filter do
				check(instance)
				Instances.eachDescendant(instance, check)
			end
		else
			Instances.eachDescendant(self, function(part)
				for _, instance in filter do
					if part == instance or Instances.isDescendantOf(part, instance) then
						return
					end
				end
				check(part)
			end)
		end
		if not best then
			return nil
		end
		return { Instance = bestPart, Position = origin + direction * best, Distance = direction.Magnitude * best }
	end,
})

-- RunService: RenderStepped есть только у клиента, как в настоящем движке
Instances.events("RunService", { "Heartbeat", "Stepped", "PreSimulation", "PostSimulation" })
Instances.getters("RunService", {
	RenderStepped = function(_, d)
		assert(current.kind == "client", "RenderStepped event can only be used from local scripts")
		return Instances.getSignal(d, "RenderStepped")
	end,
	PreRender = function(_, d)
		assert(current.kind == "client", "PreRender event can only be used from local scripts")
		return Instances.getSignal(d, "RenderStepped")
	end,
})
Instances.methods("RunService", {
	IsServer = function()
		return current.kind == "server"
	end,
	IsClient = function()
		return current.kind == "client"
	end,
	IsStudio = function()
		return Engine.studio
	end,
})

Instances.methods("CollectionService", {
	AddTag = function(_, instance, tag)
		Instances.addTag(instance, tag)
	end,
	RemoveTag = function(_, instance, tag)
		Instances.removeTag(instance, tag)
	end,
	HasTag = function(_, instance, tag)
		return instance:HasTag(tag)
	end,
	GetTagged = function(_, tag)
		return Instances.getTagged(tag)
	end,
	GetInstanceAddedSignal = function(_, tag)
		return Instances.tagSignal("added", tag)
	end,
	GetInstanceRemovedSignal = function(_, tag)
		return Instances.tagSignal("removed", tag)
	end,
})

Instances.methods("Debris", {
	AddItem = function(_, instance, lifetime)
		taskLibrary.delay(lifetime or 10, function()
			instance:Destroy()
		end)
	end,
})

local guidCounter = 0
Instances.methods("HttpService", {
	JSONEncode = function(_, value)
		return serde.encode("json", value)
	end,
	JSONDecode = function(_, text)
		return serde.decode("json", text)
	end,
	GenerateGUID = function()
		guidCounter += 1
		return `guid-{guidCounter}`
	end,
})

-- Группы столкновений
local groups = { Default = true }
local groupCount, ignored = 1, {}
Engine.collisionGroups = groups
local function pairKey(a, b)
	return if a < b then a .. "|" .. b else b .. "|" .. a
end
Instances.methods("PhysicsService", {
	RegisterCollisionGroup = function(_, name)
		assert(current.kind == "server", "группы столкновений создаёт сервер")
		assert(not groups[name], `группа {name} уже создана`)
		groupCount += 1
		assert(groupCount <= 32, "в Roblox не больше 32 групп столкновений")
		groups[name] = true
	end,
	IsCollisionGroupRegistered = function(_, name)
		return groups[name] == true
	end,
	CollisionGroupSetCollidable = function(_, a, b, collidable)
		assert(groups[a] and groups[b], `нет группы {a} или {b}`)
		ignored[pairKey(a, b)] = not collidable
	end,
	CollisionGroupsAreCollidable = function(_, a, b)
		return not ignored[pairKey(a, b)]
	end,
})
-- Мешает ли деталь этому персонажу
function Engine.blocks(part, character)
	if not part.CanCollide then
		return false
	end
	local group = character:FindFirstChild("HumanoidRootPart").CollisionGroup
	return not ignored[pairKey(part.CollisionGroup, group)]
end

---------------------------------------------------------------- TWEEN

local function tweenable(value)
	local kind = typeof(value)
	return kind == "number" or kind == "boolean" or kind == "CFrame" or kind == "Vector3" or kind == "Vector2"
		or kind == "UDim2" or kind == "UDim" or kind == "Color3" or kind == "Rect"
end

Instances.methods("TweenService", {
	Create = function(_, target, info, goals)
		assert(Instances.isInstance(target), "TweenService:Create — первым нужен объект")
		assert(type(info) == "table" and info.isTweenInfo, "TweenService:Create — вторым нужен TweenInfo")
		local starts = {}
		for key, goal in goals do
			starts[key] = target[key] -- упадёт, если такого свойства нет
			assert(tweenable(goal) and typeof(starts[key]) == typeof(goal), `Tween: {key} нельзя плавно менять на {typeof(goal)}`)
		end
		local tween = Instances.create("Tween")
		data(tween).tween = { target = target, info = info, goals = goals, run = 0 }
		return tween
	end,
})
Instances.methods("TweenBase", {
	Play = function(self)
		local tween = data(self).tween
		tween.run += 1
		local run = tween.run
		local info = tween.info
		if info.RepeatCount < 0 then
			return
		end
		local starts = {}
		for key in tween.goals do
			starts[key] = tween.target[key]
		end
		taskLibrary.delay(info.DelayTime + info.Time * (info.RepeatCount + 1) * (if info.Reverses then 2 else 1), function()
			if tween.run ~= run then
				return
			end
			for key, goal in if info.Reverses then starts else tween.goals do
				if not data(tween.target).destroyed then
					tween.target[key] = goal
				end
			end
			Instances.fire(self, "Completed", Enum.PlaybackState.Completed)
		end)
	end,
	Cancel = function(self)
		data(self).tween.run += 1
	end,
	Pause = function(self)
		data(self).tween.run += 1
	end,
})
Instances.events("TweenBase", { "Completed" })

---------------------------------------------------------------- СЕТЬ

local function packet(value, depth)
	depth = depth or 0
	assert(depth < 20, "слишком глубокая таблица для RemoteEvent")
	local kind = type(value)
	if kind == "function" or kind == "thread" then
		error(`RemoteEvent не умеет передавать {kind}`)
	end
	if Instances.isInstance(value) then
		return if Instances.inGame(value) then value else nil
	end
	if kind ~= "table" then
		return value
	end
	local copy, numbers, strings = {}, 0, 0
	for key, item in value do
		if type(key) == "number" then
			numbers += 1
		else
			assert(type(key) == "string", "ключи таблиц в RemoteEvent должны быть строками или числами")
			strings += 1
		end
		copy[key] = packet(item, depth + 1)
	end
	assert(numbers == 0 or strings == 0, "RemoteEvent портит таблицы со смешанными ключами")
	assert(numbers == #value, "RemoteEvent портит списки с дырками")
	return copy
end

local clientOf = {} -- [Player] = контекст клиента

local function deliver(context, remote, eventName, ...)
	local args = table.pack(...)
	for i = 1, args.n do
		args[i] = packet(args[i])
	end
	local thread = newThread(context, function()
		Instances.getSignal(data(remote), eventName):FireIn(context, table.unpack(args, 1, args.n))
	end)
	sleep(thread, Engine.latency)
end

Instances.methods("RemoteEvent", {
	FireServer = function(self, ...)
		assert(current.kind == "client", "FireServer can only be called from the client")
		deliver(serverContext, self, "OnServerEvent", current.player, ...)
	end,
	FireClient = function(self, player, ...)
		assert(current.kind == "server", "FireClient can only be called from the server")
		assert(Instances.isInstance(player) and player:IsA("Player"), "FireClient: player argument must be a Player object")
		if clientOf[player] then
			deliver(clientOf[player], self, "OnClientEvent", ...)
		end
	end,
	FireAllClients = function(self, ...)
		assert(current.kind == "server", "FireAllClients can only be called from the server")
		for _, context in clientOf do
			deliver(context, self, "OnClientEvent", ...)
		end
	end,
})
Instances.events("RemoteEvent", { "OnServerEvent", "OnClientEvent" })

---------------------------------------------------------------- DATASTORE

local dataCalls = 0
Engine.dataStoreCalls = function()
	return dataCalls
end

local function storeCall(store, action)
	dataCalls += 1
	if Engine.dataStoreMode == "noapi" then
		error("403: Forbidden (Studio access to APIs is not allowed)")
	end
	taskLibrary.wait(0.1)
	if Engine.dataStoreMode == "flaky" then
		Engine.flakyLeft = (Engine.flakyLeft or 2) - 1
		if Engine.flakyLeft >= 0 then
			error("502: API Services rejected request")
		end
	end
	local bucket = Engine.dataStore[data(store).storeName]
	return action(bucket)
end

Instances.methods("DataStoreService", {
	GetDataStore = function(_, name)
		assert(current.kind == "server", "DataStoreService доступен только серверу")
		if Engine.dataStoreMode == "unpublished" then
			error("You must publish this place to the web to access DataStore.")
		end
		Engine.dataStore[name] = Engine.dataStore[name] or {}
		local store = Instances.create("DataStore")
		data(store).storeName = name
		return store
	end,
})
local function toJson(value)
	local function check(item, path)
		local kind = typeof(item)
		if kind == "table" then
			assert(not Instances.isInstance(item), `DataStore не хранит объекты ({path})`)
			local numbers, strings = 0, 0
			for key, child in item do
				if type(key) == "number" then numbers += 1 else strings += 1 end
				check(child, `{path}.{key}`)
			end
			assert(numbers == 0 or strings == 0, `DataStore портит таблицы со смешанными ключами ({path})`)
			assert(numbers == #item, `DataStore портит списки с дырками ({path})`)
		elseif kind == "number" then
			assert(item == item and math.abs(item) ~= math.huge, `DataStore не хранит NaN и бесконечность ({path})`)
		else
			assert(kind == "string" or kind == "boolean" or kind == "nil", `DataStore не хранит {kind} ({path})`)
		end
	end
	check(value, "data")
	return serde.encode("json", value)
end
Instances.methods("GlobalDataStore", {
	GetAsync = function(self, key)
		return storeCall(self, function(bucket)
			return if bucket[key] then serde.decode("json", bucket[key]) else nil
		end)
	end,
	SetAsync = function(self, key, value)
		return storeCall(self, function(bucket)
			bucket[key] = toJson(value)
		end)
	end,
	UpdateAsync = function(self, key, transform)
		return storeCall(self, function(bucket)
			local old = if bucket[key] then serde.decode("json", bucket[key]) else nil
			local result = transform(old)
			if result == nil then
				return nil
			end
			bucket[key] = toJson(result)
			return serde.decode("json", bucket[key])
		end)
	end,
	RemoveAsync = function(self, key)
		return storeCall(self, function(bucket)
			bucket[key] = nil
		end)
	end,
})

---------------------------------------------------------------- ИГРОКИ И ПЕРСОНАЖИ

local Players = getService("Players")
data(Players).props.RespawnTime = 5
data(Players).props.CharacterAutoLoads = true
Instances.events("Players", { "PlayerAdded", "PlayerRemoving" })
Instances.getters("Players", {
	LocalPlayer = function()
		return current.player
	end,
	MaxPlayers = function()
		return 8
	end,
})
Instances.methods("Players", {
	GetPlayers = function()
		local list = {}
		for _, child in data(Players).children do
			if data(child).class == "Player" then
				table.insert(list, child)
			end
		end
		return list
	end,
	GetPlayerFromCharacter = function(_, character)
		for _, player in Players:GetPlayers() do
			if character ~= nil and data(player).props.Character == character then
				return player
			end
		end
		return nil
	end,
	GetPlayerByUserId = function(_, userId)
		for _, player in Players:GetPlayers() do
			if player.UserId == userId then
				return player
			end
		end
		return nil
	end,
})
Instances.events("Player", { "CharacterAdded", "CharacterRemoving", "CharacterAppearanceLoaded", "Chatted", "Idled" })
Instances.events("Humanoid", { "Died", "StateChanged", "HealthChanged", "Running", "Jumping" })
Instances.events("Tool", { "Activated", "Deactivated", "Equipped", "Unequipped" })

-- Тело персонажа: имя, размер, смещение от HumanoidRootPart
local BODY = {
	{ "UpperTorso", Vector3.new(2, 1.6, 1), CFrame.new(0, 0.2, 0) },
	{ "LowerTorso", Vector3.new(2, 0.4, 1), CFrame.new(0, -0.8, 0) },
	{ "Head", Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 1.6, 0) },
	{ "RightHand", Vector3.new(1, 0.3, 1), CFrame.new(1.5, -0.9, 0) },
	{ "RightLowerArm", Vector3.new(1, 1.1, 1), CFrame.new(1.5, 0, 0) },
	{ "LeftHand", Vector3.new(1, 0.3, 1), CFrame.new(-1.5, -0.9, 0) },
	{ "LeftLowerArm", Vector3.new(1, 1.1, 1), CFrame.new(-1.5, 0, 0) },
	{ "RightFoot", Vector3.new(1, 0.3, 1), CFrame.new(0.5, -2.85, 0) },
	{ "RightLowerLeg", Vector3.new(1, 1.6, 1), CFrame.new(0.5, -1.9, 0) },
	{ "LeftFoot", Vector3.new(1, 0.3, 1), CFrame.new(-0.5, -2.85, 0) },
	{ "LeftLowerLeg", Vector3.new(1, 1.6, 1), CFrame.new(-0.5, -1.9, 0) },
}

local function spawnPoint()
	local options = {}
	Instances.eachDescendant(workspace, function(child)
		if data(child).class == "SpawnLocation" and child.Enabled and child.Neutral then
			table.insert(options, child)
		end
	end)
	if #options == 0 then
		return CFrame.new(0, 100, 0)
	end
	return options[math.random(#options)].CFrame * CFrame.new(0, 3.5, 0)
end

local function removeCharacter(player)
	local character = data(player).props.Character
	if character then
		Instances.fire(player, "CharacterRemoving", character)
		flush()
		data(player).props.Character = nil
		character:Destroy()
	end
end

local loadCharacter

local function buildCharacter(player)
	local character = Instances.create("Model")
	character.Name = player.Name
	local root = Instances.create("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.CanCollide = true
	root.Parent = character
	for _, item in BODY do
		local part = Instances.create("Part")
		part.Name = item[1]
		part.Size = item[2]
		part.Parent = character
		local joint = Instances.create("Motor6D")
		joint.Name = item[1]
		joint.Part0, joint.Part1, joint.C0 = root, part, item[3]
		joint.Parent = part
	end
	local face = Instances.create("Decal")
	face.Name = "face"
	face.Parent = character.Head
	character.PrimaryPart = root
	local humanoid = Instances.create("Humanoid")
	data(humanoid).props.Health = 100
	humanoid.Parent = character
	return character
end

function loadCharacter(player)
	if data(player).destroyed then
		return
	end
	removeCharacter(player)
	-- движок при возрождении пересоздаёт рюкзак
	local oldBackpack = player:FindFirstChildOfClass("Backpack")
	if oldBackpack then
		oldBackpack:Destroy()
	end
	local backpack = Instances.create("Backpack")
	backpack.Parent = player

	local character = buildCharacter(player)
	data(player).props.Character = character
	Instances.changed(player, "Character")
	Instances.fire(player, "CharacterAdded", character)
	-- Порядок из документации LoadCharacterAsync: сначала CharacterAdded, потом грузится
	-- внешность, и только затем персонаж попадает в Workspace и на точку появления
	taskLibrary.delay(Engine.avatarTime, function()
		if not data(character).destroyed then
			character.Parent = workspace
			character:PivotTo(spawnPoint())
		end
	end)
end

Instances.methods("Player", {
	LoadCharacterAsync = loadCharacter,
	LoadCharacter = loadCharacter,
	Kick = function(self, message)
		data(self).kicked = message or ""
		taskLibrary.defer(Engine.removePlayer, self)
	end,
	GetMouse = function()
		error("GetMouse в симуляторе не поддержан")
	end,
})

local function die(humanoid)
	local d = data(humanoid)
	if d.dead then
		return
	end
	d.dead = true
	Instances.fire(humanoid, "Died")
	local player = Players:GetPlayerFromCharacter(d.parent)
	if player and Players.CharacterAutoLoads then
		taskLibrary.delay(Players.RespawnTime, function()
			if not data(player).destroyed then
				loadCharacter(player)
			end
		end)
	end
end

Instances.getters("Humanoid", {
	RootPart = function(self)
		return self.Parent and self.Parent:FindFirstChild("HumanoidRootPart")
	end,
	MoveDirection = function(_, d)
		return d.moveDirection or Vector3.zero
	end,
	SeatPart = function()
		return nil
	end,
})
Instances.setters("Humanoid", {
	Health = function(self, value, d)
		d.props.Health = math.clamp(value, 0, self.MaxHealth)
		Instances.changed(self, "Health")
		if value <= 0 then
			die(self)
		end
	end,
})

local function toolHandle(tool)
	return tool:FindFirstChild("Handle")
end

Instances.methods("Humanoid", {
	TakeDamage = function(self, amount)
		self.Health -= amount
	end,
	UnequipTools = function(self)
		local player = Players:GetPlayerFromCharacter(self.Parent)
		for _, child in self.Parent:GetChildren() do
			if child:IsA("Tool") then
				child.Parent = player and player:FindFirstChildOfClass("Backpack")
			end
		end
	end,
	EquipTool = function(self, tool)
		self:UnequipTools()
		tool.Parent = self.Parent
	end,
	ChangeState = function(_, state)
		assert(typeof(state) == "EnumItem", "ChangeState ждёт Enum.HumanoidStateType")
	end,
	SetStateEnabled = function() end,
	GetState = function(_)
		return Enum.HumanoidStateType.Running
	end,
})

-- Инструмент в руке: движок приваривает Handle к правой ладони
local function gripTool(tool)
	local hand = tool.Parent and tool.Parent:FindFirstChild("RightHand")
	local handle = toolHandle(tool)
	if not (hand and handle and tool.Parent:FindFirstChildOfClass("Humanoid")) then
		return
	end
	assert(not handle.Anchored, "Handle инструмента закреплён (Anchored): персонаж застрянет на месте")
	local grip = Instances.create("Weld")
	grip.Name = "RightGrip"
	grip.C0 = CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	grip.C1 = tool.Grip
	grip.Part0, grip.Part1 = hand, handle
	grip.Parent = hand
	data(tool).grip = grip
	Instances.fire(tool, "Equipped")
end

---------------------------------------------------------------- ОКРУЖЕНИЕ СКРИПТОВ

local RandomClass = {}
RandomClass.__index = RandomClass
function RandomClass.NextNumber(_, low, high)
	low, high = low or 0, high or 1
	return low + math.random() * (high - low)
end
function RandomClass.NextInteger(_, low, high)
	return math.random(low, high)
end
function RandomClass:Clone()
	return self
end

local function scriptType(value)
	if Instances.isInstance(value) then
		return "Instance"
	elseif type(value) == "table" then
		if rawget(value, "isSignal") then
			return "RBXScriptSignal"
		elseif rawget(value, "isConnection") then
			return "RBXScriptConnection"
		elseif rawget(value, "isTweenInfo") then
			return "TweenInfo"
		end
	end
	return typeof(value)
end

local sources = setmetatable({}, { __mode = "k" })
Engine.sources = sources

local globals = {
	math = math, string = string, table = table, coroutine = coroutine, utf8 = utf8, bit32 = bit32,
	pcall = pcall, xpcall = xpcall, error = error, assert = assert, select = select, pairs = pairs,
	ipairs = ipairs, next = next, tostring = tostring, tonumber = tonumber, setmetatable = setmetatable,
	getmetatable = getmetatable, rawget = rawget, rawset = rawset, rawequal = rawequal, rawlen = rawlen,
	unpack = unpack, debug = debug, buffer = buffer,
	Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, CFrame = roblox.CFrame, Color3 = roblox.Color3,
	UDim = roblox.UDim, UDim2 = roblox.UDim2, Enum = roblox.Enum, NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence, NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence, ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
	Font = roblox.Font, Rect = roblox.Rect, BrickColor = roblox.BrickColor, Ray = roblox.Ray,
	PhysicalProperties = roblox.PhysicalProperties,
	Instance = { new = Instances.new },
	RaycastParams = { new = newRaycastParams },
	Random = {
		new = function()
			return setmetatable({}, RandomClass)
		end,
	},
	TweenInfo = {
		new = function(time, style, direction, repeatCount, reverses, delayTime)
			assert(style == nil or typeof(style) == "EnumItem", "TweenInfo: стиль должен быть Enum.EasingStyle")
			assert(direction == nil or typeof(direction) == "EnumItem", "TweenInfo: направление должно быть Enum.EasingDirection")
			return {
				isTweenInfo = true, Time = time or 1, RepeatCount = repeatCount or 0,
				Reverses = reverses or false, DelayTime = delayTime or 0,
			}
		end,
	},
	task = taskLibrary,
	game = game,
	workspace = workspace,
	typeof = scriptType,
	type = function(value)
		return if scriptType(value) == "Instance" then "userdata" else type(value)
	end,
	print = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		table.insert(Engine.prints, table.concat(parts, " "))
		if not Engine.quiet then
			print("  [print]", table.concat(parts, " "))
		end
	end,
	warn = function(...)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		table.insert(Engine.warnings, table.concat(parts, " "))
		if not Engine.quiet then
			print("  [warn]", table.concat(parts, " "))
		end
	end,
	os = {
		time = function(parts)
			return if parts then os.time(parts) else math.floor(Engine.epoch + Engine.now)
		end,
		clock = function()
			return Engine.now
		end,
		date = os.date,
	},
	time = function()
		return Engine.now
	end,
	tick = function()
		return Engine.epoch + Engine.now
	end,
	-- устаревшие глобальные функции: их в игре быть не должно
	wait = function()
		error("вместо wait нужен task.wait")
	end,
	spawn = function()
		error("вместо spawn нужен task.spawn")
	end,
	delay = function()
		error("вместо delay нужен task.delay")
	end,
}

local function loadScript(instance, context)
	local source = sources[instance]
	assert(source, `у скрипта {instance:GetFullName()} нет исходника`)
	local environment = table.clone(globals)
	environment.script = instance
	environment.require = function(module)
		assert(Instances.isInstance(module) and module:IsA("ModuleScript"), "require ждёт ModuleScript")
		local cached = context.modules[module]
		if cached == nil then
			context.modules[module] = "loading"
			cached = loadScript(module, context)()
			assert(cached ~= nil, `Module code did not return exactly one value: {module.Name}`)
			context.modules[module] = cached
		end
		assert(cached ~= "loading", `Requested module was required recursively: {module.Name}`)
		return cached
	end
	return luau.load(source.code, {
		debugName = source.path,
		environment = environment,
		injectGlobals = false,
	})
end

function Engine.require(module, context)
	context = context or serverContext
	if context.modules[module] == nil then
		local previous = current
		current = context
		context.modules[module] = loadScript(module, context)()
		current = previous
	end
	return context.modules[module]
end

local function runScript(instance, context)
	local thread = newThread(context, loadScript(instance, context))
	resume(thread)
	flush()
end

---------------------------------------------------------------- ЗАГРУЗКА ИСХОДНИКОВ

local SCRIPT_KINDS = { { "%.server%.luau$", "Script" }, { "%.client%.luau$", "LocalScript" }, { "%.luau$", "ModuleScript" } }
local starterScripts = Instances.create("StarterPlayerScripts")
starterScripts.Parent = getService("StarterPlayer")

function Engine.mount(root)
	local places = {
		ReplicatedStorage = getService("ReplicatedStorage"),
		ServerScriptService = getService("ServerScriptService"),
		StarterPlayerScripts = starterScripts,
	}
	for folder, parent in places do
		for _, file in fs.readDir(`{root}/{folder}`) do
			for _, kind in SCRIPT_KINDS do
				local name, count = string.gsub(file, kind[1], "")
				if count > 0 then
					local instance = Instances.create(kind[2])
					instance.Name = name
					sources[instance] = { path = `{folder}/{file}`, code = fs.readFile(`{root}/{folder}/{file}`) }
					instance.Parent = parent
					break
				end
			end
		end
	end
end

function Engine.startServer()
	for _, child in getService("ServerScriptService"):GetChildren() do
		if child.ClassName == "Script" then
			runScript(child, serverContext)
		end
	end
end

local nextUserId = 1000

-- withClient: запустить ли для игрока клиентские скрипты (интерфейс и эффекты)
function Engine.addPlayer(name, withClient, userId)
	nextUserId += 1
	local player = Instances.create("Player")
	player.Name = name
	local props = data(player).props
	props.UserId = userId or nextUserId
	props.DisplayName = name
	for _, className in { "PlayerGui", "PlayerScripts", "Backpack", "StarterGear" } do
		local child = Instances.create(className)
		child.Parent = player
	end
	player.Parent = Players
	Instances.fire(Players, "PlayerAdded", player)
	flush()
	if Players.CharacterAutoLoads then
		taskLibrary.delay(0.2, loadCharacter, player)
	end
	if withClient then
		local context = { kind = "client", name = name, player = player, modules = {} }
		clientOf[player] = context
		local scripts = player:FindFirstChildOfClass("PlayerScripts")
		for _, source in starterScripts:GetChildren() do
			local copy = source:Clone()
			sources[copy] = sources[source]
			copy.Parent = scripts
		end
		for _, child in scripts:GetChildren() do
			if child.ClassName == "LocalScript" then
				runScript(child, context)
			end
		end
	end
	return player
end

function Engine.clientContext(player)
	return clientOf[player]
end

function Engine.removePlayer(player)
	if data(player).destroyed then
		return
	end
	Instances.fire(Players, "PlayerRemoving", player)
	flush()
	removeCharacter(player)
	clientOf[player] = nil
	player:Destroy()
	flush()
end

function Engine.closeServer()
	local left = #closeCallbacks
	for _, player in Players:GetPlayers() do
		Instances.fire(Players, "PlayerRemoving", player)
	end
	for _, item in closeCallbacks do
		local thread = newThread(item.context, function()
			item.callback()
			left -= 1
		end)
		resume(thread)
	end
	local started = Engine.now
	while left > 0 and Engine.now - started < 30 do
		Engine.step(0.05)
	end
	return left == 0, Engine.now - started
end

---------------------------------------------------------------- ШАГ ВРЕМЕНИ

local grips = {}
local function updateTools()
	for _, player in Players:GetPlayers() do
		local character = data(player).props.Character
		if character then
			for _, tool in character:GetChildren() do
				if data(tool).class == "Tool" and not data(tool).grip then
					gripTool(tool)
					grips[tool] = character
				end
			end
		end
	end
	for tool, character in grips do
		if data(tool).parent ~= character then
			grips[tool] = nil
			local grip = data(tool).grip
			if grip then
				grip:Destroy()
				data(tool).grip = nil
				if not data(tool).destroyed then
					Instances.fire(tool, "Unequipped")
				end
			end
		end
	end
end

-- Незакреплённые детали летят по прямой с учётом силы тяжести (снежки)
local flying = setmetatable({}, { __mode = "k" })
Instances.onEnterGame(function(instance)
	if data(instance).info.isA.BasePart and Instances.isDescendantOf(instance, workspace) then
		flying[instance] = true
	end
end)
local function movePhysics(dt)
	for part in flying do
		local d = data(part)
		if d.destroyed or d.parent == nil then
			flying[part] = nil
		elseif d.velocity and not d.props.Anchored and not Instances.activeWeld(part) and part.Name ~= "HumanoidRootPart" then
			d.velocity -= Vector3.new(0, 196.2 * dt, 0)
			d.props.CFrame = (d.props.CFrame or CFrame.new()) + d.velocity * dt
			if d.props.CFrame.Y < -500 then
				part:Destroy()
			end
		end
	end
end

function Engine.step(dt)
	dt = dt or 1 / 30
	Engine.now += dt
	movePhysics(dt)
	updateTools()

	local runService = getService("RunService")
	local render = data(runService).signals.RenderStepped
	if render then
		render:Fire(dt)
	end
	flush()

	local ready = {}
	for i = #sleeping, 1, -1 do
		if sleeping[i].at <= Engine.now + 1e-9 then
			table.insert(ready, sleeping[i])
			sleeping[i] = sleeping[#sleeping]
			sleeping[#sleeping] = nil
		end
	end
	table.sort(ready, function(a, b)
		return if a.at ~= b.at then a.at < b.at else a.order < b.order
	end)
	for _, item in ready do
		if coroutine.status(item.thread) == "suspended" then
			resume(item.thread, table.unpack(item.args, 1, item.args.n))
			flush()
		end
	end

	Instances.fire(runService, "Stepped", Engine.now, dt)
	Instances.fire(runService, "Heartbeat", dt)
	flush()
end

function Engine.run(seconds, dt)
	local finish = Engine.now + seconds
	while Engine.now < finish - 1e-9 do
		Engine.step(dt)
	end
end

-- Крутить время, пока условие не выполнится; false — если не дождались
function Engine.waitUntil(condition, timeout, dt)
	local finish = Engine.now + (timeout or 10)
	while not condition() do
		if Engine.now >= finish then
			return false
		end
		Engine.step(dt)
	end
	return true
end

---------------------------------------------------------------- ДЕЙСТВИЯ ИГРОКА

local function rootOf(player)
	local character = data(player).props.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end
Engine.rootOf = rootOf

function Engine.teleport(player, position)
	local root = rootOf(player)
	assert(root, `у {player.Name} нет персонажа`)
	root.CFrame = CFrame.new(position.X, 3, position.Z)
end

-- Идти по прямой со скоростью, которую назначил сервер. Возвращает, дошёл ли.
function Engine.walk(player, position, timeout)
	local goal = Vector3.new(position.X, 3, position.Z)
	return Engine.waitUntil(function()
		local root = rootOf(player)
		if not root then
			return false
		end
		local offset = goal - root.Position
		if offset.Magnitude < 0.5 then
			return true
		end
		local stride = root.Parent:FindFirstChildOfClass("Humanoid").WalkSpeed / 30
		if stride > 0 then
			local position2 = if offset.Magnitude <= stride then goal else root.Position + offset.Unit * stride
			root.CFrame = CFrame.lookAt(position2, position2 + offset)
		end
		return false
	end, timeout or 30)
end

function Engine.face(player, position)
	local root = rootOf(player)
	root.CFrame = CFrame.lookAt(root.Position, Vector3.new(position.X, root.Position.Y, position.Z))
end

-- Зажать кнопку подсказки. Возвращает false, если подсказка игроку недоступна.
function Engine.usePrompt(player, prompt)
	local root = rootOf(player)
	if not root or not Instances.inGame(prompt) or not prompt.Enabled then
		return false
	end
	local holder = prompt.Parent
	local part = if holder:IsA("Attachment") then holder.Parent else holder
	local center = if holder:IsA("Attachment") then part.CFrame * holder.CFrame.Position else part.Position
	if (center - root.Position).Magnitude > prompt.MaxActivationDistance then
		return false
	end
	Instances.fire(prompt, "PromptButtonHoldBegan", player)
	flush()
	Engine.run(prompt.HoldDuration)
	if not Instances.inGame(prompt) or not prompt.Enabled then
		return false
	end
	Instances.fire(prompt, "Triggered", player)
	flush()
	return true
end
Instances.events("ProximityPrompt", { "Triggered", "TriggerEnded", "PromptButtonHoldBegan", "PromptButtonHoldEnded", "PromptShown", "PromptHidden" })
Instances.events("ProximityPromptService", { "PromptTriggered", "PromptShown", "PromptHidden", "PromptButtonHoldBegan" })

function Engine.equip(player, toolName)
	local character = data(player).props.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local tool = backpack:FindFirstChild(toolName) or character:FindFirstChild(toolName)
	assert(tool, `у {player.Name} нет предмета «{toolName}»`)
	character:FindFirstChildOfClass("Humanoid"):EquipTool(tool)
	Engine.step()
	return tool
end

function Engine.useTool(player)
	local tool = data(player).props.Character:FindFirstChildOfClass("Tool")
	if not tool then
		return false
	end
	Instances.fire(tool, "Activated")
	flush()
	return true
end

function Engine.click(button)
	Instances.fire(button, "Activated")
	flush()
end
Instances.events("GuiButton", { "Activated", "MouseButton1Click", "MouseButton1Down" })
Instances.events("GuiObject", { "MouseEnter", "MouseLeave", "InputBegan", "InputEnded" })
Instances.events("TextBox", { "FocusLost", "Focused" })
Instances.events("UserInputService", { "InputBegan", "InputEnded", "LastInputTypeChanged" })
Instances.getters("UserInputService", {
	TouchEnabled = function()
		return Engine.touch == true
	end,
	KeyboardEnabled = function()
		return Engine.touch ~= true
	end,
	GamepadEnabled = function()
		return false
	end,
})
Instances.methods("UserInputService", {
	GetStringForKeyCode = function(_, key)
		return key.Name
	end,
})
Instances.methods("ContentProvider", {
	PreloadAsync = function(_, list, callback)
		taskLibrary.wait(0.1)
		for _, item in list do
			-- в «этой версии Roblox» встроенные звуки лежат файлами .wav
			local found = not string.find(item.SoundId, "^rbxasset://") or string.find(item.SoundId, "%.wav$")
			callback(item.SoundId, if found then roblox.Enum.AssetFetchStatus.Success else roblox.Enum.AssetFetchStatus.Failure)
		end
	end,
})
Instances.methods("Sound", { Play = function() end, Stop = function() end })
Instances.methods("ParticleEmitter", { Emit = function() end, Clear = function() end })
Instances.methods("StarterGui", { SetCoreGuiEnabled = function() end, SetCore = function() end })
Instances.methods("SoundService", {
	PlayLocalSound = function(_, sound)
		assert(sound:IsA("Sound"), "PlayLocalSound ждёт Sound")
	end,
})

-- Выполнить функцию от имени сервера (или клиента), как будто это код скрипта
function Engine.as(context, callback, ...)
	local results
	local thread = newThread(context, function(...)
		results = table.pack(callback(...))
	end)
	resume(thread, ...)
	flush()
	if results then
		return table.unpack(results, 1, results.n)
	end
	return nil
end

Engine.Instances = Instances
Engine.data = data
return Engine
