-- StudKit/Primitives/Pressable
-- Hit area + interaction state for every pressable thing. Handles hover (scale up, sound,
-- one shine sweep), press (scale down + `pressed` for the Surface to sink), click sound,
-- gamepad/keyboard selection (Selectable + selection = hover look) and an optional keybind.
-- Hover sound and hover scale are skipped for touch input.
-- Hover / press scale the WHOLE content with one UIScale (never a resize), so the layout around
-- it never moves and everything inside, its label included, grows together. The live scale is
-- shared through Provider.PressScaleContext: fitted labels (StrokedText `fit`, capped in screen
-- px) read it to grow with the button instead of staying put.

local UserInputService = game:GetService("UserInputService")

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local Motion = require(script.Parent.Parent.Core.Motion)
local Sound = require(script.Parent.Parent.Core.Sound)

local e = React.createElement

-- One shared invisible selection object: the default Roblox selection box is replaced by
-- our own hover look (scale + white outline via state.selected).
local hiddenSelection = Instance.new("Frame")
hiddenSelection.BackgroundTransparency = 1
hiddenSelection.Size = UDim2.fromScale(1, 1)

local function isTouch(input: InputObject?): boolean
	if input then
		return input.UserInputType == Enum.UserInputType.Touch
	end
	return UserInputService:GetLastInputType() == Enum.UserInputType.Touch
end

export type PressState = {
	hovered: boolean,
	pressed: boolean,
	selected: boolean,
	disabled: boolean,
	shineTick: number,
}

--[[
	props:
	  onActivated()          click / tap / gamepad A / keybind
	  disabled
	  onDisabledActivated()  optional: a click on the DISABLED control (say why, or offer the way
	                         to unlock it, e.g. the currency pack that covers a price); without it
	                         a disabled click just plays the error sound
	  keyCode                Enum.KeyCode that also activates it (desktop keybind tiles)
	  hoverScale, pressScale (defaults: preset hoverScale, 0.94)
	  sound                  false to silence ("hover"/"click" hooks)
	  raiseOnHover           draw above neighbours while hovered (cards); default true
	  render(state)          -> children (preferred), or children
	  Size, Position, AnchorPoint, LayoutOrder, ZIndex, Rotation, Visible
	  NextSelectionLeft/Right/Up/Down
]]
local function Pressable(props: any)
	local theme = Provider.useTheme()
	local hovered, setHovered = React.useState(false)
	local pressed, setPressed = React.useState(false)
	local selected, setSelected = React.useState(false)
	local shineTick, setShineTick = React.useState(0)
	local scaleRef = React.useRef(nil)
	-- the live UIScale value, times any Pressable around this one (for fitted text)
	local liveScale, setLiveScale = React.useBinding(1)
	local outerScale = React.useContext(Provider.PressScaleContext)
	local pressScaleBinding = React.useMemo(function()
		if outerScale then
			return React.joinBindings({ outer = outerScale, own = liveScale }):map(function(v)
				return v.outer * v.own
			end)
		end
		return liveScale
	end, { outerScale, liveScale } :: { any })
	local disabled = props.disabled == true
	local hoverScale = props.hoverScale or theme.preset.hoverScale
	local pressScale = props.pressScale or 0.94
	local soundOn = props.sound ~= false

	local activate = React.useCallback(function()
		if disabled then
			if props.onDisabledActivated then
				if soundOn then
					Sound.play("click")
				end
				props.onDisabledActivated()
			elseif soundOn then
				Sound.play("error")
			end
			return
		end
		if soundOn then
			Sound.play("click")
		end
		if props.onActivated then
			props.onActivated()
		end
	end, { disabled, soundOn, props.onActivated, props.onDisabledActivated } :: { any })

	-- scale tween follows the interaction state
	React.useEffect(function()
		local s = scaleRef.current
		if not s then
			return
		end
		local lifted = (hovered or selected) and not disabled
		if pressed and not disabled then
			Motion.tween(s, Motion.info.press, { Scale = pressScale })
		elseif lifted then
			Motion.tween(s, Motion.info.hoverIn, { Scale = hoverScale })
		else
			Motion.tween(s, Motion.info.hoverOut, { Scale = 1 })
		end
	end, { hovered, pressed, selected, disabled } :: { any })

	-- optional keybind
	React.useEffect(function()
		if not props.keyCode then
			return nil
		end
		local conn = UserInputService.InputBegan:Connect(function(input, processed)
			if processed or input.KeyCode ~= props.keyCode then
				return
			end
			setPressed(true)
			activate()
			task.delay(0.08, function()
				setPressed(false)
			end)
		end)
		return function()
			conn:Disconnect()
		end
	end, { props.keyCode, activate } :: { any })

	local state: PressState = {
		hovered = hovered or selected,
		pressed = pressed and not disabled,
		selected = selected,
		disabled = disabled,
		shineTick = shineTick,
	}

	local content = if props.render then props.render(state) else props.children
	local raise = props.raiseOnHover ~= false and (hovered or selected)

	-- Outer holder takes the layout props; the button inside is centre-anchored so the
	-- UIScale grows it about its centre whatever the outer AnchorPoint is.
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = props.Size,
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = (props.ZIndex or 1) + (if raise then 5 else 0),
		Rotation = props.Rotation,
		Visible = props.Visible,
	}, {
		Button = e("TextButton", {
			Text = "",
			AutoButtonColor = false,
			BackgroundTransparency = 1,
			Selectable = not disabled,
			SelectionImageObject = hiddenSelection,
			Size = UDim2.fromScale(1, 1),
			Position = UDim2.fromScale(0.5, 0.5),
			AnchorPoint = Vector2.new(0.5, 0.5),
			NextSelectionLeft = props.NextSelectionLeft,
			NextSelectionRight = props.NextSelectionRight,
			NextSelectionUp = props.NextSelectionUp,
			NextSelectionDown = props.NextSelectionDown,
			[React.Event.MouseEnter] = function()
				if isTouch(nil) then
					return
				end
				setHovered(true)
				if not disabled then
					if soundOn then
						Sound.play("hover")
					end
					setShineTick(function(n)
						return n + 1
					end)
				end
			end,
			[React.Event.MouseLeave] = function()
				setHovered(false)
				setPressed(false)
			end,
			[React.Event.InputBegan] = function(_, input: InputObject)
				local t = input.UserInputType
				if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
					setPressed(true)
				elseif input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.Return then
					setPressed(true)
				end
			end,
			[React.Event.InputEnded] = function(_, input: InputObject)
				local t = input.UserInputType
				if
					t == Enum.UserInputType.MouseButton1
					or t == Enum.UserInputType.Touch
					or input.KeyCode == Enum.KeyCode.ButtonA
					or input.KeyCode == Enum.KeyCode.Return
				then
					setPressed(false)
					if isTouch(input) then
						setHovered(false)
					end
				end
			end,
			[React.Event.Activated] = activate,
			[React.Event.SelectionGained] = function()
				setSelected(true)
				if soundOn and not disabled then
					Sound.play("hover")
				end
				setShineTick(function(n)
					return n + 1
				end)
			end,
			[React.Event.SelectionLost] = function()
				setSelected(false)
			end,
		}, {
			Scale = e("UIScale", {
				ref = scaleRef,
				[React.Change.Scale] = function(rbx: UIScale)
					setLiveScale(rbx.Scale)
				end,
			}),
			Content = e(Provider.PressScaleContext.Provider, { value = pressScaleBinding }, content),
		}),
	})
end

-- (memoized: shallow prop compare; Core/Hooks.memo)
return require(script.Parent.Parent.Core.Hooks).memo(Pressable)
