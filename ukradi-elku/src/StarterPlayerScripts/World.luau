--[[
	Живой мир у игрока: ёлки скачут, лента едет, идёт снег, тикают деньги и замки.
	Здесь только картинка. Деньги, кражи и покупки считает сервер.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent:WaitForChild("Audio"))
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Util = require(ReplicatedStorage:WaitForChild("Util"))

local World = {}

local player = Players.LocalPlayer
local rgb = Color3.fromRGB

-- Вызвать callback для всех объектов с этим тегом: и нынешних, и будущих
local function onTagged(tag, callback)
	CollectionService:GetInstanceAddedSignal(tag):Connect(callback)
	for _, instance in CollectionService:GetTagged(tag) do
		task.spawn(callback, instance)
	end
end

local function isMine(instance)
	local base = instance:GetAttribute("Base")
	return base ~= nil and base == player:GetAttribute("Base")
end

---------------------------------------------------------------- ЁЛКИ

local trees = {}

-- Ёлки игрока: "Slot" — стоят на базе, "Walk" — скачут к нему, "Carried" — их уносит вор
function World.myTrees(state)
	local list = {}
	for model in trees do
		if model:GetAttribute("State") == state and isMine(model) then
			table.insert(list, model)
		end
	end
	return list
end

local function addHighlight(model, color)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.FillTransparency = 0.7
	highlight.OutlineColor = color
	highlight.Adornee = model
	highlight.Parent = model
end

onTagged("Tree", function(model)
	local root = model:WaitForChild("Root", 10)
	if not root or not model.Parent then
		return -- ёлку уже убрали
	end
	local state = model:GetAttribute("State")
	local points, speed, start = Util.loadPath(model)
	trees[model] = {
		root = root,
		state = state,
		points = if #points > 1 then points else nil,
		speed = speed,
		start = start,
		home = root.CFrame,
		look = root.CFrame.LookVector,
		phase = math.random() * math.pi * 2,
	}

	if state == "Carried" then
		addHighlight(model, rgb(255, 60, 60))
	elseif state == "Slot" and isMine(model) then
		-- своя ёлка: вместо «Украсть» кнопка предлагает её продать
		local prompt = root:WaitForChild("PromptPoint"):WaitForChild("ProximityPrompt")
		local price = Config.TreeById[model:GetAttribute("TreeId")].price * Config.SellShare
		prompt.ActionText = `Продать за {Util.money(math.floor(price))}`
	end
end)
CollectionService:GetInstanceRemovedSignal("Tree"):Connect(function(model)
	trees[model] = nil
end)

local function animateTrees(seconds)
	local now = workspace:GetServerTimeNow()
	local eye = workspace.CurrentCamera.CFrame.Position
	for _, tree in trees do
		-- ёлку в руках вора двигает сам вор: трогать её нельзя
		if not tree.root.Anchored then
			continue
		end
		if tree.points then
			local point, direction = Util.pathPoint(tree.points, (now - tree.start) * tree.speed)
			local walking = tree.state == "Walk"
			local beat = now * (if walking then 9 else 6) + tree.phase
			tree.look = tree.look:Lerp(Vector3.new(direction.X, 0, direction.Z), math.min(seconds * 10, 1))
			local hop = math.abs(math.sin(beat)) * (if walking then 1.8 else 0.5)
			tree.root.CFrame = CFrame.lookAt(point, point + tree.look)
				* CFrame.new(0, hop, 0)
				* CFrame.Angles(0, 0, math.sin(beat) * 0.08)
		elseif (tree.home.Position - eye).Magnitude < 90 then
			-- на базе ёлки пританцовывают; дальние не двигаем, чтобы не грузить телефон
			local beat = now * 2.5 + tree.phase
			tree.root.CFrame = tree.home
				* CFrame.new(0, math.abs(math.sin(beat)) * 0.25, 0)
				* CFrame.Angles(0, math.sin(beat * 0.5) * 0.12, math.sin(beat) * 0.03)
		end
	end
end

-- Радужные ёлки переливаются
Util.every(0.1, function()
	local now = os.clock()
	for model in trees do
		if model:GetAttribute("Mutation") == "rainbow" then
			for _, part in model:GetChildren() do
				if part.Name == "Leaf" then
					part.Color = Color3.fromHSV((now * 0.2 + part:GetAttribute("Tier") * 0.17) % 1, 0.65, 1)
				end
			end
		end
	end
end)

---------------------------------------------------------------- СНЕГОВИКИ
-- Сервер двигает снеговика рывками. Запоминаем, куда он его поставил, и подъезжаем плавно.

local snowmen = {}
onTagged("Snowman", function(model)
	local root = model:WaitForChild("Root", 10)
	if root then
		snowmen[model] = { root = root, shown = root.CFrame, target = root.CFrame }
	end
end)
CollectionService:GetInstanceRemovedSignal("Snowman"):Connect(function(model)
	snowmen[model] = nil
end)

local function animateSnowmen(seconds)
	for _, snowman in snowmen do
		local current = snowman.root.CFrame
		if (current.Position - snowman.shown.Position).Magnitude > 0.001 or current.LookVector:Dot(snowman.shown.LookVector) < 0.9999 then
			snowman.target = current -- сервер прислал новое место
		end
		snowman.shown = snowman.shown:Lerp(snowman.target, 1 - math.exp(-10 * seconds))
		snowman.root.CFrame = snowman.shown
		snowman.shown = snowman.root.CFrame
	end
end

---------------------------------------------------------------- БАЗЫ

local bases = {}

function World.myBase()
	return bases[player:GetAttribute("Base")]
end

-- Сколько секунд база ещё закрыта
local function lockLeft(base)
	return (base:GetAttribute("LockedUntil") or 0) - workspace:GetServerTimeNow()
end

function World.myLockLeft()
	local base = World.myBase()
	return if base then lockLeft(base) else 0
end

local function newSign(parent, width, height, lift, color, distance)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(width, height)
	gui.StudsOffsetWorldSpace = Vector3.new(0, lift, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = distance
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = color
	text.TextScaled = true
	text.Text = ""
	text.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = rgb(20, 25, 35)
	stroke.Parent = text
	gui.Adornee = parent
	gui.Parent = parent
	return text
end

onTagged("Base", function(model)
	local gate = model:WaitForChild("Gate")
	model:WaitForChild("LockPad"):WaitForChild("Info")
	-- середина ворот на высоте 22, а таймер нужен на уровне глаз
	newSign(gate, 10, 2.6, -14.5, rgb(255, 90, 90), 130).Parent.Name = "LockTimer"
	bases[model:GetAttribute("Index")] = model
end)

local function updateBases()
	local mine = World.myBase()
	for _, base in bases do
		local left = lockLeft(base)
		base.Gate.LockTimer.Text.Text = if left > 0 then `🔒 {Util.clock(left)}` else ""
		local button = base.LockPad.Info
		button.Enabled = base == mine
		button.Text.Text = if left > 0 then Util.clock(left) else "🔒 ЗАКРЫТЬ БАЗУ"
	end
	if mine and not mine:FindFirstChild("HomeSign") then
		local folder = Instance.new("Folder")
		folder.Name = "HomeSign"
		folder.Parent = mine
		local sign = newSign(mine.Sign, 14, 3, 4.4, rgb(130, 255, 140), 400)
		sign.Text = "🏠 ТВОЯ БАЗА"
		sign.Parent.AlwaysOnTop = true
	end
end

-- Деньги на зелёных плитах. Сервер прислал, сколько было и сколько прибавляется.
local function updatePads()
	local now = workspace:GetServerTimeNow()
	for _, pad in CollectionService:GetTagged("CashPad") do
		local info = pad:FindFirstChild("Info")
		if not info then
			continue
		end
		local rate = pad:GetAttribute("Rate") or 0
		local cash = (pad:GetAttribute("Stored") or 0) + rate * (now - (pad:GetAttribute("Since") or now))
		if cash >= 1 then
			info.Text.Text = Util.money(math.floor(cash))
		elseif isMine(pad) and pad:GetAttribute("Open") == false then
			-- закрытые места открываются перерождениями
			local index = tonumber(string.match(pad.Parent.Name, "%d+"))
			info.Text.Text = `🔒 ⭐{index - Config.StartSlots}`
		else
			info.Text.Text = ""
		end
	end
end

-- Своя база пропускает хозяина даже закрытая
local function openMyGate()
	local mine = World.myBase()
	if mine and mine.Gate.CanCollide then
		mine.Gate.CanCollide = false
	end
end

---------------------------------------------------------------- ЛЕНТА

local belt, stripes = nil, {}
task.spawn(function()
	local map = workspace:WaitForChild("Map")
	stripes = map:WaitForChild("Stripes"):GetChildren()
	belt = map:WaitForChild("Belt")
end)

local function moveBelt()
	if not belt then
		return
	end
	local length = belt.Size.X - 24 -- концы ленты спрятаны в домиках
	local shift = workspace:GetServerTimeNow() * Config.Belt.Speed
	for i, stripe in stripes do
		local x = (shift + (i - 1) * length / #stripes) % length - length / 2
		stripe.CFrame = belt.CFrame * CFrame.new(x, belt.Size.Y / 2 + 0.02, 0)
	end
end

---------------------------------------------------------------- СНЕГ

local cloud = Instance.new("Part")
cloud.Name = "SnowCloud"
cloud.Size = Vector3.new(110, 1, 110)
cloud.Transparency = 1
cloud.Anchored = true
cloud.CanCollide = false
cloud.CanTouch = false
cloud.CanQuery = false
local snow = Instance.new("ParticleEmitter")
snow.EmissionDirection = Enum.NormalId.Bottom
snow.Color = ColorSequence.new(rgb(255, 255, 255))
snow.Size = NumberSequence.new(0.3)
snow.Transparency = NumberSequence.new(0.1)
snow.LightEmission = 0.3
snow.Speed = NumberRange.new(9, 14)
snow.Lifetime = NumberRange.new(4, 5)
snow.SpreadAngle = Vector2.new(20, 20)
snow.Rate = 160
snow.Parent = cloud
cloud.Parent = workspace

---------------------------------------------------------------- СОБЫТИЯ

local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
local calm = {
	clock = Lighting.ClockTime,
	density = if atmosphere then atmosphere.Density else 0,
	haze = if atmosphere then atmosphere.Haze else 0,
}
local tint = Instance.new("ColorCorrectionEffect")
tint.Name = "EventTint"
tint.Parent = Lighting

local EVENT_LOOKS = {
	blizzard = { snow = 700, wind = 28, density = 0.42, haze = 3, tint = rgb(225, 238, 255) },
	goldrush = { snowColor = rgb(255, 210, 70), snow = 300, tint = rgb(255, 240, 200) },
	newyear = { clock = 24, snow = 250, tint = rgb(255, 225, 250), fireworks = true },
}

local function showEvent()
	local look = EVENT_LOOKS[workspace:GetAttribute("Event")] or {}
	local info = TweenInfo.new(3)
	TweenService:Create(Lighting, info, { ClockTime = look.clock or calm.clock }):Play()
	TweenService:Create(tint, info, { TintColor = look.tint or rgb(255, 255, 255) }):Play()
	if atmosphere then
		TweenService:Create(atmosphere, info, { Density = look.density or calm.density, Haze = look.haze or calm.haze }):Play()
	end
	snow.Rate = look.snow or 160
	snow.Acceleration = Vector3.new(look.wind or 0, 0, 0)
	snow.Color = ColorSequence.new(look.snowColor or rgb(255, 255, 255))
end

-- Вспышка частиц в точке
local function burst(position, count, color, speed, size, lifetime)
	local part = Instance.new("Part")
	part.Name = "Burst"
	part.Size = Vector3.one
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CFrame = CFrame.new(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.LightEmission = 0.8
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.Lifetime = NumberRange.new(lifetime * 0.6, lifetime)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 2
	emitter.Parent = part
	part.Parent = workspace
	emitter:Emit(count)
	task.delay(lifetime + 0.5, part.Destroy, part)
end

Util.every(0.8, function()
	local look = EVENT_LOOKS[workspace:GetAttribute("Event")]
	if look and look.fireworks then
		local position = Vector3.new(math.random(-140, 140), math.random(55, 85), math.random(-70, 70))
		burst(position, 70, Color3.fromHSV(math.random(), 0.7, 1), 45, 2.2, 1.6)
	end
end)

---------------------------------------------------------------- ЧТО ПРИСЫЛАЕТ СЕРВЕР

-- Удар: персонажем управляет сам игрок, поэтому отлетает он тоже здесь
function World.knock(velocity, seconds)
	local root, humanoid = Util.body(player)
	if not root then
		return
	end
	Audio.play("bad")
	humanoid.PlatformStand = true
	root.AssemblyLinearVelocity = velocity
	root.AssemblyAngularVelocity = Vector3.new(math.random(-8, 8), math.random(-4, 4), math.random(-8, 8))
	task.wait(seconds)
	if humanoid.Parent then
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

function World.hit(position)
	if (position - workspace.CurrentCamera.CFrame.Position).Magnitude < 100 then
		Audio.play("hit")
	end
	burst(position, 25, rgb(255, 255, 255), 18, 1.2, 0.6)
end

-- target — деталь, за которой летит снежок, или просто точка
function World.snowball(from, target, seconds)
	local ball = Instance.new("Part")
	ball.Name = "Snowball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * 1.6
	ball.Color = rgb(255, 255, 255)
	ball.Material = Enum.Material.Snow
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanTouch = false
	ball.CanQuery = false
	ball.CFrame = CFrame.new(from)
	ball.Parent = workspace
	local progress = 0
	while progress < 1 do
		progress = math.min(progress + RunService.RenderStepped:Wait() / seconds, 1)
		local goal = if typeof(target) == "Instance" then (target :: BasePart).Position else target or from
		ball.CFrame = CFrame.new(from:Lerp(goal, progress) + Vector3.new(0, math.sin(progress * math.pi) * 3, 0))
	end
	ball:Destroy()
end

-- Деньги собраны: над плитой всплывает «+$123»
function World.collect(amount, pad)
	Audio.play("money")
	if not pad then
		return
	end
	local text = newSign(pad, 7, 2, 2.5, rgb(130, 255, 140), 100)
	text.Text = "+" .. Util.money(amount)
	local gui = text.Parent
	TweenService:Create(gui, TweenInfo.new(1), { StudsOffsetWorldSpace = Vector3.new(0, 7, 0) }):Play()
	TweenService:Create(text, TweenInfo.new(1), { TextTransparency = 1 }):Play()
	task.delay(1, gui.Destroy, gui)
end

---------------------------------------------------------------- КРАЖА И НЕВИДИМОСТЬ

-- Пока несёшь ёлку, светящаяся дорожка ведёт домой, а чужие кнопки не мешают
local trail
local function updateTrail()
	if trail then
		for _, item in trail do
			item:Destroy()
		end
		trail = nil
	end
	local carrying = player:GetAttribute("Carrying") == true
	ProximityPromptService.Enabled = not carrying
	local root, base = Util.body(player), World.myBase()
	if not carrying or not root or not base then
		return
	end
	local from = Instance.new("Attachment")
	from.Parent = root
	local to = Instance.new("Attachment")
	to.Position = Vector3.new(0, -base.Gate.Size.Y / 2 + 3, 0)
	to.Parent = base.Gate
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Color = ColorSequence.new(rgb(110, 255, 130))
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.25)
	beam.Width0 = 1.2
	beam.Width1 = 1.2
	beam.FaceCamera = true
	beam.Parent = root
	trail = { beam, from, to }
end

-- Себя в шапке-невидимке видно полупрозрачным
local function watchCharacter(character)
	character:GetAttributeChangedSignal("Hidden"):Connect(function()
		if character:GetAttribute("Hidden") then
			for _, item in character:GetDescendants() do
				if item:GetAttribute("Shown") then
					item.Transparency = 0.6
				end
			end
		end
	end)
end

---------------------------------------------------------------- ЗАПУСК

function World.start()
	RunService.RenderStepped:Connect(function(seconds)
		animateTrees(seconds)
		animateSnowmen(seconds)
		moveBelt()
		openMyGate()
		cloud.CFrame = CFrame.new(workspace.CurrentCamera.CFrame.Position + Vector3.new(0, 32, 0))
	end)
	Util.every(0.25, function()
		updateBases()
		updatePads()
	end)

	workspace:GetAttributeChangedSignal("Event"):Connect(showEvent)
	showEvent()
	player:GetAttributeChangedSignal("Carrying"):Connect(updateTrail)
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
end

return World
