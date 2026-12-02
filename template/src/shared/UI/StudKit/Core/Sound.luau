-- StudKit/Core/Sound
-- Sound hooks. Components call Sound.play("hover" | "click" | "open" | "close" | "reward" |
-- "error" | "toggle" | "tick" | "badge"). Ids come from GameTheme.sounds (default empty =
-- silent). "badge" plays when a notification badge (Badge dot / pill) appears.
-- Games can also replace a hook with a function: Sound.configure({ click = function() ... end }).

local Sound = {}

type Entry = { id: string?, volume: number?, pitch: number?, jitter: number? } | () -> ()

local entries: { [string]: Entry } = {}
local cache: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
local muted = false

-- Minimum gap between two plays of the same hook (stops hover spam when sweeping the mouse).
Sound.MIN_GAP = { hover = 0.045, tick = 0.03, badge = 0.5 }
-- Hover sounds get a small random pitch so repeated hovers don't sound robotic.
Sound.DEFAULT_JITTER = { hover = 0.05, click = 0.03, tick = 0.08 }

function Sound.configure(map: { [string]: any }?)
	for name, value in map or {} do
		if type(value) == "string" then
			entries[name] = { id = value }
		else
			entries[name] = value
		end
		local cached = cache[name]
		if cached then
			cached:Destroy()
			cache[name] = nil
		end
	end
end

function Sound.setMuted(value: boolean)
	muted = value
end

function Sound.has(name: string): boolean
	local e = entries[name]
	if type(e) == "function" then
		return true
	end
	return e ~= nil and type(e.id) == "string" and e.id ~= ""
end

function Sound.play(name: string, opts: { volume: number?, pitch: number? }?)
	if muted then
		return
	end
	local e = entries[name]
	if e == nil then
		return
	end
	if type(e) == "function" then
		task.spawn(e)
		return
	end
	if type(e.id) ~= "string" or e.id == "" then
		return
	end
	local now = os.clock()
	local gap = Sound.MIN_GAP[name]
	if gap and lastPlayed[name] and now - lastPlayed[name] < gap then
		return
	end
	lastPlayed[name] = now

	local SoundService = game:GetService("SoundService")
	local s = cache[name]
	if not s then
		s = Instance.new("Sound")
		s.Name = "StudKit_" .. name
		s.SoundId = e.id
		s.Parent = SoundService
		cache[name] = s
	end
	local jitter = e.jitter or Sound.DEFAULT_JITTER[name] or 0
	s.Volume = (opts and opts.volume) or e.volume or 0.5
	s.PlaybackSpeed = ((opts and opts.pitch) or e.pitch or 1) * (1 + (math.random() * 2 - 1) * jitter)
	SoundService:PlayLocalSound(s)
end

return Sound
