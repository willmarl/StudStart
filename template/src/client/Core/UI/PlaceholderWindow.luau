--[[
	A placeholder window for the left nav's Foo / Bar / Baz: a real StudKit window with an empty
	state, so the HUD works end to end before the game has its own menus.
	-- TODO(agent): replace each placeholder with the game's menu (copy a window from a feature or
	-- from a shipped game rather than designing a new one).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local StudKit = Shared.UI.StudKit
local React = require(StudKit.Packages).React
local Window = require(StudKit.Components.Window)
local EmptyState = require(StudKit.Components.EmptyState)

local e = React.createElement

local Placeholder = {}

function Placeholder.make(title: string, icon: string, variant: string)
	return function(props: any)
		return e(Window, {
			title = title,
			icon = icon,
			headerVariant = variant,
			size = "M",
			onClose = props.onClose,
		}, {
			Empty = e(EmptyState, {
				icon = icon,
				text = `{title} goes here`,
				Size = UDim2.fromScale(1, 1),
			}),
		})
	end
end

return Placeholder
