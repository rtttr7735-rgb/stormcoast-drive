--[[ Выгрузка мира и интерфейса из симулятора в JSON, чтобы посмотреть на них в браузере. ]]

local serde = require("@lune/serde")
local Instances = require("./instances")
local data = Instances.data

local Export = {}

local function round(n)
	return math.round(n * 1000) / 1000
end

local function rgb(color)
	return { round(color.R), round(color.G), round(color.B) }
end

local function shapeOf(part)
	local class = data(part).class
	if class == "WedgePart" then
		return "wedge"
	elseif class == "CornerWedgePart" then
		return "corner"
	elseif class == "Part" then
		return string.lower(part.Shape.Name)
	end
	return "block"
end

local function textOf(gui)
	local lines = {}
	Instances.eachDescendant(gui, function(child)
		if data(child).class == "TextLabel" and child.Visible and child.Text ~= "" then
			table.insert(lines, { text = child.Text, color = rgb(child.TextColor3) })
		end
	end)
	return lines
end

-- Все видимые детали внутри container и надписи над ними
function Export.world(container)
	local parts, labels, lights = {}, {}, {}
	Instances.eachDescendant(container, function(child)
		local info = data(child).info
		if info.isA.BasePart then
			if child.Transparency < 0.98 then
				local components = table.pack(child.CFrame:GetComponents())
				components.n = nil
				for i, value in components do
					components[i] = round(value)
				end
				table.insert(parts, {
					shape = shapeOf(child),
					size = { round(child.Size.X), round(child.Size.Y), round(child.Size.Z) },
					cframe = components,
					color = rgb(child.Color),
					material = child.Material.Name,
					transparency = round(child.Transparency),
				})
			end
		elseif info.isA.BillboardGui and child.Enabled and child.Parent and data(child.Parent).info.isA.BasePart then
			local lines = textOf(child)
			if #lines > 0 then
				local offset = child.StudsOffsetWorldSpace + child.StudsOffset
				local position = child.Parent.Position + offset
				table.insert(labels, {
					position = { round(position.X), round(position.Y), round(position.Z) },
					size = { child.Size.X.Scale, child.Size.Y.Scale },
					lines = lines,
				})
			end
		elseif info.isA.SurfaceGui and child.Parent and data(child.Parent).info.isA.BasePart then
			local lines = textOf(child)
			if #lines > 0 then
				local face = child.Face.Name
				local components = table.pack(child.Parent.CFrame:GetComponents())
				components.n = nil
				table.insert(labels, {
					surface = face,
					cframe = components,
					partSize = { child.Parent.Size.X, child.Parent.Size.Y, child.Parent.Size.Z },
					lines = lines,
				})
			end
		elseif info.isA.PointLight then
			local position = child.Parent.Position
			table.insert(lights, { position = { position.X, position.Y, position.Z }, color = rgb(child.Color), range = child.Range })
		end
	end)
	return { parts = parts, labels = labels, lights = lights }
end

local function udim2(value)
	return { value.X.Scale, value.X.Offset, value.Y.Scale, value.Y.Offset }
end

-- Элемент интерфейса со всем, что нужно, чтобы нарисовать его в браузере
local function guiNode(item)
	local class = data(item).class
	local isA = data(item).info.isA
	local node = { class = class, name = item.Name, children = {} }
	if isA.GuiObject then
		node.visible = item.Visible
		node.size, node.position = udim2(item.Size), udim2(item.Position)
		node.anchor = { item.AnchorPoint.X, item.AnchorPoint.Y }
		node.color, node.transparency = rgb(item.BackgroundColor3), round(item.BackgroundTransparency)
		node.order, node.z = item.LayoutOrder, item.ZIndex
		node.auto = item.AutomaticSize.Name
		if isA.TextLabel or isA.TextButton then
			node.text, node.textSize, node.scaled = item.Text, item.TextSize, item.TextScaled
			node.textColor, node.textTransparency = rgb(item.TextColor3), item.TextTransparency
			node.font, node.wrapped, node.lineHeight = item.Font.Name, item.TextWrapped, item.LineHeight
			node.alignX, node.alignY = item.TextXAlignment.Name, item.TextYAlignment.Name
		elseif isA.ViewportFrame then
			local camera = item.CurrentCamera
			local position, look = camera.CFrame.Position, camera.CFrame.LookVector
			node.scene = Export.world(item)
			node.scene.camera = { position.X, position.Y, position.Z }
			node.scene.look = { look.X, look.Y, look.Z }
			node.scene.fov = camera.FieldOfView
			node.tint = rgb(item.ImageColor3)
			return node
		end
	elseif class == "UICorner" then
		node.radius = item.CornerRadius.Offset
	elseif class == "UIStroke" then
		node.color, node.thickness, node.border = rgb(item.Color), item.Thickness, item.ApplyStrokeMode.Name == "Border"
	elseif class == "UIScale" then
		node.scale = item.Scale
	elseif class == "UITextSizeConstraint" then
		node.max = item.MaxTextSize
	elseif class == "UIPadding" then
		node.padding = { item.PaddingLeft.Offset, item.PaddingRight.Offset, item.PaddingTop.Offset, item.PaddingBottom.Offset }
	elseif class == "UIListLayout" then
		node.gap, node.alignX = item.Padding.Offset, item.HorizontalAlignment.Name
	elseif class == "UIGridLayout" then
		node.cell, node.gap = udim2(item.CellSize), udim2(item.CellPadding)
	elseif class ~= "ScreenGui" then
		error(`Export.interface не умеет рисовать {class}`)
	end
	for _, child in item:GetChildren() do
		table.insert(node.children, guiNode(child))
	end
	return node
end

-- Весь интерфейс игрока
function Export.interface(player)
	local screens = {}
	for _, gui in player:FindFirstChild("PlayerGui"):GetChildren() do
		if data(gui).class == "ScreenGui" and gui.Enabled then
			table.insert(screens, guiNode(gui))
		end
	end
	return screens
end

function Export.json(value)
	return serde.encode("json", value)
end

return Export
