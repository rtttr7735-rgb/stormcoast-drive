--[[ Главный скрипт игрока: включает мир и интерфейс и раздаёт им сообщения сервера. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Audio = require(script.Parent:WaitForChild("Audio"))
local Interface = require(script.Parent:WaitForChild("Interface"))
local World = require(script.Parent:WaitForChild("World"))

World.start()
Interface.start()

local handlers = {
	toast = Interface.toast,
	announce = Interface.announce,
	alarm = Interface.alarm,
	offline = Interface.offline,
	rebirth = Interface.rebirth,
	collect = function(amount, pad)
		Interface.collected()
		World.collect(amount, pad)
	end,
	bought = function()
		Audio.play("buy")
	end,
	stolen = function()
		Audio.play("good")
	end,
	knock = World.knock,
	hit = World.hit,
	snowball = World.snowball,
}

local remotes = ReplicatedStorage:WaitForChild("Remotes")
remotes:WaitForChild("ToClient").OnClientEvent:Connect(function(kind, ...)
	local handler = handlers[kind]
	if handler then
		handler(...)
	end
end)
