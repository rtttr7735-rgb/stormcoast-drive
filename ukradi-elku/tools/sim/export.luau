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

function Export.json(value)
	return serde.encode("json", value)
end

return Export
