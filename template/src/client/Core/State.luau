--[[
	The client's copy of its save: asked for once at start (GetSave), then replaced every time the
	server pushes ("Save"). Read only: the client never writes a save; it asks a remote.

	  State.get() -> save | nil
	  State.changed: Signal(save)
	  State.useSave() -> save | nil        React hook: re-renders on every push (a window, not the HUD)
	  State.useSaveSelector(fn, eq?) -> v  React hook: re-renders only when fn(save) changes
	                                       (eq default StudKit Hooks.same); use it in anything always
	                                       on screen: every push re-rendering the HUD = frame hitches
	  State.select(fn) -> fn(save)
	Web analogy: a store (Redux/Zustand) fed by a websocket.
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Remotes = require(Shared.Core.Remotes)
local React = require(Shared.UI.StudKit.Packages).React
local Hooks = require(Shared.UI.StudKit.Core.Hooks)

local State = {}

local current: any = nil
local changed = Instance.new("BindableEvent")
State.changed = changed.Event

function State.get(): any
	return current
end

local function set(d: any)
	if type(d) == "table" then
		current = d
		changed:Fire(d)
	end
end

function State.useSave(): any
	local value, setValue = React.useState(current)
	React.useEffect(function()
		local conn = State.changed:Connect(setValue)
		if current ~= value then
			setValue(current)
		end
		return function()
			conn:Disconnect()
		end
	end, {})
	return value
end

function State.select(fn: (any) -> any): any
	return fn(current)
end

function State.useSaveSelector(fn: (any) -> any, eq: ((any, any) -> boolean)?): any
	local same = eq or Hooks.same
	local value, setValue = React.useState(function()
		return fn(current)
	end)
	-- the latest selector (an inline function is fine: no re-subscribe per render)
	local fnRef = React.useRef(fn)
	fnRef.current = fn
	React.useEffect(function()
		local function update(d: any)
			local v = fnRef.current(d)
			setValue(function(old)
				return if same(old, v) then old else v
			end)
		end
		local conn = State.changed:Connect(update)
		update(current)
		return function()
			conn:Disconnect()
		end
	end, {})
	return value
end

function State.Start()
	Remotes.Event("Save").OnClientEvent:Connect(set)
	task.spawn(function()
		for _ = 1, 20 do
			local ok, d = pcall(function()
				return Remotes.Function("GetSave"):InvokeServer()
			end)
			if ok and type(d) == "table" then
				if current == nil then
					set(d)
				end
				return
			end
			task.wait(0.5)
		end
	end)
end

return State
