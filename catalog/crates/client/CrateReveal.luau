--[[
	The x1 reveal, after the station's opening (the crate window draws it in its place): the
	screen dims, rays in the pet's rarity colour turn behind its 3D model (spinning), then its
	name, rarity and boost; "GUARANTEED!" on a pity pet. A tap closes it; it closes itself after
	CrateMath.HOLD (Auto's shorter AUTO_HOLD, with a Stop Auto button).
	props: { pet = kind, pity = bool, auto = bool, onDone(), onStop()? }
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Provider = require(StudKit.Core.Provider)
local Sound = require(StudKit.Core.Sound)
local Sunburst = require(StudKit.Primitives.Sunburst)
local StrokedText = require(StudKit.Primitives.StrokedText)
local Button = require(StudKit.Components.Button)
local Badge = require(StudKit.Components.Badge)
local Game = require(Shared.Config.Game)
local Loc = require(Shared.Core.Loc)
local PetConfig = require(Shared.Features.pets.PetConfig)
local PetMath = require(Shared.Features.pets.PetMath)
local PetArt = require(Shared.Features.pets.PetArt)
local CrateMath = require(Shared.Features.crates.CrateMath)

local e = React.createElement

return function(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local def = PetConfig.byId[props.pet] or PetConfig.pets[1]
	local info = theme:rarityInfo(def.rarity or "Common")
	local glow = info.slab and info.slab.base or Color3.new(1, 1, 1)
	local hold = if props.auto then CrateMath.AUTO_HOLD else CrateMath.HOLD
	local doneRef = React.useRef(false)
	local function finish()
		if not doneRef.current then
			doneRef.current = true
			if props.onDone then
				props.onDone()
			end
		end
	end
	React.useEffect(function()
		Sound.play("reward")
		local alive = true
		task.delay(hold, function()
			if alive then
				finish()
			end
		end)
		return function()
			alive = false
		end
	end, {})

	local art = math.floor(math.min(sc.design.X, sc.design.Y) * 0.42)
	return e("TextButton", {
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		[React.Event.Activated] = finish,
	}, {
		Rays = e(Sunburst, {
			color = glow,
			spin = true,
			Size = UDim2.fromOffset(art * 2.2, art * 2.2),
			Position = UDim2.fromScale(0.5, 0.42),
			ZIndex = 51,
		}),
		Art = e("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.42),
			Size = UDim2.fromOffset(art, art),
			BackgroundTransparency = 1,
			ZIndex = 52,
		}, {
			Model = PetArt.image(def.id, { spin = 50, ZIndex = 52 }),
		}),
		Name = e(StrokedText, {
			Text = def.name,
			TextSize = if sc.touch then 54 else 64,
			style = CrateMath.RARITY_STYLE[def.rarity] or "white",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.42, math.floor(art / 2) + 6),
			AutomaticSize = Enum.AutomaticSize.XY,
			ZIndex = 53,
		}),
		Line = e(StrokedText, {
			Text = Loc.t("crates.revealLine", { rarity = def.rarity, pct = PetMath.boostPct(def.boost or 0), currency = Game.currency.name }),
			TextSize = if sc.touch then 30 else 34,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.42, math.floor(art / 2) + (if sc.touch then 66 else 78)),
			AutomaticSize = Enum.AutomaticSize.XY,
			ZIndex = 53,
		}),
		Pity = if props.pity
			then e(Badge, {
				text = "GUARANTEED!",
				style = "hype",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 0.42, -math.floor(art / 2)),
				ZIndex = 54,
			})
			else nil,
		Stop = if props.auto and props.onStop
			then e(Button, {
				text = "Stop Auto",
				variant = "danger",
				size = "md",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -24),
				ZIndex = 55,
				onActivated = function()
					props.onStop()
					finish()
				end,
			})
			else nil,
	})
end
