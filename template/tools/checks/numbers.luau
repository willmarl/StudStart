--!nocheck
--[[
	The one number style (StudKit STYLE rule 8, the vault's UI rules): whole numbers with commas
	below 10,000 ("1,900", never "1.9k"), uppercase suffixes from 10,000 with one decimal at most
	("10K", "12.3K", "10.3M"); money never shows cents. Every number label reads Format.short
	(counters, multipliers) or Format.money (currency: the HUD, "+$" pops, prices, toasts).
]]

return function(ctx)
	local check, Loader, shared = ctx.check, ctx.Loader, ctx.shared
	local Format = Loader.require(shared.UI.StudKit.Core.Format)
	local N = "numbers: "
	local cases = {
		{ 999, "999" },
		{ 1900, "1,900" },
		{ 9999, "9,999" },
		{ 9999.6, "10K" },
		{ 10000, "10K" },
		{ 12345, "12.3K" },
		{ 991020, "991K" },
		{ 999999, "999.9K" },
		{ 10310000, "10.3M" },
		{ 1e9, "1B" },
		{ 1.2e9, "1.2B" },
		{ 2.21, "2" },
		{ 382.38, "382" },
		{ 1110.37, "1,110" },
		{ 0.4, "0" },
		{ -1900, "-1,900" },
	}
	for _, c in cases do
		local got = Format.money(c[1])
		check(N .. `money({c[1]}) = {c[2]}`, got == c[2], got)
	end
	-- short keeps a fraction only below 1,000 (multipliers: "x1.25"), never a lowercase suffix
	check(N .. "short(1.25) = 1.25 (multipliers)", Format.short(1.25) == "1.25", Format.short(1.25))
	check(N .. "short(1900) = 1,900", Format.short(1900) == "1,900", Format.short(1900))
	check(N .. "short(12345) = 12.3K", Format.short(12345) == "12.3K", Format.short(12345))
	for _, n in { 1234.5, 12500, 7.42e6, 3.3e9 } do
		local s = Format.short(n)
		check(N .. `short({n}) has no lowercase suffix`, not string.find(s, "%d[kmbt]$"), s)
	end
end
