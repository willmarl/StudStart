-- StudKit/Components/MasterDetail
-- The collection layout (docs/MENUS.md 1.10, M3, 4.6): the master (a ScrollGrid of ItemCells,
-- or a HexMap) on the left, a DetailPanel on the right, and the bulk ActionBar under the master
-- only, pinned. The bottom of the bulk bar lines up with the bottom of the panel's last action.
-- A tap in the master selects; the detail acts. On a phone in landscape it stays side by side;
-- in portrait (or `sheet = true`) the detail becomes a sheet over the master's lower half.
-- Without a detail (an empty collection) the master takes the whole width.

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Provider = require(script.Parent.Parent.Core.Provider)
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)

local e = React.createElement

--[[
	props:
	  master        element (fills its area)
	  detail        element (a DetailPanel) or nil
	  footer        element under the master (an ActionBar) or nil
	  footerHeight  default MenuLayout.actionBarHeight(footer.props)
	  detailWidth   share of the width (default 0.32)
	  gap           between master and detail (default 20)
	  sheet         force the portrait sheet layout
	  Size (default fills the parent), Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function MasterDetail(props: any)
	local theme = Provider.useTheme()
	local sc = Provider.useScale()
	local share = props.detailWidth or 0.32
	local gap = props.gap or theme.space.lg
	local portrait = props.sheet == true or sc.design.X < sc.design.Y
	local detail = props.detail
	local footer = props.footer
	local footerH = if footer
		then props.footerHeight or MenuLayout.actionBarHeight(if type(footer) == "table" then footer.props else nil)
		else 0
	-- the panel's actions end `inner` px above its bottom (its padding + the inset's lip)
	local inner = MenuLayout.DETAIL_PAD + (if theme.preset.recipe == "glass" then 0 else MenuLayout.INSET_EDGE)
	-- (an ActionBar keeps a little room under its buttons for captions)
	local fp = if footer and type(footer) == "table" and footer.props then footer.props else {}
	local below = footerH
		- (MenuLayout.BUTTON_HEIGHT[fp.size or "lg"] or MenuLayout.BUTTON_HEIGHT.lg)
		- (if fp.requirement then MenuLayout.BAR_HEIGHT + MenuLayout.BAR_GAP else 0)
	local footerLift = if detail and not portrait then math.max(0, inner - math.max(0, below)) else 0
	local masterRight = if detail and not portrait then UDim.new(1 - share, -math.floor(gap / 2)) else UDim.new(1, 0)

	return e("Frame", {
		Size = props.Size or UDim2.fromScale(1, 1),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, {
		Master = e("Frame", {
			Size = UDim2.new(masterRight.Scale, masterRight.Offset, 1, -(if footer then footerH + footerLift + gap else 0)),
			BackgroundTransparency = 1,
			ZIndex = 1,
		}, { Master = props.master }),
		Footer = if footer
			then e("Frame", {
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.new(0, 0, 1, -footerLift),
				Size = UDim2.new(masterRight.Scale, masterRight.Offset, 0, footerH),
				BackgroundTransparency = 1,
				ZIndex = 2,
			}, { Footer = footer })
			else nil,
		Detail = if detail
			then e("Frame", {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.fromScale(1, 1),
				Size = if portrait
					then UDim2.fromScale(1, 0.55)
					else UDim2.new(share, -math.floor(gap / 2), 1, 0),
				BackgroundTransparency = 1,
				ZIndex = 3,
			}, { Detail = detail })
			else nil,
	})
end

return MasterDetail
