--[[
	Мини-копия дерева объектов Roblox для проверки игры без Studio.

	Свойства, их типы и значения по умолчанию берутся из базы Roblox, которая
	встроена в Lune, поэтому опечатка в имени свойства или неверный тип значения
	роняет тест так же, как уронили бы скрипт в самой игре.
]]

local roblox = require("@lune/roblox")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local database = roblox.getReflectionDatabase()

local Instances = {}

-- Заполняет engine.luau: отложенный запуск обработчиков, учёт ошибок
Instances.fireHandler = nil :: any

---------------------------------------------------------------- СИГНАЛЫ

local Signal = {}
Signal.__index = Signal
Signal.__tostring = function(self)
	return "Signal " .. self.name
end

function Signal.new(name)
	return setmetatable({ name = name, handlers = {}, isSignal = true }, Signal)
end

function Signal:Connect(callback)
	assert(type(callback) == "function", "Connect ждёт функцию")
	local connection
	connection = { Connected = true, callback = callback, context = Instances.currentContext(), isConnection = true }
	function connection.Disconnect()
		connection.Connected = false
		local at = table.find(self.handlers, connection)
		if at then
			table.remove(self.handlers, at)
		end
	end
	table.insert(self.handlers, connection)
	return connection
end

function Signal:Once(callback)
	local connection
	connection = self:Connect(function(...)
		connection.Disconnect()
		callback(...)
	end)
	return connection
end

function Signal:Wait()
	return Instances.waitForSignal(self)
end

function Signal:Fire(...)
	for _, connection in table.clone(self.handlers) do
		if connection.Connected then
			Instances.fireHandler(connection, ...)
		end
	end
end

-- Сработать только в одном контексте (например, OnClientEvent у одного игрока)
function Signal:FireIn(context, ...)
	for _, connection in table.clone(self.handlers) do
		if connection.Connected and connection.context == context then
			Instances.fireHandler(connection, ...)
		end
	end
end

Instances.Signal = Signal

---------------------------------------------------------------- КЛАССЫ

local classCache = {}

-- Чего нет в базе Lune
local MISSING_DEFAULTS = {
	AutomaticSize = roblox.Enum.AutomaticSize.None,
	CornerRadius = roblox.UDim.new(0, 8),
	Face = roblox.Enum.NormalId.Front,
	HorizontalAlignment = roblox.Enum.HorizontalAlignment.Left,
	Material = roblox.Enum.Material.Plastic,
}

local function classInfo(className)
	local cached = classCache[className]
	if cached then
		return cached
	end
	local class = database:GetClass(className)
	if not class then
		error(`Нет такого класса: {className}`, 0)
	end
	local info = { name = className, chain = {}, isA = {}, properties = {}, defaults = class.DefaultProperties, tags = {} }
	local current = class
	while current do
		table.insert(info.chain, current.Name)
		info.isA[current.Name] = true
		for name, property in current.Properties do
			if not info.properties[name] then
				info.properties[name] = { type = property.Datatype, access = property.Scriptability }
			end
		end
		current = if current.Superclass then database:GetClass(current.Superclass) else nil
	end
	for _, tag in class.Tags do
		info.tags[tostring(tag)] = true
	end
	classCache[className] = info
	return info
end
Instances.classInfo = classInfo

-- methods[класс][имя], getters[класс][имя], setters[класс][имя], events[класс][имя]
local methods, getters, setters, events = {}, {}, {}, {}

local function lookup(registry, info, key)
	for _, className in info.chain do
		local group = registry[className]
		if group and group[key] ~= nil then
			return group[key]
		end
	end
	return nil
end

local function register(registry, className, entries)
	registry[className] = registry[className] or {}
	for key, value in entries do
		registry[className][key] = value
	end
end

function Instances.methods(className, entries)
	register(methods, className, entries)
end
function Instances.getters(className, entries)
	register(getters, className, entries)
end
function Instances.setters(className, entries)
	register(setters, className, entries)
end
function Instances.events(className, names)
	local entries = {}
	for _, name in names do
		entries[name] = true
	end
	register(events, className, entries)
end

---------------------------------------------------------------- ТИПЫ ЗНАЧЕНИЙ

local function isInstance(value)
	return type(value) == "table" and rawget(value, "_d") ~= nil
end
Instances.isInstance = isInstance

local NUMBERS = { Float32 = true, Float64 = true, Int32 = true, Int64 = true }

local function finite(n)
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function checkType(datatype, value, where)
	local kind = typeof(value)
	if datatype == "Bool" then
		assert(kind == "boolean", `{where}: нужен boolean, пришёл {kind}`)
	elseif NUMBERS[datatype] then
		assert(kind == "number", `{where}: нужно число, пришёл {kind}`)
		assert(value == value, `{where}: пришёл NaN`)
	elseif datatype == "String" or datatype == "ContentId" then
		-- движок сам превращает числа в строки, но не nil и не boolean
		assert(kind == "string" or kind == "number", `{where}: нужна строка, пришёл {kind}`)
		return tostring(value)
	elseif datatype == "Ref" then
		assert(value == nil or isInstance(value), `{where}: нужен объект или nil, пришёл {kind}`)
	elseif string.sub(datatype, 1, 5) == "Enum." then
		assert(kind == "EnumItem", `{where}: нужен {datatype}, пришёл {kind} ({value})`)
		local ok = string.find(tostring(value), datatype .. ".", 1, true) == 1
		assert(ok, `{where}: нужен {datatype}, пришёл {value}`)
	elseif datatype == "Color3uint8" or datatype == "Color3" then
		assert(kind == "Color3", `{where}: нужен Color3, пришёл {kind}`)
	elseif datatype == "CFrame" then
		assert(kind == "CFrame", `{where}: нужен CFrame, пришёл {kind}`)
		assert(finite(value.X) and finite(value.Y) and finite(value.Z), `{where}: CFrame с NaN`)
		assert(finite(value.LookVector.X) and finite(value.LookVector.Y), `{where}: поворот CFrame с NaN`)
	elseif datatype == "Vector3" then
		assert(kind == "Vector3", `{where}: нужен Vector3, пришёл {kind}`)
		assert(finite(value.X) and finite(value.Y) and finite(value.Z), `{where}: Vector3 с NaN`)
	elseif datatype == "OptionalCFrame" or datatype == "Content" or datatype == "BinaryString" then
		return value
	else
		assert(kind == datatype, `{where}: нужен {datatype}, пришёл {kind}`)
	end
	return value
end

---------------------------------------------------------------- ОБЪЕКТ

local InstanceMeta = {}
local newInstance

local function data(instance)
	local d = rawget(instance, "_d")
	assert(d, "это не объект Roblox")
	return d
end
Instances.data = data

local function getSignal(d, name)
	local signal = d.signals[name]
	if not signal then
		signal = Signal.new(name)
		d.signals[name] = signal
	end
	return signal
end
Instances.getSignal = getSignal

local function fire(instance, name, ...)
	local signal = data(instance).signals[name]
	if signal then
		signal:Fire(...)
	end
end
Instances.fire = fire

local function fullName(instance)
	local names = {}
	local current = instance
	while current and data(current).class ~= "DataModel" do
		table.insert(names, 1, data(current).name)
		current = data(current).parent
	end
	return table.concat(names, ".")
end

local function findChild(d, name)
	for _, child in d.children do
		if data(child).name == name then
			return child
		end
	end
	return nil
end

local function changed(instance, key)
	local d = data(instance)
	local specific = d.signals["prop:" .. key]
	if specific then
		specific:Fire()
	end
	fire(instance, "Changed", key)
end
Instances.changed = changed

local ROOT_FLAG = {}

local function isDescendantOf(instance, ancestor)
	local current = data(instance).parent
	while current do
		if current == ancestor then
			return true
		end
		current = data(current).parent
	end
	return false
end
Instances.isDescendantOf = isDescendantOf

local function eachDescendant(instance, callback)
	for _, child in table.clone(data(instance).children) do
		callback(child)
		eachDescendant(child, callback)
	end
end
Instances.eachDescendant = eachDescendant

-- Находится ли объект в самой игре (а не «в воздухе»)
local function inGame(instance)
	local current = instance
	while current do
		if data(current).class == "DataModel" then
			return true
		end
		current = data(current).parent
	end
	return false
end
Instances.inGame = inGame

local enterHooks, leaveHooks = {}, {}
function Instances.onEnterGame(callback)
	table.insert(enterHooks, callback)
end
function Instances.onLeaveGame(callback)
	table.insert(leaveHooks, callback)
end

local function setParent(instance, parent)
	local d = data(instance)
	if d.parent == parent then
		return
	end
	if d.destroyed then
		error(`The Parent property of {d.name} is locked, current parent: NULL, new parent {if parent then data(parent).name else "NULL"}`, 0)
	end
	assert(parent == nil or isInstance(parent), "Parent должен быть объектом или nil")
	if parent and (parent == instance or isDescendantOf(parent, instance)) then
		error(`Attempt to set parent of {fullName(instance)} to {fullName(parent)} would result in circular reference`, 0)
	end
	local oldParent = d.parent
	local wasInGame = inGame(instance)

	if oldParent then
		local ancestor = oldParent
		while ancestor do
			local removing = data(ancestor).signals.DescendantRemoving
			if removing then
				removing:Fire(instance)
				eachDescendant(instance, function(child)
					removing:Fire(child)
				end)
			end
			ancestor = data(ancestor).parent
		end
		local siblings = data(oldParent).children
		table.remove(siblings, table.find(siblings, instance))
	end

	d.parent = parent
	if parent then
		table.insert(data(parent).children, instance)
	end
	local nowInGame = parent ~= nil and inGame(parent)

	if oldParent then
		fire(oldParent, "ChildRemoved", instance)
	end
	if wasInGame and not nowInGame then
		for _, hook in leaveHooks do
			hook(instance)
			eachDescendant(instance, hook)
		end
	end
	if parent then
		fire(parent, "ChildAdded", instance)
		local ancestor = parent
		while ancestor do
			local added = data(ancestor).signals.DescendantAdded
			if added then
				added:Fire(instance)
				eachDescendant(instance, function(child)
					added:Fire(child)
				end)
			end
			ancestor = data(ancestor).parent
		end
	end
	if nowInGame and not wasInGame then
		for _, hook in enterHooks do
			hook(instance)
			eachDescendant(instance, hook)
		end
	end
	changed(instance, "Parent")
	fire(instance, "AncestryChanged", instance, parent)
	eachDescendant(instance, function(child)
		fire(child, "AncestryChanged", instance, parent)
	end)
end
Instances.setParent = setParent

InstanceMeta.__index = function(self, key)
	local d = rawget(self, "_d")
	if key == "Parent" then
		return d.parent
	elseif key == "Name" then
		return d.name
	elseif key == "ClassName" then
		return d.class
	end
	local info = d.info
	local method = lookup(methods, info, key)
	if method then
		return method
	end
	local getter = lookup(getters, info, key)
	if getter then
		return getter(self, d)
	end
	if lookup(events, info, key) then
		return getSignal(d, key)
	end
	local property = info.properties[key]
	if property then
		local value = d.props[key]
		if value == nil and property.type ~= "Ref" then
			value = info.defaults[key]
			if value == nil then
				value = MISSING_DEFAULTS[key]
			end
			if value == nil then
				error(`Симулятор не знает значение по умолчанию для {d.class}.{key}`, 2)
			end
		end
		return value
	end
	local child = findChild(d, key)
	if child then
		return child
	end
	error(`{key} is not a valid member of {d.class} "{fullName(self)}"`, 2)
end

InstanceMeta.__newindex = function(self, key, value)
	local d = rawget(self, "_d")
	if key == "Parent" then
		setParent(self, value)
		return
	elseif key == "Name" then
		assert(type(value) == "string", "Name должен быть строкой")
		if d.name ~= value then
			d.name = value
			changed(self, "Name")
		end
		return
	end
	local info = d.info
	local property = info.properties[key]
	local setter = lookup(setters, info, key)
	if not property and not setter then
		error(`{key} is not a valid member of {d.class} "{fullName(self)}"`, 2)
	end
	if property then
		if property.access ~= "ReadWrite" and property.access ~= "Custom" and not setter then
			error(`Unable to assign property {key}. Property is read only ({d.class})`, 2)
		end
		local ok, result = pcall(checkType, property.type, value, `{d.class}.{key}`)
		if not ok then
			error(result, 2)
		end
		value = result
	end
	if setter then
		setter(self, value, d)
		return
	end
	if d.props[key] ~= value then
		d.props[key] = value
		changed(self, key)
	end
end

InstanceMeta.__tostring = function(self)
	return rawget(self, "_d").name
end

function newInstance(className)
	local info = classInfo(className)
	local instance = {
		_d = {
			class = className,
			info = info,
			name = className,
			parent = nil,
			children = {},
			props = {},
			attributes = {},
			tags = {},
			signals = {},
			destroyed = false,
		},
	}
	return setmetatable(instance, InstanceMeta)
end
Instances.create = newInstance

-- Instance.new из скриптов: служебные классы создавать нельзя
function Instances.new(className, parent)
	assert(type(className) == "string", "Instance.new ждёт имя класса")
	local info = classInfo(className)
	if info.tags.NotCreatable or info.tags.Service then
		error(`Unable to create an Instance of type "{className}"`, 2)
	end
	local instance = newInstance(className)
	if parent then
		setParent(instance, parent)
	end
	return instance
end

---------------------------------------------------------------- МЕТОДЫ INSTANCE

local ATTRIBUTE_TYPES = {
	string = true, boolean = true, number = true, UDim = true, UDim2 = true, BrickColor = true, Color3 = true,
	Vector2 = true, Vector3 = true, CFrame = true, NumberSequence = true, ColorSequence = true, NumberRange = true,
	Rect = true, Font = true,
}

local function destroy(instance)
	local d = data(instance)
	if d.destroyed then
		return
	end
	fire(instance, "Destroying")
	setParent(instance, nil)
	d.destroyed = true
	for _, child in table.clone(d.children) do
		destroy(child)
	end
	for _, signal in d.signals do
		for _, connection in table.clone(signal.handlers) do
			connection.Connected = false
		end
		signal.handlers = {}
	end
end
Instances.destroy = destroy

local function clone(instance)
	local map = {}
	local function copy(source)
		local s = data(source)
		if s.props.Archivable == false then
			return nil
		end
		local result = newInstance(s.class)
		local r = data(result)
		r.name = s.name
		r.props = table.clone(s.props)
		r.attributes = table.clone(s.attributes)
		r.tags = table.clone(s.tags)
		map[source] = result
		for _, child in s.children do
			local childCopy = copy(child)
			if childCopy then
				data(childCopy).parent = result
				table.insert(r.children, childCopy)
			end
		end
		return result
	end
	local result = copy(instance)
	for _, copied in map do
		local r = data(copied)
		for key, value in r.props do
			if isInstance(value) and map[value] then
				r.props[key] = map[value]
			end
		end
		if Instances.afterClone then
			Instances.afterClone(copied)
		end
	end
	return result
end

Instances.methods("Instance", {
	IsA = function(self, className)
		-- неизвестное имя класса в IsA почти всегда опечатка
		classInfo(className)
		return data(self).info.isA[className] == true
	end,
	GetChildren = function(self)
		return table.clone(data(self).children)
	end,
	GetDescendants = function(self)
		local list = {}
		eachDescendant(self, function(child)
			table.insert(list, child)
		end)
		return list
	end,
	FindFirstChild = function(self, name, recursive)
		assert(type(name) == "string", "FindFirstChild ждёт строку")
		local d = data(self)
		local child = findChild(d, name)
		if child or not recursive then
			return child
		end
		for _, item in d.children do
			local found = item:FindFirstChild(name, true)
			if found then
				return found
			end
		end
		return nil
	end,
	FindFirstChildOfClass = function(self, className)
		classInfo(className)
		for _, child in data(self).children do
			if data(child).class == className then
				return child
			end
		end
		return nil
	end,
	FindFirstChildWhichIsA = function(self, className, recursive)
		classInfo(className)
		for _, child in data(self).children do
			if data(child).info.isA[className] then
				return child
			end
			local found = recursive and child:FindFirstChildWhichIsA(className, true)
			if found then
				return found
			end
		end
		return nil
	end,
	FindFirstAncestor = function(self, name)
		local current = data(self).parent
		while current and data(current).name ~= name do
			current = data(current).parent
		end
		return current
	end,
	FindFirstAncestorOfClass = function(self, className)
		classInfo(className)
		local current = data(self).parent
		while current and data(current).class ~= className do
			current = data(current).parent
		end
		return current
	end,
	FindFirstAncestorWhichIsA = function(self, className)
		classInfo(className)
		local current = data(self).parent
		while current and not data(current).info.isA[className] do
			current = data(current).parent
		end
		return current
	end,
	WaitForChild = function(self, name, timeout)
		return Instances.waitForChild(self, name, timeout)
	end,
	IsDescendantOf = function(self, ancestor)
		return isDescendantOf(self, ancestor)
	end,
	IsAncestorOf = function(self, descendant)
		return isDescendantOf(descendant, self)
	end,
	GetFullName = fullName,
	Destroy = destroy,
	ClearAllChildren = function(self)
		for _, child in table.clone(data(self).children) do
			destroy(child)
		end
	end,
	Clone = clone,
	GetAttribute = function(self, name)
		return data(self).attributes[name]
	end,
	GetAttributes = function(self)
		return table.clone(data(self).attributes)
	end,
	SetAttribute = function(self, name, value)
		assert(type(name) == "string" and string.match(name, "^[%w_]+$"), `плохое имя атрибута: {name}`)
		assert(value == nil or ATTRIBUTE_TYPES[typeof(value)], `атрибут {name} не может хранить {typeof(value)}`)
		if type(value) == "number" then
			assert(value == value, `атрибут {name}: пришёл NaN`)
		end
		local d = data(self)
		if d.attributes[name] ~= value then
			d.attributes[name] = value
			local signal = d.signals["attr:" .. name]
			if signal then
				signal:Fire()
			end
			fire(self, "AttributeChanged", name)
		end
	end,
	GetAttributeChangedSignal = function(self, name)
		return getSignal(data(self), "attr:" .. name)
	end,
	GetPropertyChangedSignal = function(self, name)
		local info = data(self).info
		assert(info.properties[name] or lookup(getters, info, name) or name == "Parent" or name == "Name", `{name} is not a valid property name.`)
		return getSignal(data(self), "prop:" .. name)
	end,
	AddTag = function(self, tag)
		Instances.addTag(self, tag)
	end,
	RemoveTag = function(self, tag)
		Instances.removeTag(self, tag)
	end,
	HasTag = function(self, tag)
		return data(self).tags[tag] == true
	end,
	GetTags = function(self)
		local list = {}
		for tag in data(self).tags do
			table.insert(list, tag)
		end
		return list
	end,
})

Instances.events("Instance", {
	"AncestryChanged", "AttributeChanged", "Changed", "ChildAdded", "ChildRemoved",
	"DescendantAdded", "DescendantRemoving", "Destroying",
})

---------------------------------------------------------------- ТЕГИ

local tagged, tagSignals = {}, { added = {}, removed = {} }

local function tagSignal(kind, tag)
	local signal = tagSignals[kind][tag]
	if not signal then
		signal = Signal.new(kind .. ":" .. tag)
		tagSignals[kind][tag] = signal
	end
	return signal
end

local function trackTag(instance, tag, present)
	tagged[tag] = tagged[tag] or {}
	local at = table.find(tagged[tag], instance)
	if present and not at then
		table.insert(tagged[tag], instance)
		tagSignal("added", tag):Fire(instance)
	elseif not present and at then
		table.remove(tagged[tag], at)
		tagSignal("removed", tag):Fire(instance)
	end
end

function Instances.addTag(instance, tag)
	assert(type(tag) == "string" and tag ~= "", "тег должен быть непустой строкой")
	local d = data(instance)
	if not d.tags[tag] then
		d.tags[tag] = true
		if inGame(instance) then
			trackTag(instance, tag, true)
		end
	end
end

function Instances.removeTag(instance, tag)
	local d = data(instance)
	if d.tags[tag] then
		d.tags[tag] = nil
		trackTag(instance, tag, false)
	end
end

function Instances.getTagged(tag)
	return table.clone(tagged[tag] or {})
end
Instances.tagSignal = tagSignal

Instances.onEnterGame(function(instance)
	for tag in data(instance).tags do
		trackTag(instance, tag, true)
	end
end)
Instances.onLeaveGame(function(instance)
	for tag in data(instance).tags do
		trackTag(instance, tag, false)
	end
end)

---------------------------------------------------------------- ДЕТАЛИ И СВАРКА

-- weldOf[деталь] = соединение, в котором она Part1 (то есть едет за Part0)
local weldOf = setmetatable({}, { __mode = "k" })

local function refreshJoint(joint)
	local d = data(joint)
	if d.trackedPart and weldOf[d.trackedPart] == joint then
		weldOf[d.trackedPart] = nil
	end
	d.trackedPart = nil
	local part1 = d.props.Part1
	if part1 and d.props.Part0 and d.parent then
		weldOf[part1] = joint
		d.trackedPart = part1
	end
end

for _, key in { "Part0", "Part1" } do
	Instances.setters("JointInstance", {
		[key] = function(self, value, d)
			d.props[key] = value
			refreshJoint(self)
			changed(self, key)
		end,
	})
end

local function jointIsAlive(joint)
	local d = data(joint)
	return not d.destroyed and d.parent ~= nil and d.props.Part0 ~= nil and not data(d.props.Part0).destroyed
end

local function activeWeld(part)
	local joint = weldOf[part]
	if joint and jointIsAlive(joint) then
		return joint
	end
	return nil
end
Instances.activeWeld = activeWeld

function Instances.afterClone(instance)
	local info = data(instance).info
	if info.isA.JointInstance then
		refreshJoint(instance)
	end
end

Instances.onEnterGame(function(instance)
	if data(instance).info.isA.JointInstance then
		refreshJoint(instance)
	end
end)

local function getCFrame(part)
	local weld = activeWeld(part)
	if weld then
		local w = data(weld)
		local c0 = w.props.C0 or CFrame.new()
		local c1 = w.props.C1 or CFrame.new()
		return getCFrame(w.props.Part0) * c0 * c1:Inverse()
	end
	return data(part).props.CFrame or CFrame.new()
end
Instances.getCFrame = getCFrame

-- Корень сборки: деталь, за которой едут остальные
local function assemblyRoot(part)
	local current = part
	while true do
		local weld = activeWeld(current)
		if not weld then
			return current
		end
		current = data(weld).props.Part0
	end
end
Instances.assemblyRoot = assemblyRoot

local function setCFrame(part, cframe)
	local root = assemblyRoot(part)
	if root == part then
		data(part).props.CFrame = cframe
	else
		local offset = getCFrame(root):Inverse() * getCFrame(part)
		data(root).props.CFrame = cframe * offset:Inverse()
	end
	changed(part, "CFrame")
end
Instances.setCFrame = setCFrame

Instances.getters("BasePart", {
	CFrame = getCFrame,
	Position = function(self)
		return getCFrame(self).Position
	end,
	Orientation = function(self)
		local x, y, z = getCFrame(self):ToOrientation()
		return Vector3.new(math.deg(x), math.deg(y), math.deg(z))
	end,
	AssemblyRootPart = function(self)
		return assemblyRoot(self)
	end,
	AssemblyLinearVelocity = function(self)
		return data(assemblyRoot(self)).velocity or Vector3.zero
	end,
	AssemblyAngularVelocity = function(self)
		return data(assemblyRoot(self)).spin or Vector3.zero
	end,
})
Instances.setters("BasePart", {
	CFrame = function(self, value)
		setCFrame(self, value)
	end,
	Position = function(self, value)
		setCFrame(self, CFrame.new(value) * getCFrame(self).Rotation)
	end,
	Orientation = function(self, value)
		setCFrame(self, CFrame.new(getCFrame(self).Position) * CFrame.fromOrientation(math.rad(value.X), math.rad(value.Y), math.rad(value.Z)))
	end,
	AssemblyLinearVelocity = function(self, value)
		assert(typeof(value) == "Vector3" and value.X == value.X, "нужен нормальный Vector3")
		data(assemblyRoot(self)).velocity = value
	end,
	AssemblyAngularVelocity = function(self, value)
		assert(typeof(value) == "Vector3", "нужен Vector3")
		data(assemblyRoot(self)).spin = value
	end,
	Size = function(self, value, d)
		assert(value.X > 0 and value.Y > 0 and value.Z > 0, `размер детали {fullName(self)} должен быть больше нуля: {value}`)
		d.props.Size = value
		changed(self, "Size")
	end,
	CollisionGroup = function(self, value, d)
		d.props.CollisionGroup = value
		changed(self, "CollisionGroup")
	end,
})
Instances.methods("BasePart", {
	SetNetworkOwner = function(self, _player)
		assert(not self.Anchored and assemblyRoot(self) == self, "SetNetworkOwner работает только для незакреплённой сборки в workspace")
		assert(inGame(self), "Can only call Network Ownership API on a part that is descendent of Workspace")
	end,
	ApplyImpulse = function() end,
	GetPivot = getCFrame,
	PivotTo = function(self, cframe)
		checkType("CFrame", cframe, "PivotTo")
		setCFrame(self, cframe)
	end,
})
Instances.events("BasePart", { "Touched", "TouchEnded" })

---------------------------------------------------------------- МОДЕЛИ

local function modelPivot(model)
	local primary = data(model).props.PrimaryPart
	if primary and not data(primary).destroyed and isDescendantOf(primary, model) then
		return getCFrame(primary)
	end
	return data(model).worldPivot or CFrame.new()
end

Instances.methods("Model", {
	GetPivot = modelPivot,
	PivotTo = function(self, cframe)
		checkType("CFrame", cframe, "PivotTo")
		local delta = cframe * modelPivot(self):Inverse()
		local moves = {}
		eachDescendant(self, function(child)
			if data(child).info.isA.BasePart and not activeWeld(child) then
				table.insert(moves, { part = child, cframe = delta * getCFrame(child) })
			end
		end)
		for _, move in moves do
			setCFrame(move.part, move.cframe)
		end
		data(self).worldPivot = cframe
	end,
})

return Instances
