--[[ Мелкие функции, которые нужны и серверу, и игроку. ]]

local Util = {}

local SUFFIXES = { "K", "M", "B", "T", "Qa", "Qi" }

-- 1234567 → "1.23M". Лишнее отбрасывается, а не округляется вверх: денег никогда не «кажется» больше.
function Util.short(number)
	if number < 1000 then
		if number % 1 == 0 or number >= 100 then
			return tostring(math.floor(number))
		end
		return (string.gsub(string.format("%.1f", math.floor(number * 10) / 10), "%.0$", ""))
	end
	local power = 0
	while number >= 1000 and power < #SUFFIXES do
		number /= 1000
		power += 1
	end
	local digits = if number >= 100 then 0 elseif number >= 10 then 1 else 2
	local scale = 10 ^ digits
	-- 1e-9 прощает ошибку деления: 2300 / 1000 не должно стать 2.29
	local text = string.format(`%.{digits}f`, math.floor(number * scale + 1e-9) / scale)
	if digits > 0 then
		text = string.gsub(text, "%.?0+$", "")
	end
	return text .. SUFFIXES[power]
end

function Util.money(number)
	return "$" .. Util.short(number)
end

-- 65 → "1:05"
function Util.clock(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Util.plural(5, "ёлка", "ёлки", "ёлок") → "5 ёлок"
function Util.plural(count, one, few, many)
	local tens, ones = count % 100, count % 10
	local word = many
	if tens < 11 or tens > 14 then
		if ones == 1 then
			word = one
		elseif ones >= 2 and ones <= 4 then
			word = few
		end
	end
	return `{count} {word}`
end

-- Вызывать callback раз в seconds секунд. Ошибка внутри callback не остановит повторения.
function Util.every(seconds, callback)
	task.spawn(function()
		while true do
			local passed = task.wait(seconds)
			task.spawn(callback, passed)
		end
	end)
end

-- Корень и Humanoid живого игрока; nil, если персонажа сейчас нет
function Util.body(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil
end

-- Случайный ключ таблицы { ключ = вес }: чем больше вес, тем чаще
function Util.pick(weights)
	local total = 0
	for _, weight in weights do
		total += weight
	end
	local roll = math.random() * total
	local last
	for key, weight in weights do
		last = key
		roll -= weight
		if roll < 0 then
			break
		end
	end
	return last
end

---------------------------------------------------------------- ПУТЬ ЁЛКИ
-- Ёлка едет по ломаной линии. Сервер и игрок считают её место одинаково,
-- поэтому у игрока ёлка движется плавно, а по сети почти ничего не передаётся.

function Util.pathLength(points)
	local length = 0
	for i = 2, #points do
		length += (points[i] - points[i - 1]).Magnitude
	end
	return length
end

-- Точка на пути через distance шагов от начала и направление движения
function Util.pathPoint(points, distance)
	local direction = Vector3.zAxis
	for i = 2, #points do
		local offset = points[i] - points[i - 1]
		local length = offset.Magnitude
		if length > 0.001 then
			direction = offset.Unit
			if distance <= length then
				return points[i - 1] + direction * math.max(distance, 0), direction
			end
			distance -= length
		end
	end
	return points[#points], direction
end

-- Путь хранится в атрибутах модели: Point1, Point2, ... и PathStart, PathSpeed
function Util.savePath(model, points, speed, startTime)
	for i, point in points do
		model:SetAttribute("Point" .. i, point)
	end
	model:SetAttribute("PathSpeed", speed)
	model:SetAttribute("PathStart", startTime)
end

function Util.loadPath(model)
	local points = {}
	while true do
		local point = model:GetAttribute("Point" .. #points + 1)
		if not point then
			break
		end
		table.insert(points, point)
	end
	return points, model:GetAttribute("PathSpeed"), model:GetAttribute("PathStart")
end

return Util
