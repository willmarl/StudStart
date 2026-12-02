-- StudKit/Core/Provider
-- <Provider> at the top of a StudKit tree: builds the theme (preset + GameTheme overrides),
-- wires sounds and reduced motion, and renders a full-viewport root Frame with ONE UIScale
-- (viewportHeight / 1080, touch floor). Components read it with useTheme() / useScale().
-- It also keeps a top layer (a full-size frame over all its content, ZIndex Theme.z.layer) that
-- things which must never hide behind a window portal into: useLayer() (Tooltip does it).
-- PressScaleContext carries the animated UIScale around a component (a Pressable's hover / press,
-- ComparePills' wave), so fitted text (StrokedText `fit`, whose size cap is in screen px) grows
-- with its button instead of staying put.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Theme = require(script.Parent.Theme)
local Scale = require(script.Parent.Scale)
local Sound = require(script.Parent.Sound)
local Motion = require(script.Parent.Motion)

local e = React.createElement

local Provider = {}

local defaultTheme = Theme.build()
Provider.ThemeContext = React.createContext(defaultTheme)
Provider.ScaleContext = React.createContext({
	scale = 1,
	touch = false,
	device = "desktop",
	viewport = Vector2.new(1920, 1080),
	design = Vector2.new(1920, 1080),
	safe = { left = 18, top = 70, right = 18, bottom = 18 },
})

-- The top layer frame (nil until it mounts, or outside a Provider).
Provider.LayerContext = React.createContext(nil)
-- The current Pressable's hover / press scale (a binding; nil outside a Pressable).
Provider.PressScaleContext = React.createContext(nil)

function Provider.useLayer(): Frame?
	return React.useContext(Provider.LayerContext)
end

function Provider.useTheme(): any
	return React.useContext(Provider.ThemeContext)
end

function Provider.useScale(): any
	return React.useContext(Provider.ScaleContext)
end

-- How far strokes resist shrinking with the UI: desktop keeps the 1080 width (a small window), touch
-- lets them thin a little (a phone's ~0.5 scale would make 3 px heavy on 14 pt labels).
local function strokeKeep(preset: any, touch: boolean?): number?
	if touch and preset.strokeKeepTouch then
		return preset.strokeKeepTouch
	end
	return preset.strokeKeep
end

-- crisp(px, minScreenPx?) -> design px that render as whole screen px, for UIStroke.Thickness
-- (a float; UIScale multiplies it). Follows the preset's strokeKeep (strokes don't shrink below
-- their 1080 width when the UI scales down). Never use the result as a UDim offset (see
-- Scale.crisp); useWhole gives the matching integer offset.
function Provider.useCrisp(): (number, number?) -> number
	local s = React.useContext(Provider.ScaleContext).scale
	local keep = strokeKeep(React.useContext(Provider.ThemeContext).preset, React.useContext(Provider.ScaleContext).touch)
	return React.useCallback(function(px: number, minPx: number?)
		if px <= 0 then
			return 0
		end
		return Scale.crisp(px, s, minPx or 1, keep)
	end, { s, keep } :: { any })
end

-- whole(px, minScreenPx?) -> the integer design offset closest to that stroke's screen px.
function Provider.useWhole(): (number, number?) -> number
	local s = React.useContext(Provider.ScaleContext).scale
	local keep = strokeKeep(React.useContext(Provider.ThemeContext).preset, React.useContext(Provider.ScaleContext).touch)
	return React.useCallback(function(px: number, minPx: number?)
		if px <= 0 then
			return 0
		end
		return Scale.whole(px, s, minPx or 1, keep)
	end, { s, keep } :: { any })
end

-- The size the kit lays out into: the ScreenGui the Provider is mounted in (so a gui with
-- ScreenInsets = CoreUISafeInsets lays out inside the notch-safe area), else the camera's
-- viewport. `override` (gallery device simulation) wins.
local function useViewport(override: Vector2?, rootRef: any): Vector2
	local size, setSize = React.useState(function()
		return override or Scale.readViewport()
	end)
	React.useEffect(function()
		if override then
			setSize(override)
			return nil
		end
		local root = rootRef.current
		local container = root and root.Parent
		if container and (container:IsA("LayerCollector") or container:IsA("GuiObject")) then
			local function read()
				local s = (container :: any).AbsoluteSize
				if s.X > 0 and s.Y > 0 then
					setSize(s)
				end
			end
			read()
			local conn = (container :: any):GetPropertyChangedSignal("AbsoluteSize"):Connect(read)
			return function()
				conn:Disconnect()
			end
		end
		local camera = workspace.CurrentCamera
		if not camera then
			return nil
		end
		setSize(camera.ViewportSize)
		local conn = camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			setSize(camera.ViewportSize)
		end)
		return function()
			conn:Disconnect()
		end
	end, { override })
	return size
end

-- Roblox's topbar inset, kept current: it can still be 0 when a gui mounts (Studio's device
-- simulator, a phone's first frames) and the safe rect would put the HUD under the topbar.
local function useTopbar(override: number?, fixed: boolean): number
	local value, setValue = React.useState(function()
		return override or (if fixed then 58 else Scale.readTopbarInset())
	end)
	React.useEffect(function()
		if override or fixed then
			setValue(override or 58)
			return nil
		end
		local GuiService = game:GetService("GuiService")
		local ok, signal = pcall(function()
			return GuiService:GetPropertyChangedSignal("TopbarInset")
		end)
		setValue(Scale.readTopbarInset())
		if not ok then
			return nil
		end
		local conn = signal:Connect(function()
			setValue(Scale.readTopbarInset())
		end)
		return function()
			conn:Disconnect()
		end
	end, { override, fixed } :: { any })
	return value
end

-- Where Roblox's own top-left buttons end (TopbarInset.Min.X, screen px): a HUD bar
-- along the top starts right of them.
local function useTopbarLeft(fixed: boolean): number
	local value, setValue = React.useState(function()
		return if fixed then 0 else Scale.readTopbarLeft()
	end)
	React.useEffect(function()
		if fixed then
			return nil
		end
		local ok, signal = pcall(function()
			return game:GetService("GuiService"):GetPropertyChangedSignal("TopbarInset")
		end)
		setValue(Scale.readTopbarLeft())
		if not ok then
			return nil
		end
		local conn = signal:Connect(function()
			setValue(Scale.readTopbarLeft())
		end)
		return function()
			conn:Disconnect()
		end
	end, { fixed })
	return value
end

--[[
	props:
	  preset        "Toy" | "Glass" (default from GameTheme or "Toy")
	  overrides     token overrides (see Theme.build)
	  sounds        sound map (see Sound.configure); default from GameTheme
	  reducedMotion boolean
	  viewport      Vector2 override (gallery device simulation)
	  touch         boolean override
	  topbarInset   number override (screen px)
	  touchJump     false when the game hides Roblox's jump button (no jumping): windows may then
	                use the bottom-right corner on touch (default true)
	  outerScale    a UIScale the host applies OUTSIDE the Provider (the gallery's fit-to-window);
	                text size constraints (`fit`) are in screen px, so they need it (default 1)
	  ZIndex        root ZIndex
	  children
]]
function Provider.Provider(props: any)
	local presetName = props.preset or "Toy"
	local theme = React.useMemo(function()
		return Theme.build(presetName, props.overrides)
	end, { presetName, props.overrides } :: { any })

	React.useEffect(function()
		if props.sounds then
			Sound.configure(props.sounds)
		end
	end, { props.sounds })

	React.useEffect(function()
		Motion.setReducedMotion(props.reducedMotion == true)
	end, { props.reducedMotion })

	local rootRef = React.useRef(nil)
	local layer, setLayer = React.useState(nil :: Frame?)
	local viewport = useViewport(props.viewport, rootRef)
	local touch = if props.touch ~= nil then props.touch else Scale.readTouch()
	local scale = Scale.compute(viewport, touch)
	local design = Scale.designSize(viewport, scale)
	local topbar = useTopbar(props.topbarInset, props.viewport ~= nil)
	local topbarLeft = useTopbarLeft(props.viewport ~= nil)
	local layout = theme.layout
	local scaleValue = React.useMemo(function()
		return {
			scale = scale,
			-- screen px per design px for text size constraints (an outer host UIScale included)
			textScale = scale * (props.outerScale or 1),
			touch = touch,
			device = Scale.device(viewport, touch),
			viewport = viewport,
			design = design,
			safe = Scale.safeRect(viewport, scale, topbar, nil, {
				left = layout.edge.side,
				top = layout.edge.top,
				right = layout.edge.side,
				bottom = layout.edge.bottom,
			}),
			-- design px: Roblox's top-left buttons end here; the touch controls at rest
			-- (Scale.touchZones; touchJump = false when the game has no jump button)
			topbarLeft = topbarLeft / scale,
			zones = if touch then Scale.touchZones(viewport, scale, layout, { jump = props.touchJump ~= false }) else nil,
		}
	end, { scale, touch, viewport.X, viewport.Y, topbar, topbarLeft, props.outerScale, props.touchJump } :: { any })

	return e(Provider.ThemeContext.Provider, { value = theme }, {
		Scale = e(Provider.ScaleContext.Provider, { value = scaleValue }, {
			StudKitRoot = e("Frame", {
				ref = rootRef,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(design.X, design.Y),
				ZIndex = props.ZIndex or 1,
			}, {
				UIScale = e("UIScale", { Scale = scale }),
				Content = e(Provider.LayerContext.Provider, { value = layer }, props.children),
				-- the top layer: tooltips portal here, over every window and the HUD in this gui
				-- (zero-size at the root's corner, so it can never catch input; children are placed
				-- in design px from the root's top-left)
				StudKitLayer = e("Frame", {
					ref = setLayer,
					BackgroundTransparency = 1,
					Size = UDim2.new(),
					ZIndex = theme.z.layer,
				}),
			}),
		}),
	})
end

-- Load GameTheme (if present) into Provider props: preset, overrides, sounds, reducedMotion.
function Provider.fromGameTheme(gameTheme: any?): any
	local gt = gameTheme or {}
	return {
		preset = gt.preset,
		overrides = gt.overrides,
		sounds = gt.sounds,
		reducedMotion = gt.reducedMotion,
	}
end

return Provider
