--[[
	Music (Config/Sounds) and the Music / Sfx settings. Sfx mutes StudKit's UI sounds through a
	SoundGroup volume; Music plays one looped track (silent while its id is empty).
]]

local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local SoundsConfig = require(Shared.Config.Sounds)
local StudKitSound = require(Shared.UI.StudKit.Core.Sound)
local State = require(script.Parent.State)

local Sounds = {}

function Sounds.Start()
	local music = Instance.new("Sound")
	music.Name = "Music"
	music.Looped = true
	music.Volume = SoundsConfig.music.volume
	music.SoundId = SoundsConfig.music.id
	music.Parent = SoundService
	local function apply(d: any)
		local on = d and d.Settings and d.Settings.Music
		if on and music.SoundId ~= "" then
			if not music.IsPlaying then
				music:Play()
			end
		else
			music:Stop()
		end
		-- the UI's sounds (StudKit Core/Sound) follow Sfx
		StudKitSound.setMuted(d ~= nil and d.Settings ~= nil and d.Settings.Sfx == false)
	end
	State.changed:Connect(apply)
	apply(State.get())
end

return Sounds
