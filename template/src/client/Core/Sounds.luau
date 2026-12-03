--[[
	Music (Config/Sounds) and the Music / Sfx settings. Sfx mutes StudKit's UI sounds through a
	SoundGroup volume; Music plays one looped track (silent while its id is empty, and while the
	trailer flag holds it: Shared/Core/Trailer.musicHeld, a trailer shot or trailer mode).
]]

local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local SoundsConfig = require(Shared.Config.Sounds)
local Trailer = require(Shared.Core.Trailer)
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
		local on = d and d.Settings and d.Settings.Music and not Trailer.musicHeld()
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
	-- (the trailer director: no music while a shot runs or trailer mode is on; SFX stay)
	Trailer.watch(function()
		apply(State.get())
	end)
	apply(State.get())
end

return Sounds
