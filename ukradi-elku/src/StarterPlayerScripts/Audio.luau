--[[ Звуки игры. Какой звук где — в Config.Sounds. ]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Audio = {}

local sounds = {}
for name, id in Config.Sounds do
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = id
	sound.Volume = 0.5
	sound.Parent = SoundService
	sounds[name] = sound
end

function Audio.play(name)
	SoundService:PlayLocalSound(sounds[name])
end

return Audio
