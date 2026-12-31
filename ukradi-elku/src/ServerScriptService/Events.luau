--[[ События сервера: метель, золотая лихорадка, новогодняя ночь. Настройки — в Config.Events. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Config)
local Net = require(script.Parent.Net)

local Events = {}

local current = nil

-- Во сколько раз чаще выпадает эта мутация
function Events.mutationBoost(mutationId)
	if current and (current.only == nil or current.only == mutationId) then
		return current.mutation
	end
	return 1
end

-- Во сколько раз чаще выезжают ёлки реже обычных
function Events.luck()
	return if current and current.luck then current.luck else 1
end

function Events.start(id)
	local event = Config.EventById[id]
	local ends = workspace:GetServerTimeNow() + Config.Events.Time
	current = event
	workspace:SetAttribute("EventEnds", ends)
	workspace:SetAttribute("Event", id)
	Net.sendAll("announce", event.name, event.about, event.color)
	task.delay(Config.Events.Time, function()
		if workspace:GetAttribute("EventEnds") == ends then
			current = nil
			workspace:SetAttribute("Event", nil)
		end
	end)
end

task.spawn(function()
	local last
	while true do
		task.wait(Config.Events.Every)
		local options = {}
		for _, event in Config.Events.List do
			if event.id ~= last or #Config.Events.List == 1 then
				table.insert(options, event.id)
			end
		end
		if #options > 0 then
			last = options[math.random(#options)]
			Events.start(last)
		end
	end
end)

return Events
