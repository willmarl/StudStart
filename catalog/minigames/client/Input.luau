--[[
	The Mini Games own the keys while a game is up, so Space, WASD and the gamepad don't
	drive, hop or turn the excavator (it stays parked at its Practice Pit node and keeps
	training: the arms swing on their own, nothing here touches them).

	  Input.capture(handler) -> release()
	      binds one ContextActionService action at a priority above everything the game binds
	      (PlayerModule's movement and jump, the hop easter egg), sinks its keys, and turns the
	      PlayerModule's controls off (the thumbstick and jump button hide on touch). The keys
	      come to `handler(kind, value)`:
	        "press", true        Space, W, Up, gamepad A, Enter (jump / fly up / start / play again)
	        "dash", true         S, Down, Ctrl, the d-pad's down, gamepad X (Spike Dash's dash
	                             down / roll, Drone Flight's dive)
	        "axis", -1..1        A/D, Left/Right, the d-pad, the left thumbstick (Gem Catch)
	      release() (idempotent) unbinds and turns the controls back on: the window closing,
	      Back, death, a respawn (UI/Minigames calls it on every one of them).
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Input = {}

local ACTION = "StudStartMinigame"
Input.Action = ACTION
Input.Priority = Enum.ContextActionPriority.High.Value + 100

local PRESS = {
	[Enum.KeyCode.Space] = true,
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.Up] = true,
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.Return] = true,
}
local DASH = {
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.Down] = true,
	[Enum.KeyCode.LeftControl] = true,
	[Enum.KeyCode.RightControl] = true,
	[Enum.KeyCode.DPadDown] = true,
	[Enum.KeyCode.ButtonX] = true,
}
local LEFT = { [Enum.KeyCode.A] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.DPadLeft] = true }
local RIGHT = { [Enum.KeyCode.D] = true, [Enum.KeyCode.Right] = true, [Enum.KeyCode.DPadRight] = true }
-- every key bound (also sunk: the d-pad's up, the thumbstick's other axis)
Input.Keys = {
	Enum.KeyCode.Space, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D,
	Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Left, Enum.KeyCode.Right, Enum.KeyCode.Return,
	Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl,
	Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonX, Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown,
	Enum.KeyCode.Thumbstick1,
}

local function controls(): any
	local ok, result = pcall(function()
		local scripts = Players.LocalPlayer:FindFirstChildOfClass("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		return if module then (require(module :: ModuleScript) :: any):GetControls() else nil
	end)
	return if ok then result else nil
end

local current: (() -> ())? = nil

function Input.capture(handler: (string, any) -> ()): () -> ()
	if current then
		current()
	end
	local left, right, stick = false, false, 0
	local function axis()
		local keys = (if right then 1 else 0) - (if left then 1 else 0)
		handler("axis", if keys ~= 0 then keys else stick)
	end
	ContextActionService:BindActionAtPriority(ACTION, function(_, state: Enum.UserInputState, input: InputObject)
		if UserInputService:GetFocusedTextBox() then
			return Enum.ContextActionResult.Pass
		end
		local key = input.KeyCode
		local down = state == Enum.UserInputState.Begin
		local up = state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel
		if PRESS[key] and down then
			handler("press", true)
		elseif DASH[key] and down then
			handler("dash", true)
		end
		if LEFT[key] and (down or up) then
			left = down
			axis()
		elseif RIGHT[key] and (down or up) then
			right = down
			axis()
		elseif key == Enum.KeyCode.Thumbstick1 then
			local x = input.Position.X
			stick = if math.abs(x) > 0.25 then math.clamp(x, -1, 1) else 0
			axis()
		end
		return Enum.ContextActionResult.Sink
	end, false, Input.Priority, table.unpack(Input.Keys))
	local c = controls()
	if c then
		pcall(c.Disable, c)
	end
	local released = false
	local function release()
		if released then
			return
		end
		released = true
		if current == release then
			current = nil
		end
		ContextActionService:UnbindAction(ACTION)
		local c2 = controls()
		if c2 then
			pcall(c2.Enable, c2)
		end
	end
	current = release
	return release
end

-- Is a game screen holding the keys?
function Input.holding(): boolean
	return current ~= nil
end

-- Let go of whatever holds the keys (death, a respawn).
function Input.releaseAll()
	if current then
		current()
	end
end

return Input
