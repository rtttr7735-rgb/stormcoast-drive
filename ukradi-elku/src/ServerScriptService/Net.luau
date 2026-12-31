--[[
	Связь сервера с игроками. Всё идёт через два RemoteEvent:
	    ToClient — сервер → игрок: Net.send(player, "toast", "Привет!")
	    ToServer — игрок → сервер: Net.on("rebirth", function(player) ... end)

	Игроку верить нельзя: каждый обработчик Net.on сам проверяет, можно ли это сделать.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Util = require(ReplicatedStorage.Util)

local Net = {}

local MAX_REQUESTS = 15 -- больше запросов в секунду от одного игрока не слушаем

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local toClient = Instance.new("RemoteEvent")
toClient.Name = "ToClient"
toClient.Parent = remotes
local toServer = Instance.new("RemoteEvent")
toServer.Name = "ToServer"
toServer.Parent = remotes
remotes.Parent = ReplicatedStorage

local handlers = {}
local requests = {}

function Net.on(kind, handler)
	handlers[kind] = handler
end

-- Хозяином базы бывает снеговик, ему отправлять нечего
function Net.send(target, kind, ...)
	if typeof(target) == "Instance" and target.Parent == Players then
		toClient:FireClient(target, kind, ...)
	end
end

function Net.sendAll(kind, ...)
	toClient:FireAllClients(kind, ...)
end

-- Всплывающее сообщение. style: "good" — зелёное, "bad" — красное, пусто — обычное
function Net.toast(target, text, style)
	Net.send(target, "toast", text, style)
end

toServer.OnServerEvent:Connect(function(player, kind, value)
	requests[player] = (requests[player] or 0) + 1
	local handler = if type(kind) == "string" then handlers[kind] else nil
	if handler and requests[player] <= MAX_REQUESTS then
		handler(player, value)
	end
end)

Util.every(1, function()
	table.clear(requests)
end)

return Net
