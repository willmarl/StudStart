--!nocheck
-- The FREE REWARDS chest's checks (ported from HarvestHex tools/checks/live_community's chest
-- half, the station from DinoDig's): the claim rules, once per account, the reward grants, Like
-- never pays, the group setting; no HUD entry; the station in the world (builds under its part
-- ceiling, inside its footprint with the plate, no coplanar faces, the claimed look) and the
-- plate (the attribute flips on and off, the window opens on the step on).
local roblox = require("@lune/roblox")
local Vector3, CFrame, Instance, Enum = roblox.Vector3, roblox.CFrame, roblox.Instance, roblox.Enum

-- every part the station may have (phones draw every part; the chest, its trims, the treasure,
-- the plate and its rim). It has 36 now.
local CEILING = 45

return function(ctx)
	local check, Loader, shared, fs, dir = ctx.check, ctx.Loader, ctx.shared, ctx.fs, ctx.dir
	local Save = Loader.require(shared.Core.Save)
	local RewardMath = Loader.require(shared.Core.RewardMath)
	local Game = Loader.require(shared.Config.Game)
	local Config = Loader.require(shared.Features.freerewards.FreeRewardsConfig)
	local FreeRewardsMath = Loader.require(shared.Features.freerewards.FreeRewardsMath)
	local FreeRewardsSave = Loader.require(shared.Features.freerewards.FreeRewardsSave)
	local T = "freerewards: "

	local d = Save.template(Save.fragments(shared.Features))
	check(T .. "save field in the template", type(d.FreeRewards) == "table" and d.FreeRewards.Claimed == false)
	check(T .. "sanitize: only a real true counts", FreeRewardsSave.sanitize({ Claimed = "yes" }).Claimed == false and FreeRewardsSave.sanitize({ Claimed = true }).Claimed == true)
	check(T .. "groupId is a number (the setting substituted)", type(Config.groupId) == "number")

	-- the rules
	check(T .. "a member may claim (a group set)", FreeRewardsMath.canClaim({ Claimed = false }, true, 123, false))
	check(T .. "not a member: join first", select(2, FreeRewardsMath.canClaim({ Claimed = false }, false, 123, false)) == "Join the group first")
	check(T .. "no group live: coming soon", select(2, FreeRewardsMath.canClaim({ Claimed = false }, true, 0, false)) == "Coming soon")
	check(T .. "no group in Studio: a simulated member may claim", FreeRewardsMath.canClaim({ Claimed = false }, true, 0, true))
	check(T .. "claimed: refused", select(2, FreeRewardsMath.canClaim({ Claimed = true }, true, 123, true)) == "Claimed")

	-- once per account, and it pays
	RewardMath.load(shared.Features)
	local before = d[Game.currency.key]
	local list = FreeRewardsMath.claim(d)
	check(T .. "the first claim returns the reward and marks it claimed", list == Config.reward and d.FreeRewards.Claimed == true)
	RewardMath.apply(d, list, { now = 1 })
	local paid = 0
	for _, r in Config.reward do
		if r.kind == "currency" then
			paid += r.amount
		end
	end
	check(T .. "the reward grants", d[Game.currency.key] - before == paid)
	check(T .. "a second claim gives nothing", FreeRewardsMath.claim(d) == nil)
	local kindsOk = #Config.reward > 0
	for _, r in Config.reward do
		if not RewardMath.has(r.kind) then
			kindsOk = false
		end
	end
	check(T .. "every reward is a known kind", kindsOk)

	-- Like is only an ask: the server never reads it, the window never sends it
	local server = fs.readFile(dir .. "/server/FreeRewardsService.luau")
	local window = fs.readFile(dir .. "/client/FreeRewardsWindow.luau")
	local client = fs.readFile(dir .. "/client/FreeRewardsClient.luau")
	check(T .. "the server never rewards a like", not string.find(server, "Like", 1, true) and not string.find(server, "liked", 1, true))
	check(T .. "the Like button sends nothing to the server", not string.find(window, "FireServer", 1, true))

	-- no top-right HUD entry (the station replaced it); the window stays
	local Features = Loader.require(shared.Core.Features)
	local manifest = Features.get("freerewards")
	local entries = {}
	for _, slot in { "nav", "liveops", "bottom", "currency" } do
		for _, h in Features.hud(slot) do
			if h.feature == "freerewards" or h.window == "freerewards" or h.badgeAttr == "FreeRewardsOpen" then
				table.insert(entries, `{slot}/{h.id}`)
			end
		end
	end
	check(T .. "no HUD entry opens the window or shows its badge (the station replaced it)", manifest ~= nil and #(manifest.hud or {}) == 0 and #entries == 0, table.concat(entries, ", "))
	check(T .. "the window stays (manifest windows.freerewards)", manifest ~= nil and manifest.windows and manifest.windows.freerewards == "FreeRewardsWindow")

	------------------------------------------------------------------------ the station
	local World = Loader.require(shared.Core.World)
	local FreeStation = Loader.require(shared.Features.freerewards.FreeStation)
	local floor = World.floorY
	local raw = ctx.Gen.loadManifest(dir .. "/feature.luau")
	local fp = nil
	for _, f in raw.world or {} do
		if f.id == "station" then
			fp = f
		end
	end
	check(T .. "the manifest's world footprint is the station's (FreeStation.FOOTPRINT)", fp ~= nil and fp.w == FreeStation.FOOTPRINT.w and fp.d == FreeStation.FOOTPRINT.d, fp and `{fp.w} x {fp.d}`)
	local place = World.place("freerewards", "station")
	check(T .. "the station has its generated place (the world layout)", place ~= nil)
	place = place or FreeStation.place()

	local folder = FreeStation.build()
	local station = folder:FindFirstChild("Station")
	local pad = folder:FindFirstChild("Pad")
	local parts = {}
	for _, x in folder:GetDescendants() do
		if x:IsA("BasePart") then
			table.insert(parts, x)
		end
	end
	check(T .. `the station builds within {CEILING} parts (plate included)`, #parts > 0 and #parts <= CEILING, #parts)

	-- a part's world box (turned parts included; the check's parts carry CFrame, not Position)
	local function box(p: any): (any, any)
		local cf, s = p.CFrame, p.Size / 2
		local e = Vector3.new(
			math.abs(cf.RightVector.X) * s.X + math.abs(cf.UpVector.X) * s.Y + math.abs(cf.LookVector.X) * s.Z,
			math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z,
			math.abs(cf.RightVector.Z) * s.X + math.abs(cf.UpVector.Z) * s.Y + math.abs(cf.LookVector.Z) * s.Z
		)
		return cf.Position - e, cf.Position + e
	end

	-- the footprint holds every part, the plate and its rim included (the layout keeps the
	-- footprint clear of everything else, so this keeps the station clear too)
	local out = {}
	for _, p in parts do
		local lo, hi = box(p)
		if lo.X < place.x - place.w / 2 - 1e-3 or hi.X > place.x + place.w / 2 + 1e-3 or lo.Z < place.z - place.d / 2 - 1e-3 or hi.Z > place.z + place.d / 2 + 1e-3 or lo.Y < floor - 1 then
			table.insert(out, string.format("%s %.2f,%.2f..%.2f,%.2f", p.Name, lo.X, lo.Z, hi.X, hi.Z))
		end
	end
	check(T .. "every part of the station and its plate stays inside the footprint", #out == 0, table.concat(out, "; ", 1, math.min(#out, 4)))
	local rim = folder:FindFirstChild("PadRim")
	check(T .. "the plate (and its rim) is built at FreeStation.padCFrame, in the footprint, in front of the chest", pad ~= nil and rim ~= nil and (pad.CFrame.Position - FreeStation.padCFrame().Position).Magnitude < 1e-4 and pad.CFrame.Position.Z > place.z)

	-- nothing of the station stands on its plate; only the plinth, the chest and its lid collide
	local onIt, solid = {}, {}
	local plo, phi = box(pad)
	for _, p in station:GetDescendants() do
		if p:IsA("BasePart") then
			local lo, hi = box(p)
			if lo.Y < floor + 8 and hi.X > plo.X and lo.X < phi.X and hi.Z > plo.Z and lo.Z < phi.Z then
				table.insert(onIt, p.Name)
			end
			if p.CanCollide then
				solid[p.Name] = true
			end
		end
	end
	check(T .. "nothing of the station stands on its plate", #onIt == 0, table.concat(onIt, ", "))
	local extra = {}
	for name in solid do
		if name ~= "Plinth" and name ~= "PlinthCap" and name ~= "Chest" and name ~= "Lid" then
			table.insert(extra, name)
		end
	end
	check(T .. "only the plinth, the chest and the lid collide (the detail is visual)", solid.Plinth and solid.Chest and #extra == 0, table.concat(extra, ", "))

	-- no two flat faces in one plane (z-fighting): Shared/Core/Coplanar over the whole build
	local okC, Coplanar = pcall(function()
		return Loader.require(shared.Core.Coplanar)
	end)
	check(T .. "Shared/Core/Coplanar is in the game (older games: copy it from StudStart's template/src/shared/Core)", okC and Coplanar ~= nil)
	if okC and Coplanar then
		local hits = Coplanar.scan(folder, { floorY = floor })
		check(T .. `no coplanar faces in the station and its plate (z-fighting; {#parts} parts)`, #hits == 0, table.concat(hits, "; ", 1, math.min(#hits, 4)))
		-- self-test: a gold strip laid flush on the chest's front IS caught
		local chest = station:FindFirstChild("Chest")
		local flush = Instance.new("Part")
		flush.Name = "FlushStrip"
		flush.Size = Vector3.new(2, 0.5, 0.2)
		flush.CFrame = chest.CFrame * CFrame.new(0, 0, chest.Size.Z / 2 - 0.1)
		flush.Color = FreeStation.Colors.Gold
		flush.Material = Enum.Material.SmoothPlastic
		flush.Parent = station
		check(T .. "self-test: a strip flush with the chest's front is caught", #Coplanar.scan(folder, { floorY = floor }) > 0)
		flush:Destroy()
	end

	-- every placed thing touches the floor (no sinking, no floating): Shared/Core/Ground over the
	-- build's children (the station, the plate, its rim)
	local okG, Ground = pcall(function()
		return Loader.require(shared.Core.Ground)
	end)
	check(T .. "Shared/Core/Ground is in the game (older games: copy it from StudStart's template/src/shared/Core)", okG and Ground ~= nil)
	if okG and Ground then
		local hits = Ground.scan(folder, { floorY = floor })
		check(T .. "the station, the plate and its rim stand on the floor (no sinking, no floating)", #hits == 0, table.concat(hits, "; ", 1, math.min(#hits, 4)))
		-- self-test: the station lifted half a stud IS caught, and sunk half a stud too
		-- (Lune's Model has no PivotTo: move its parts)
		local function lift(dy: number)
			for _, p in station:GetDescendants() do
				if p:IsA("BasePart") then
					p.CFrame = p.CFrame + Vector3.new(0, dy, 0)
				end
			end
		end
		lift(0.5)
		local up = Ground.scan(folder, { floorY = floor })
		lift(-1)
		local down = Ground.scan(folder, { floorY = floor })
		lift(0.5)
		check(T .. "self-test: the station 0.5 up floats, 0.5 down sinks", #up == 1 and string.find(up[1], "floating", 1, true) ~= nil and #down == 1 and string.find(down[1], "sinking", 1, true) ~= nil, `{table.concat(up, "; ")} | {table.concat(down, "; ")}`)
	end

	-- the named mounts where a mesh may swap in later
	local have = {}
	for _, x in folder:GetDescendants() do
		if x:IsA("Attachment") then
			have[x.Name] = true
		end
	end
	local missing = {}
	for _, a in FreeStation.ATTACHMENTS do
		if not have[a] then
			table.insert(missing, a)
		end
	end
	check(T .. "the station's named attachments", #missing == 0, table.concat(missing, ", "))

	-- the look: unclaimed it glows (the heap, the lid's inside, the mounds, the light, the
	-- sparkles, the badge); claimed none of it and the label says "Claimed"; and back (a reset)
	local badge = folder:FindFirstChild("FreeBadge", true)
	local label = folder:FindFirstChild("FreeLabel", true)
	local function sub(): string?
		local row = label and label:FindFirstChild("sub")
		local t = row and row:FindFirstChild("Text")
		return t and t.Text
	end
	local glowing = 0
	for _, x in folder:GetDescendants() do
		if x:GetAttribute(FreeStation.GLOW) then
			glowing += 1
		end
	end
	local lit0, sub0 = FreeStation.isLit(folder), sub()
	FreeStation.setClaimed(folder, true)
	local lit1, sub1, badge1 = FreeStation.isLit(folder), sub(), badge ~= nil and badge.Enabled
	local neon = 0
	for _, p in parts do
		if p.Material == Enum.Material.Neon then
			neon += 1
		end
	end
	FreeStation.setClaimed(folder, false)
	local lit2, sub2 = FreeStation.isLit(folder), sub()
	check(T .. `built unclaimed: glowing ({glowing} parts, light, sparkles), the badge on, "{Config.text.station.sub}"`, lit0 and glowing >= 5 and sub0 == Config.text.station.sub, sub0)
	check(T .. "claimed: no glow, no neon, the badge off, the label says Claimed", not lit1 and neon == 0 and badge ~= nil and badge1 == false and sub1 == Config.text.station.claimed, `{sub1}, lit {lit1}, neon {neon}, badge {badge1}`)
	check(T .. "unclaimed again (a reset): it glows again", lit2 and sub2 == Config.text.station.sub, sub2)
	folder:Destroy()

	------------------------------------------------------------------------ the plate
	local c = FreeStation.padCFrame().Position
	local half = FreeStation.PAD.size / 2
	check(T .. "the plate: a root over it counts, beside it or high over it doesn't", FreeStation.onPad(c + Vector3.new(0, 3, 0)) and FreeStation.onPad(c + Vector3.new(half - 0.5, 3, -(half - 0.5))) and not FreeStation.onPad(c + Vector3.new(half + 1, 3, 0)) and not FreeStation.onPad(c + Vector3.new(0, 3, half + 1)) and not FreeStation.onPad(c + Vector3.new(0, 12, 0)))
	-- the attribute flips (FreeStation.sync is the server poll's body), on a stand-in player
	local player = Instance.new("Folder")
	local A = FreeStation.PAD_ATTR
	local s1 = FreeStation.sync(player, c + Vector3.new(0, 3, 0))
	local on1 = player:GetAttribute(A)
	local s2 = FreeStation.sync(player, c + Vector3.new(1, 3, 1))
	local s3 = FreeStation.sync(player, c + Vector3.new(0, 3, half + 4))
	local on3 = player:GetAttribute(A)
	FreeStation.sync(player, c + Vector3.new(0, 3, 0))
	local s4 = FreeStation.sync(player, nil)
	check(T .. "the plate's attribute flips: on when the root steps on, unchanged while it stays, off when it steps off or has no character", s1 and on1 == true and s2 == false and s3 and on3 == false and s4 and player:GetAttribute(A) == false)
	-- the client's edge: open on the step on, close on the step off only while ours is open
	local E = FreeStation.edge
	check(T .. "the plate opens the window on the step on and closes only its own on the step off", E(false, true, false) == "open" and E(true, false, true) == "close" and E(true, false, false) == nil and E(true, true, true) == nil and E(false, false, true) == nil)

	-- the wiring: the server builds the station and polls the plate; the client opens the window
	-- from it and shows the claimed look; the window flags itself open
	local function has(src: string, s: string): boolean
		return string.find(src, s, 1, true) ~= nil
	end
	check(T .. "the server builds the station and polls the plate (FreeStation.sync)", has(server, "FreeStation.build().Parent = workspace") and has(server, "FreeStation.sync(player,") and has(server, 'player:SetAttribute("FreeRewardsClaimed", claimed)'))
	check(T .. "the client opens the window from the plate (FreeStation.edge) and dims its own view once claimed", has(client, "GetAttributeChangedSignal(FreeStation.PAD_ATTR)") and has(client, "FreeStation.edge(was, now, FreeRewardsState.open)") and has(client, 'ctx.App.open("freerewards")') and has(client, "FreeStation.setClaimed(folder, claimed)") and has(window, "FreeRewardsState.open = true"))
	local _ = CFrame
end
