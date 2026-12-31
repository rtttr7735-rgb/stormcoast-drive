--[[
	Интерфейс: деньги, кнопки, окна, сообщения и подсказки новичку.

	Размеры заданы для экрана 1280×720. На телефоне каждая панель уменьшается
	своим UIScale, поэтому числа ниже можно менять, не думая о других экранах.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Audio = require(script.Parent:WaitForChild("Audio"))
local Config = require(ReplicatedStorage:WaitForChild("Config"))
local TreeBuilder = require(ReplicatedStorage:WaitForChild("TreeBuilder"))
local Util = require(ReplicatedStorage:WaitForChild("Util"))
local World = require(script.Parent:WaitForChild("World"))

local Interface = {}

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local toServer = remotes:WaitForChild("ToServer")

local rgb = Color3.fromRGB
local WHITE, DARK, NIGHT = rgb(255, 255, 255), rgb(18, 24, 42), rgb(30, 40, 68)
local GREEN, RED, YELLOW = rgb(70, 200, 95), rgb(235, 70, 75), rgb(255, 220, 80)
local BLUE, PURPLE, ORANGE = rgb(65, 150, 255), rgb(160, 95, 240), rgb(255, 150, 50)
local GREY, SOFT = rgb(100, 112, 140), rgb(190, 203, 230)

local BLACK_FONT, BOLD_FONT = Enum.Font.GothamBlack, Enum.Font.GothamBold

---------------------------------------------------------------- КИРПИЧИКИ

local function make(className, properties, children)
	local item = Instance.new(className)
	for key, value in properties do
		item[key] = value
	end
	for _, child in children or {} do
		child.Parent = item
	end
	return item
end

local function round(radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius) })
end

-- UIScale не меняет толщину обводок, поэтому на телефоне утончаем их сами
local strokeScale = 1

local function stroke(color, thickness, mode)
	local item = make("UIStroke", { Color = color, Thickness = thickness * strokeScale, ApplyStrokeMode = mode })
	item:SetAttribute("FullThickness", thickness)
	return item
end

local function outline(color, thickness)
	return stroke(color, thickness or 3, Enum.ApplyStrokeMode.Border)
end

local function frame(properties, children)
	properties.BorderSizePixel = 0
	properties.BackgroundTransparency = properties.BackgroundTransparency or (if properties.BackgroundColor3 then 0 else 1)
	return make("Frame", properties, children)
end

local function label(properties, children)
	properties.BackgroundTransparency = properties.BackgroundTransparency or 1
	properties.BorderSizePixel = 0
	properties.Font = properties.Font or BOLD_FONT
	properties.TextColor3 = properties.TextColor3 or WHITE
	return make("TextLabel", properties, children)
end

local function button(properties, children, onClick)
	properties.BorderSizePixel = 0
	properties.AutoButtonColor = true
	properties.Font = properties.Font or BLACK_FONT
	properties.TextColor3 = properties.TextColor3 or WHITE
	local item = make("TextButton", properties, children)
	item.Activated:Connect(function()
		Audio.play("click")
		onClick()
	end)
	return item
end

-- Тёмная обводка букв
local function shadow(thickness)
	return stroke(DARK, thickness or 2.5, Enum.ApplyStrokeMode.Contextual)
end

---------------------------------------------------------------- МАСШТАБ

local screen = make("ScreenGui", {
	Name = "Interface",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 5,
})

local side -- панель слева, создаётся ниже
local scaled = {} -- { scale = UIScale, width, height }: панели, которые подстраиваются под экран

local function updateScale()
	local view = workspace.CurrentCamera.ViewportSize
	local common = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.65, 1.3)
	for _, panel in scaled do
		-- большое окно не должно вылезать за край даже на маленьком телефоне
		panel.scale.Scale = math.min(common, (view.X - 16) / panel.width, (view.Y - 60) / panel.height)
	end
	strokeScale = common
	for _, item in screen:GetDescendants() do
		if item:IsA("UIStroke") then
			item.Thickness = item:GetAttribute("FullThickness") * common
		end
	end
	-- на телефоне внизу слева джойстик, поэтому панель прижимаем кверху
	local small = view.Y < 500
	side.AnchorPoint = Vector2.new(0, if small then 0 else 0.5)
	side.Position = if small then UDim2.fromOffset(10, 4) else UDim2.new(0, 14, 0.5, -10)
end

local function autoScale(panel)
	local scale = make("UIScale", { Parent = panel })
	table.insert(scaled, { scale = scale, width = panel.Size.X.Offset, height = math.max(panel.Size.Y.Offset, 1) })
	return scale
end

---------------------------------------------------------------- ДЕНЬГИ И КНОПКИ СЛЕВА

side = frame({ Name = "Side", Size = UDim2.fromOffset(264, 292), Parent = screen })
autoScale(side)

local moneyText = label({
	Name = "Money",
	Position = UDim2.fromOffset(14, 8),
	Size = UDim2.new(1, -28, 0, 40),
	Font = BLACK_FONT,
	Text = "$0",
	TextColor3 = YELLOW,
	TextScaled = true,
	TextXAlignment = Enum.TextXAlignment.Left,
}, { shadow(), make("UITextSizeConstraint", { MaxTextSize = 36 }) })
local incomeText = label({
	Name = "Income",
	Position = UDim2.fromOffset(14, 48),
	Size = UDim2.new(1, -28, 0, 24),
	Text = "",
	TextSize = 18,
	TextColor3 = rgb(140, 255, 150),
	TextXAlignment = Enum.TextXAlignment.Left,
})
frame({
	Name = "MoneyCard",
	Size = UDim2.new(1, 0, 0, 80),
	BackgroundColor3 = NIGHT,
	BackgroundTransparency = 0.1,
	Parent = side,
}, { round(18), outline(YELLOW), moneyText, incomeText })

local function sideButton(column, row, icon, text, color, onClick)
	return button({
		Name = text,
		Position = UDim2.fromOffset(column * 136, 92 + row * 102),
		Size = UDim2.fromOffset(128, 94),
		BackgroundColor3 = color,
		Text = "",
		Parent = side,
	}, {
		round(18),
		outline(color:Lerp(DARK, 0.45)),
		label({ Name = "Icon", Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 48), Text = icon, TextSize = 40 }),
		label({
			Name = "Caption",
			Position = UDim2.new(0, 4, 1, -34),
			Size = UDim2.new(1, -8, 0, 26),
			Font = BLACK_FONT,
			Text = text,
			TextScaled = true,
		}, { make("UITextSizeConstraint", { MaxTextSize = 18 }), shadow() }),
	}, onClick)
end

---------------------------------------------------------------- СВЕРХУ: ЗАМОК И СОБЫТИЕ

local top = frame({
	Name = "Top",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 6),
	Size = UDim2.fromOffset(620, 84),
	Parent = screen,
}, {
	make("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}),
})
autoScale(top)

-- Надпись-таблетка: ширина подстраивается под текст
local function pill(properties)
	properties.AutomaticSize = Enum.AutomaticSize.X
	properties.Font = properties.Font or BLACK_FONT
	properties.BackgroundTransparency = 0.1
	return label(properties, {
		round(20),
		make("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }),
	})
end

local lockPill = pill({
	Name = "Lock", LayoutOrder = 1, Size = UDim2.fromOffset(0, 38), TextSize = 20, BackgroundColor3 = GREEN, Text = "", Visible = false, Parent = top,
})
local eventPill = pill({
	Name = "Event", LayoutOrder = 2, Size = UDim2.fromOffset(0, 34), TextSize = 17, BackgroundColor3 = NIGHT, Text = "", Visible = false, Parent = top,
})

---------------------------------------------------------------- СООБЩЕНИЯ

local toasts = frame({
	Name = "Toasts",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.17, 0),
	Size = UDim2.fromOffset(760, 180),
	Parent = screen,
}, {
	make("UIListLayout", {
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}),
})
autoScale(toasts)

local toastNumber = 0
local shownToasts = {}

function Interface.toast(text, style)
	-- одинаковые сообщения подряд не повторяем
	local newest = shownToasts[#shownToasts]
	if newest and newest.Text == text then
		return
	end
	toastNumber += 1
	local item = pill({
		Name = "Toast",
		LayoutOrder = -toastNumber, -- новые сверху
		Size = UDim2.fromOffset(0, 38),
		TextSize = 19,
		Font = BOLD_FONT,
		BackgroundColor3 = if style == "good" then rgb(35, 130, 65) elseif style == "bad" then rgb(170, 45, 55) else NIGHT,
		Text = text,
		Parent = toasts,
	})
	table.insert(shownToasts, item)
	if #shownToasts > 4 then
		shownToasts[1]:Destroy()
		table.remove(shownToasts, 1)
	end
	task.delay(4, function()
		local at = table.find(shownToasts, item)
		if at then
			table.remove(shownToasts, at)
			local fade = TweenService:Create(item, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
			fade.Completed:Connect(function()
				item:Destroy()
			end)
			fade:Play()
		end
	end)
end

-- Крупное объявление посреди экрана
local announcement

function Interface.announce(title, about, color)
	if announcement then
		announcement:Destroy()
	end
	local panel = frame({
		Name = "Announcement",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(980, 110),
		Parent = screen,
	}, {
		label({ Name = "Title", Size = UDim2.new(1, 0, 0, 64), Font = BLACK_FONT, Text = title, TextColor3 = color, TextScaled = true }, {
			make("UITextSizeConstraint", { MaxTextSize = 54 }),
			shadow(4),
		}),
		label({ Name = "About", Position = UDim2.fromOffset(0, 68), Size = UDim2.new(1, 0, 0, 34), Font = BLACK_FONT, Text = about, TextScaled = true }, {
			make("UITextSizeConstraint", { MaxTextSize = 26 }),
			shadow(),
		}),
	})
	announcement = panel
	local scale = make("UIScale", { Scale = 0.2, Parent = panel })
	local view = workspace.CurrentCamera.ViewportSize
	local full = math.clamp(math.min(view.X / 1280, view.Y / 720), 0.45, 1.3)
	TweenService:Create(scale, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = full }):Play()
	task.delay(4, function()
		if announcement == panel then
			announcement = nil
		end
		panel:Destroy()
	end)
end

-- Красная тревога: у тебя крадут ёлку
local flash = make("ScreenGui", { Name = "Flash", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 4 })
local flashFrame = frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = RED, BackgroundTransparency = 1, Parent = flash })

function Interface.alarm(thiefName, treeName)
	Audio.play("alarm")
	Interface.announce("🚨 У ТЕБЯ КРАДУТ ЁЛКУ!", `{thiefName} уносит: {treeName}. Догони и ударь!`, RED)
	flashFrame.BackgroundTransparency = 0.5
	TweenService:Create(flashFrame, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
end

---------------------------------------------------------------- ОКНА

local windows = {}
local openWindow = nil

local function closeWindow()
	if openWindow then
		openWindow.panel.Visible = false
		openWindow = nil
	end
end

local function toggleWindow(name)
	local window = windows[name]
	local wasOpen = openWindow == window
	closeWindow()
	if not wasOpen then
		openWindow = window
		window.refresh()
		window.panel.Visible = true
		-- окно «выпрыгивает»
		updateScale()
		local full = window.scale.Scale
		window.scale.Scale = full * 0.8
		TweenService:Create(window.scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = full }):Play()
	end
end

-- Возвращает место под содержимое окна
local function newWindow(name, title, color, width, height)
	local body = frame({ Name = "Body", Position = UDim2.fromOffset(16, 72), Size = UDim2.new(1, -32, 1, -88) })
	local panel = frame({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(width, height),
		BackgroundColor3 = NIGHT,
		Visible = false,
		ZIndex = 10,
		Parent = screen,
	}, {
		round(22),
		outline(color, 4),
		frame({ Name = "Header", Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = color }, {
			round(22),
			-- закрываем нижние скругления шапки
			frame({ Name = "Edge", Position = UDim2.new(0, 0, 1, -22), Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = color }),
		}),
		label({
			Name = "Title",
			Position = UDim2.fromOffset(20, 0),
			Size = UDim2.new(1, -90, 0, 60),
			ZIndex = 2,
			Font = BLACK_FONT,
			Text = title,
			TextSize = 28,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, { shadow() }),
		button({
			Name = "Close",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -8, 0, 8),
			Size = UDim2.fromOffset(44, 44),
			ZIndex = 2,
			BackgroundColor3 = RED,
			Text = "X",
			TextSize = 24,
		}, { round(14) }, closeWindow),
		body,
	})
	windows[name] = { panel = panel, scale = autoScale(panel), refresh = function() end }
	return body
end

-- Прокручиваемый список внутри окна
local function scroller(parent, layout)
	return make("ScrollingFrame", {
		Name = "List",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = SOFT,
		Parent = parent,
	}, { layout, make("UIPadding", { PaddingRight = UDim.new(0, 12), PaddingLeft = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 6) }) })
end

local function setOf(attribute)
	local set, count = {}, 0
	for id in string.gmatch(player:GetAttribute(attribute) or "", "[^,]+") do
		set[id] = true
		count += 1
	end
	return set, count
end

local function money()
	return player:GetAttribute("Money") or 0
end

---------------------------------------------------------------- МАГАЗИН

local function buildShop()
	local body = newWindow("shop", "🛒 МАГАЗИН", GREEN, 700, 450)
	local list = scroller(body, make("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }))
	local rows = {}
	for _, gear in Config.Gear do
		if gear.price == 0 then
			continue
		end
		local buy = button({
			Name = "Buy",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -12, 0.5, 0),
			Size = UDim2.fromOffset(136, 54),
			TextSize = 20,
			Text = "",
			BackgroundColor3 = GREEN,
		}, { round(14) }, function()
			toServer:FireServer("buyGear", gear.id)
		end)
		frame({
			Name = gear.id,
			LayoutOrder = gear.order,
			Size = UDim2.new(1, 0, 0, 88),
			BackgroundColor3 = rgb(44, 57, 94),
			Parent = list,
		}, {
			round(16),
			label({ Name = "Icon", Position = UDim2.fromOffset(8, 0), Size = UDim2.new(0, 72, 1, 0), Text = gear.icon, TextSize = 46 }),
			label({
				Name = "Title",
				Position = UDim2.fromOffset(90, 10),
				Size = UDim2.new(1, -250, 0, 24),
				Font = BLACK_FONT,
				Text = gear.name,
				TextSize = 20,
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			label({
				Name = "About",
				Position = UDim2.fromOffset(90, 36),
				Size = UDim2.new(1, -250, 0, 44),
				Text = gear.about,
				TextSize = 17,
				TextColor3 = SOFT,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
			}),
			buy,
		})
		rows[gear.id] = buy
	end

	windows.shop.refresh = function()
		local owned = setOf("Gear")
		for id, buy in rows do
			local gear = Config.GearById[id]
			if owned[id] then
				buy.Text = "Куплено"
				buy.BackgroundColor3 = BLUE
			else
				buy.Text = Util.money(gear.price)
				buy.BackgroundColor3 = if money() >= gear.price then GREEN else GREY
			end
		end
	end
end

---------------------------------------------------------------- ПЕРЕРОЖДЕНИЕ

-- Сколько ёлок нужной редкости (или реже) стоит на базе
local function countTrees(rarityId)
	local need, count = Config.RarityById[rarityId].order, 0
	for _, model in World.myTrees("Slot") do
		local tree = Config.TreeById[model:GetAttribute("TreeId")]
		if Config.RarityById[tree.rarity].order >= need then
			count += 1
		end
	end
	return count
end

local function rebirthStep()
	return Config.Rebirths[(player:GetAttribute("Rebirths") or 0) + 1]
end

local function canRebirth()
	local step = rebirthStep()
	return step ~= nil and money() >= step.cost and countTrees(step.need.rarity) >= step.need.count
end

-- Полоска «сколько уже есть из того, что нужно»
local function progressBar(name, y)
	local fill = frame({ Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = GREEN }, { round(12) })
	local text = label({ Name = "Text", Size = UDim2.fromScale(1, 1), ZIndex = 2, Font = BLACK_FONT, Text = "", TextSize = 18 }, { shadow() })
	local bar = frame({ Name = name, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = DARK }, { round(12), fill, text })
	return bar, function(have, need, caption)
		fill.Size = UDim2.fromScale(math.clamp(have / need, 0, 1), 1)
		fill.BackgroundColor3 = if have >= need then GREEN else ORANGE
		text.Text = caption
	end
end

local function buildRebirth()
	local body = newWindow("rebirth", "⭐ ПЕРЕРОЖДЕНИЕ", PURPLE, 620, 450)
	local heading = label({ Name = "Heading", Size = UDim2.new(1, 0, 0, 30), Font = BLACK_FONT, Text = "", TextSize = 22 })
	local moneyBar, setMoney = progressBar("MoneyBar", 36)
	local treeBar, setTrees = progressBar("TreeBar", 82)
	local rewards = label({
		Name = "Rewards",
		Position = UDim2.fromOffset(0, 130),
		Size = UDim2.new(1, 0, 0, 108),
		Text = "",
		TextSize = 19,
		LineHeight = 1.25,
		TextColor3 = rgb(170, 255, 180),
	})
	local warning = label({
		Name = "Warning",
		Position = UDim2.fromOffset(0, 242),
		Size = UDim2.new(1, 0, 0, 40),
		Text = "Деньги и ёлки сбросятся. Предметы и коллекция останутся.",
		TextSize = 17,
		TextWrapped = true,
		TextColor3 = rgb(255, 170, 170),
	})
	local go = button({
		Name = "Go",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(340, 68),
		TextSize = 24,
		Text = "ПЕРЕРОДИТЬСЯ",
		BackgroundColor3 = PURPLE,
	}, { round(18) }, function()
		toServer:FireServer("rebirth")
	end)
	for _, item in { heading, moneyBar, treeBar, rewards, warning, go } do
		item.Parent = body
	end

	windows.rebirth.refresh = function()
		local level = player:GetAttribute("Rebirths") or 0
		local step = rebirthStep()
		for _, item in { moneyBar, treeBar, warning, go } do
			item.Visible = step ~= nil
		end
		if not step then
			heading.Text = `Перерождений: {level}. Это максимум!`
			rewards.Text = `Твой доход умножается на {Config.rebirthMult(level)}.\nТы — легенда этого леса!`
			return
		end
		heading.Text = `Перерождение {level + 1}`
		setMoney(money(), step.cost, `{Util.money(money())} / {Util.money(step.cost)}`)
		local rarity = Config.RarityById[step.need.rarity]
		local have = countTrees(step.need.rarity)
		setTrees(have, step.need.count, `{rarity.name} ёлка на базе: {have} / {step.need.count}`)
		rewards.Text = table.concat({
			`📈 Доход ×{Config.rebirthMult(level)} → ×{step.mult}`,
			`🎄 Мест для ёлок: {Config.slotsFor(level)} → {Config.slotsFor(level + 1)}`,
			`🔒 База закрывается на {Config.lockTimeFor(level + 1)} секунд`,
			`💵 На старте сразу {Util.money(step.money)}`,
		}, "\n")
		go.BackgroundColor3 = if canRebirth() then PURPLE else GREY
	end
end

function Interface.rebirth(level)
	closeWindow()
	Audio.play("good")
	Interface.announce(`⭐ ПЕРЕРОЖДЕНИЕ {level}!`, `Доход теперь ×{Config.rebirthMult(level)}`, rgb(255, 215, 90))
end

---------------------------------------------------------------- КОЛЛЕКЦИЯ

-- Ёлка в маленьком окошке
local function treePicture(treeId)
	local view = make("ViewportFrame", {
		Name = "Picture",
		Position = UDim2.fromOffset(6, 4),
		Size = UDim2.new(1, -12, 1, -48),
		BackgroundTransparency = 1,
		Ambient = rgb(190, 190, 200),
		LightColor = rgb(255, 250, 240),
		LightDirection = Vector3.new(-1, -2, 2),
	})
	local model = TreeBuilder.new(treeId)
	local height = model:GetAttribute("Height")
	model:PivotTo(CFrame.new())
	model.Parent = view
	local camera = make("Camera", {
		FieldOfView = 40,
		CFrame = CFrame.lookAt(Vector3.new(height * 0.5, height * 0.75, -height * 1.75), Vector3.new(0, height * 0.52, 0)),
		Parent = view,
	})
	view.CurrentCamera = camera
	return view
end

local function buildCollection()
	local body = newWindow("collection", "📖 КОЛЛЕКЦИЯ", ORANGE, 820, 450)
	local summary = label({ Name = "Summary", Size = UDim2.new(1, 0, 0, 28), Text = "", TextSize = 18, TextColor3 = SOFT })
	summary.Parent = body
	local holder = frame({ Name = "Holder", Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 1, -36), Parent = body })
	local list = scroller(holder, make("UIGridLayout", {
		CellSize = UDim2.fromOffset(145, 160),
		CellPadding = UDim2.fromOffset(9, 9),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}))
	local cards = {}

	-- картинки строятся при первом открытии, чтобы вход в игру был быстрым
	local function buildCards()
		for _, tree in Config.Trees do
			local rarity = Config.RarityById[tree.rarity]
			local picture = treePicture(tree.id)
			local title = label({
				Name = "Title",
				Position = UDim2.new(0, 4, 1, -46),
				Size = UDim2.new(1, -8, 0, 22),
				Font = BLACK_FONT,
				Text = "",
				TextScaled = true,
			}, { make("UITextSizeConstraint", { MaxTextSize = 17 }) })
			frame({ Name = tree.id, LayoutOrder = tree.order, BackgroundColor3 = rgb(44, 57, 94), Parent = list }, {
				round(14),
				outline(rarity.color, 2),
				picture,
				title,
				label({
					Name = "Income",
					Position = UDim2.new(0, 4, 1, -25),
					Size = UDim2.new(1, -8, 0, 20),
					Text = `{Util.money(tree.income)}/с`,
					TextSize = 17,
					TextColor3 = rarity.color,
				}),
			})
			cards[tree.id] = { picture = picture, title = title }
		end
	end

	windows.collection.refresh = function()
		if not next(cards) then
			buildCards()
		end
		local found, count = setOf("Index")
		summary.Text = `Собрано {count} из {#Config.Trees}. Бонус к доходу: +{math.floor(count * Config.IndexBonus * 100 + 0.5)}%`
		for id, card in cards do
			card.title.Text = if found[id] then Config.TreeById[id].name else "???"
			card.picture.ImageColor3 = if found[id] then WHITE else rgb(12, 14, 24)
		end
	end
end

---------------------------------------------------------------- ПОМОЩЬ

local RULES = {
	"🎄 Купи ёлку на ленте: подойди и зажми кнопку. Она сама прискачет на базу.",
	"💵 Ёлки зарабатывают деньги. Наступай на зелёные плиты, чтобы их забрать.",
	"😈 Воруй у соседей: зажми кнопку у чужой ёлки и беги на свою базу.",
	"🍭 Ударь вора — он уронит ёлку, и она вернётся к тебе.",
	"🔒 Синяя плита у ворот закрывает базу. Закрой её, прежде чем уходить!",
	"⭐ Накопил много — переродись: доход вырастет навсегда.",
}

local function buildHelp()
	local body = newWindow("help", "❓ КАК ИГРАТЬ", BLUE, 720, 450)
	make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = body })
	for i, rule in RULES do
		label({
			Name = "Rule" .. i,
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 52),
			BackgroundColor3 = rgb(44, 57, 94),
			BackgroundTransparency = 0,
			Text = rule,
			TextSize = 17,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = body,
		}, { round(14), make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }) })
	end
end

---------------------------------------------------------------- ПОКА ТЕБЯ НЕ БЫЛО

local offlineText

local function buildOffline()
	local body = newWindow("offline", "🌙 С ВОЗВРАЩЕНИЕМ!", GREEN, 480, 280)
	offlineText = label({ Name = "Amount", Size = UDim2.new(1, 0, 0, 108), Text = "", TextSize = 20, TextWrapped = true, Parent = body })
	button({
		Name = "Ok",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1),
		Size = UDim2.fromOffset(220, 60),
		BackgroundColor3 = GREEN,
		Text = "ОТЛИЧНО!",
		TextSize = 22,
		Parent = body,
	}, { round(16) }, closeWindow)
end

function Interface.offline(amount)
	offlineText.Text = `Пока тебя не было, ёлки заработали {Util.money(amount)}. Они уже у тебя!`
	if openWindow ~= windows.offline then
		toggleWindow("offline")
	end
end

---------------------------------------------------------------- ПОДСКАЗКИ НОВИЧКУ

local hint = pill({
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -92),
	Size = UDim2.fromOffset(0, 44),
	TextSize = 20,
	TextColor3 = DARK,
	BackgroundColor3 = YELLOW,
	Text = "",
	Visible = false,
	Parent = screen,
})
outline(DARK, 3).Parent = hint
autoScale(hint)

local everCollected, everLocked = false, false

function Interface.collected()
	everCollected = true
end

-- Что зажимать у ёлки. На русской раскладке это не E, а У: так же написано и на самой кнопке.
local function promptKey()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "кнопку"
	end
	local key = UserInputService:GetStringForKeyCode(Enum.KeyCode.E)
	return if key ~= "" then key else "E"
end

local function hintText()
	local key = promptKey()
	if not player:GetAttribute("Loaded") then
		return "Загружаю твою базу…"
	elseif player:GetAttribute("Carrying") then
		return "😈 Беги домой по зелёной дорожке!"
	elseif #World.myTrees("Carried") > 0 then
		return "🍭 Возьми леденец, догони вора и ударь!"
	elseif (player:GetAttribute("Rebirths") or 0) > 0 or (player:GetAttribute("Steals") or 0) > 0 then
		return nil -- уже не новичок
	end
	local trees = #World.myTrees("Slot")
	if trees == 0 and #World.myTrees("Walk") > 0 then
		return "🎄 Ёлка скачет к тебе. Встречай её на базе!"
	elseif trees == 0 then
		return `🎄 Выйди к ленте, подойди к ёлке и зажми {key}`
	elseif not everCollected then
		return "💵 Наступи на зелёную плиту у своей ёлки"
	elseif trees < 3 then
		return "🎄 Купи ещё ёлок, чтобы денег стало больше"
	elseif not everLocked then
		return "🔒 Наступи на синюю плиту, чтобы закрыть базу"
	end
	return `😈 Загляни к снеговикам: зажми {key} у чужой ёлки и беги домой`
end

---------------------------------------------------------------- ОБНОВЛЕНИЕ

local shownMoney = 0

local function updateMoney()
	-- число не прыгает, а быстро докручивается до нового
	local goal = money()
	if math.abs(goal - shownMoney) < 1 then
		shownMoney = goal
	else
		shownMoney += (goal - shownMoney) * 0.35
	end
	moneyText.Text = Util.money(math.floor(shownMoney))
end

local function updateIncome()
	local income = 0
	for _, model in World.myTrees("Slot") do
		income += Config.incomeOf(model:GetAttribute("TreeId"), model:GetAttribute("Mutation"))
	end
	local multiplier = player:GetAttribute("Multiplier") or 1
	-- 1.030000001 → 1.03
	local short = string.gsub(string.format("%.2f", multiplier), "%.?0+$", "")
	incomeText.Text = `+{Util.money(income * multiplier)}/с   ×{short}`
end

local wasLocked = false

local function updateTop()
	local base = World.myBase()
	local left = World.myLockLeft()
	lockPill.Visible = base ~= nil and player:GetAttribute("Loaded") == true
	if left > 0 then
		-- первый замок сервер вешает сам, поэтому считаем только тот, что закрыл игрок
		if not wasLocked and everCollected then
			everLocked = true
		end
		lockPill.Text = `🔒 База закрыта: {Util.clock(left)}`
		lockPill.BackgroundColor3 = rgb(35, 130, 65)
	else
		lockPill.Text = "🔓 База открыта!"
		lockPill.BackgroundColor3 = RED
	end
	wasLocked = left > 0

	local event = Config.EventById[workspace:GetAttribute("Event")]
	eventPill.Visible = event ~= nil
	if event then
		local ends = (workspace:GetAttribute("EventEnds") or 0) - workspace:GetServerTimeNow()
		eventPill.Text = `{event.name} {Util.clock(ends)} · {event.about}`
		eventPill.TextColor3 = event.color
	end
end

function Interface.start()
	sideButton(0, 0, "🛒", "Магазин", GREEN, function()
		toggleWindow("shop")
	end)
	local rebirthButton = sideButton(1, 0, "⭐", "Перерождение", PURPLE, function()
		toggleWindow("rebirth")
	end)
	sideButton(0, 1, "📖", "Коллекция", ORANGE, function()
		toggleWindow("collection")
	end)
	sideButton(1, 1, "❓", "Помощь", BLUE, function()
		toggleWindow("help")
	end)
	-- красный значок: перерождение уже доступно
	local badge = label({
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -8, 0, 8),
		Size = UDim2.fromOffset(32, 32),
		ZIndex = 3,
		BackgroundColor3 = RED,
		BackgroundTransparency = 0,
		Font = BLACK_FONT,
		Text = "!",
		TextSize = 22,
		Visible = false,
		Parent = rebirthButton,
	}, { round(16) })

	buildShop()
	buildRebirth()
	buildCollection()
	buildHelp()
	buildOffline()

	updateScale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	screen.Parent = player:WaitForChild("PlayerGui")
	flash.Parent = player.PlayerGui

	Util.every(0.05, updateMoney)
	Util.every(0.3, function()
		updateIncome()
		updateTop()
		badge.Visible = canRebirth()
		if openWindow then
			openWindow.refresh()
		end
		local text = if openWindow then nil else hintText()
		hint.Visible = text ~= nil
		hint.Text = text or ""
	end)
end

return Interface
