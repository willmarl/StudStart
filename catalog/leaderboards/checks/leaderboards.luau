--!nocheck
-- Leaderboards' checks (run by the game's `lune run check`; ctx: docs/CONTRACT.md "Checks").
return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Save = Loader.require(shared.Core.Save)
	local Game = Loader.require(shared.Config.Game)
	local C = Loader.require(shared.Features.leaderboards.BoardConfig)
	local M = Loader.require(shared.Features.leaderboards.BoardMath)
	local L = "leaderboards: "

	-- the config
	local seenId, seenStore = {}, {}
	for _, b in C.Boards do
		check(L .. `board {b.Id}: unique id and store`, not seenId[b.Id] and not seenStore[b.Store])
		seenId[b.Id], seenStore[b.Store] = true, true
		check(L .. `board {b.Id}: name, stat, colour`, type(b.Name) == "string" and type(b.Stat) == "string" and typeof(b.Color) == "Color3")
		check(L .. `board {b.Id}: a store name under 50 chars, no placeholder left`, #b.Store <= 50 and not string.find(b.Store, "{{", 1, true))
	end
	check(L .. "1 to 3 boards on (the vault's 3-board rule)", #C.enabled() >= 1 and #C.enabled() <= 3)
	for _, b in C.Boards do
		if b.Stat == "@robux" then
			check(L .. "Top Spenders is off until the game has an opt-out setting", b.Enabled == false)
		end
	end
	check(L .. "a top 50 that scrolls 10 at a time", C.Top == 50 and C.Shown == 10)

	-- scores
	local d = Save.template(Save.fragments(shared.Features))
	d.Counters.CurrencyEarned = 1234.7
	d.Robux = 99
	d[Game.currency.key] = 50
	check(L .. "a counter's score, whole", M.scoreOf({ Stat = "CurrencyEarned" }, d) == 1234)
	check(L .. "a missing counter is 0", M.scoreOf({ Stat = "Nope" }, d) == 0)
	check(L .. "@robux and @currency", M.scoreOf({ Stat = "@robux" }, d) == 99 and M.scoreOf({ Stat = "@currency" }, d) == 50)
	check(L .. "no save, no score", M.scoreOf({ Stat = "PlateSteps" }, nil) == nil)
	d.Counters.Big = 1e300
	check(L .. "capped at 2^53", M.scoreOf({ Stat = "Big" }, d) == 2 ^ 53)

	-- who stays off
	check(L .. "the owner is off", M.offBoards(7, 7, {}) and not M.offBoards(8, 7, {}))
	check(L .. "a hidden id is off (map or list)", M.offBoards(5, 0, { [5] = true }) and M.offBoards(6, 0, { 6 }))
	check(L .. "no owner id: nobody off by default", not M.offBoards(1, 0, {}))

	-- ranks
	local values = { 900, 500, 500, 100 }
	check(L .. "rank 1 for the top", M.rankIn(values, 1000, true) == 1)
	check(L .. "a tie shares the rank", M.rankIn(values, 500, true) == 2)
	check(L .. "below all, everything read", M.rankIn(values, 50, true) == 5)
	local r, atLeast = M.rankIn(values, 50, false)
	check(L .. "below all, more unread: #5+", r == 5 and atLeast)
	check(L .. "footer lines", M.youLine({ rank = 1204 }) == "Your rank: #1,204" and M.youLine({ rank = 1001, atLeast = true }) == "Your rank: #1,001+" and M.youLine({}) == "Not ranked yet")

	-- the attribute string
	local list = { { name = "Ann\tX", value = "5.2M", userId = 42 }, { name = "Bo", value = "40K", userId = 0 } }
	local back = M.decode(M.encode(list))
	check(L .. "encode / decode round trip", #back == 2 and back[1].name == "Ann X" and back[1].userId == 42 and back[2].value == "40K" and back[2].userId == 0)
	check(L .. "decode of junk is empty", #M.decode(nil) == 0 and #M.decode("") == 0)
	local big = {}
	for i = 1, 50 do
		big[i] = { name = "PlayerWithALongName" .. i, value = "999.9T", userId = 1000000000 + i }
	end
	check(L .. "a full top 50 fits one attribute", #M.encode(big) < 100000)

	-- mock rows: placeholders only (never a real face), falling values
	local mock = M.mockRows(50, 3)
	local falling, placeholder = true, true
	for i, row in mock do
		if i > 1 and row.Value > mock[i - 1].Value then
			falling = false
		end
		if row.UserId > 0 or not row.Placeholder then
			placeholder = false
		end
	end
	check(L .. "mock rows fall and are placeholders", #mock == 50 and falling and placeholder)
	check(L .. "value text", M.valueText(5200000) == "5.2M" or string.find(M.valueText(5200000), "5.2", 1, true) ~= nil)

	-- the posts stay inside the world layout's "posts" footprint (Shared/Core/World)
	local n = #C.enabled()
	local span = (n - 1) * C.Step.X + C.Size.X
	check(L .. "the posts fit their world footprint", span <= C.place.w and math.abs(C.Origin.X + (n - 1) / 2 * C.Step.X - C.place.x) < 1e-6, `{span} of {C.place.w}`)
end
