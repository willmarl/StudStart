-- StudKit/Components/RewardCalendar
-- The daily reward grid (docs/MENUS.md M4, 4.13): the days in two rows left to right (3 + 1
-- columns for a week), the grand prize as a tall rainbow card spanning both rows on the right.
-- Each day is a DayCard whose state follows from `today` and `claimed`: the claimed ones are
-- teal with a check, today's is the button, later days count down to when they unlock
-- (`nextAt` = when day today + 1 unlocks; every later day one day after it), and past days
-- that were never claimed show as missed (streak games).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local MenuLayout = require(script.Parent.Parent.Core.MenuLayout)
local DayCard = require(script.Parent.DayCard)

local e = React.createElement

local DAY = 86400

--[[
	props:
	  days        { { label?, reward, image, variant } } (label default "Day N")
	  today       the current day's index (1-based)
	  claimed     { [i] = true } which days are claimed
	  nextAt      server time when day today + 1 unlocks
	  grand       the grand prize's index (default the last day; 0 = none)
	  onClaim(i)
	  size        Vector2 the grid fills (default 860 x 360); gap (default 20)
	  now         function() -> server time (previews)
	  Position, AnchorPoint, LayoutOrder, ZIndex
]]
local function RewardCalendar(props: any)
	local size: Vector2 = props.size or Vector2.new(860, 360)
	local days = props.days or {}
	local n = #days
	local grand = if props.grand ~= nil then props.grand else n
	local rects = MenuLayout.calendar(size.X, size.Y, n, grand, props.gap or 20)
	local today = props.today or 1
	local claimed = props.claimed or {}
	local children: any = {}
	for i, day in days do
		local state
		if claimed[i] then
			state = "claimed"
		elseif i == today then
			state = "claimable"
		elseif i < today then
			state = "missed"
		else
			state = "upcoming"
		end
		local r = rects[i]
		children["Day" .. i] = e(DayCard, {
			label = day.label or ("Day " .. i),
			reward = day.reward,
			image = day.image,
			variant = day.variant,
			state = state,
			grand = i == grand,
			unlocksAt = if state == "upcoming" and props.nextAt then props.nextAt + (i - today - 1) * DAY else nil,
			now = props.now,
			onClaim = function()
				if props.onClaim then
					props.onClaim(i)
				end
			end,
			size = Vector2.new(r.w, r.h),
			Position = UDim2.fromOffset(r.x, r.y),
			ZIndex = if state == "claimable" then 3 else 2,
		})
	end
	return e("Frame", {
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		LayoutOrder = props.LayoutOrder,
		ZIndex = props.ZIndex,
		BackgroundTransparency = 1,
	}, children)
end

return RewardCalendar
