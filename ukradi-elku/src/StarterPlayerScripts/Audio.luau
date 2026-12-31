--[[ Звуки игры. Какой звук где — в Config.Sounds. ]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Audio = {}

-- Встроенные звуки в разных версиях Roblox лежат файлами .mp3, .wav или .ogg.
-- Поэтому в Config у них имя без окончания, а здесь берём то, которое загрузилось.
local ENDINGS = { ".mp3", ".wav", ".ogg" }

local function loadBuiltIn(sound, id)
	for _, ending in ENDINGS do
		local loaded = false
		sound.SoundId = id .. ending
		ContentProvider:PreloadAsync({ sound }, function(_, status)
			loaded = status == Enum.AssetFetchStatus.Success
		end)
		if loaded then
			return
		end
	end
end

local sounds = {}
for name, id in Config.Sounds do
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.Volume = 0.5
	sound.Parent = SoundService
	sounds[name] = sound
	if string.find(id, "^rbxasset://") then
		task.spawn(loadBuiltIn, sound, id)
	else
		sound.SoundId = id
	end
end

function Audio.play(name)
	SoundService:PlayLocalSound(sounds[name])
end

return Audio
