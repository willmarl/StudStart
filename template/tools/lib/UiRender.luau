--!nocheck
--[[
	Renders the game's UI in Lune (no Studio): the HUD (Core/UI/App's Root), every core window and
	every installed feature's windows, through StudKit's React stand-in (tools/lib/reactstub:
	function components run once with their hooks' first values; effects don't run). A runtime
	error in a render path (a nil index, a bad prop, a missing module) fails the check, on a PC and
	on a phone, before anyone opens Studio.

	Module paths follow default.project.json: ReplicatedStorage.Shared = src/shared (+ Game =
	src/game/shared, Features.<id> = src/features/<id>/shared), the client = src/client (+ Game,
	Features.<id>/client). Anything else (Remotes, PlayerGui...) is an inert stub.

	  local R = UiRender.new()
	  R.client("Core/UI/ShopWindow") -> the module;  R.render(element, "desktop" | "phone") -> (tree, err)
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Stub = require("./reactstub")

local UiRender = {}

function UiRender.new(save: any?)
	local React = Stub.react()
	local g = Stub.globals()
	local cache = {}
	local signal = {}
	function signal.Connect()
		return { Disconnect = function() end }
	end
	signal.Once = signal.Connect
	signal.Wait = function() end

	-- an inert instance: any member is a signal, a no-op method or another inert instance
	local function inert(name)
		return setmetatable({ Name = name }, {
			__index = function(self, k)
				if k == "OnClientEvent" or k == "OnServerEvent" or k == "Changed" or k == "AttributeChanged" or k == "ChildAdded" then
					return signal
				elseif k == "InvokeServer" then
					return function()
						return { Ok = true }
					end
				elseif k == "FireServer" or k == "Destroy" then
					return function() end
				elseif k == "WaitForChild" or k == "FindFirstChild" then
					return function(_, child)
						return inert(child)
					end
				elseif k == "GetAttribute" then
					return function()
						return nil
					end
				elseif k == "GetAttributes" or k == "GetChildren" or k == "GetDescendants" then
					return function()
						return {}
					end
				end
				return nil
			end,
		})
	end

	-- logical path -> file on disk (the project file's mapping)
	local function disk(parts: { string }): string?
		local root = parts[1]
		local rest = table.move(parts, 2, #parts, 1, {})
		local base
		if root == "Shared" then
			if rest[1] == "Game" then
				base = "src/game/shared"
				table.remove(rest, 1)
			elseif rest[1] == "Features" and rest[2] then
				base = `src/features/{rest[2]}/shared`
				table.remove(rest, 1)
				table.remove(rest, 1)
			else
				base = "src/shared"
			end
		elseif root == "Client" then
			if rest[1] == "Game" then
				base = "src/game/client"
				table.remove(rest, 1)
			elseif rest[1] == "Features" and rest[2] then
				base = `src/features/{rest[2]}/client`
				table.remove(rest, 1)
				table.remove(rest, 1)
			else
				base = "src/client"
			end
		else
			return nil
		end
		local path = base .. (if #rest > 0 then "/" .. table.concat(rest, "/") else "")
		return path
	end

	local loadModule
	local function node(parts: { string })
		return setmetatable({ __parts = parts }, {
			__index = function(self, k)
				local p = rawget(self, "__parts")
				if k == "Parent" then
					local up = table.clone(p)
					table.remove(up)
					return node(up)
				elseif k == "WaitForChild" or k == "FindFirstChild" then
					return function(_, child)
						if p[1] == "RS" then
							return node({ child }) -- (RS.Shared -> the "Shared" root, RS.Packages)
						end
						local c = table.clone(p)
						table.insert(c, child)
						local d = disk(c)
						local exists = c[1] == "Packages"
							or (c[2] == "Features" and #c == 2)
							or (c[2] == "Features" and #c == 3 and fs.isDir(`src/features/{c[3]}/{if c[1] == "Shared" then "shared" else "client"}`))
							or (d ~= nil and (fs.isFile(d .. ".luau") or fs.isDir(d)))
						if exists then
							return node(c)
						end
						if k == "FindFirstChild" then
							return nil
						end
						return inert(child)
					end
				elseif k == "Name" then
					return p[#p]
				end
				local c = table.clone(p)
				table.insert(c, k)
				return node(c)
			end,
		})
	end

	local players = {
		LocalPlayer = setmetatable({ UserId = 1, Name = "Player", DisplayName = "Player" }, {
			__index = function(_, k)
				if k == "GetAttributes" then
					return function()
						return {}
					end
				elseif k == "GetAttribute" then
					return function()
						return nil
					end
				elseif k == "AttributeChanged" then
					return signal
				elseif k == "WaitForChild" or k == "FindFirstChild" then
					return function(_, child)
						return inert(child)
					end
				end
				return nil
			end,
		}),
	}
	local runService = { IsStudio = function()
		return true
	end, IsServer = function()
		return false
	end, IsClient = function()
		return true
	end, Heartbeat = signal, RenderStepped = signal }
	local baseGame = g.game
	local game = {
		GetService = function(_, name)
			if name == "ReplicatedStorage" then
				return node({ "RS" })
			elseif name == "Players" then
				return setmetatable(players, { __index = function()
					return signal
				end })
			elseif name == "RunService" then
				return runService
			end
			return baseGame:GetService(name)
		end,
	}


	local env = {
		Color3 = roblox.Color3,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		NumberRange = roblox.NumberRange,
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Rect = roblox.Rect,
		Font = roblox.Font,
		Enum = roblox.Enum,
		game = game,
		Instance = g.Instance,
		task = g.task,
		workspace = g.workspace,
		TweenInfo = g.TweenInfo,
		warn = function() end,
	}

	function loadModule(parts)
		local logical = parts
		if parts[1] == "Packages" then
			return { React = React, ReactRoblox = {} }
		end
		local key = table.concat(logical, "/")
		if cache[key] ~= nil then
			return cache[key]
		end
		if key == "Shared/UI/StudKit/Packages" then
			cache[key] = { React = React, ReactRoblox = { createRoot = function()
				return { render = function() end }
			end } }
			return cache[key]
		end
		local file = disk(logical)
		assert(file and fs.isFile(file .. ".luau"), "module not found: " .. tostring(file) .. " (" .. key .. ")")
		local moduleEnv = table.clone(env)
		moduleEnv.script = node(logical)
		moduleEnv.require = function(p)
			return loadModule(rawget(p, "__parts"))
		end
		local fn = luau.load(luau.compile(fs.readFile(file .. ".luau")), { debugName = file, environment = moduleEnv })
		local result = fn()
		cache[key] = result
		return result
	end

	-- shared nodes created by `node({"RS", ...})` start with "RS"; client ones with "Client"
	local R = { React = React, Stub = Stub }

	function R.shared(path: string): any
		local parts = { "Shared" }
		for p in string.gmatch(path, "[^/]+") do
			table.insert(parts, p)
		end
		return loadModule(parts)
	end

	function R.client(path: string): any
		local parts = { "Client" }
		for p in string.gmatch(path, "[^/]+") do
			table.insert(parts, p)
		end
		return loadModule(parts)
	end

	local DEVICES = {
		desktop = { viewport = roblox.Vector2.new(1920, 1080), touch = false },
		phone = { viewport = roblox.Vector2.new(844, 390), touch = true },
	}
	-- Provider.useScale()'s value for a device ("desktop" | "phone")
	function R.scaleFor(device: string): any
		local Theme = R.shared("UI/StudKit/Core/Theme")
		local Scale = R.shared("UI/StudKit/Core/Scale")
		local d = DEVICES[device]
		local s = Scale.compute(d.viewport, d.touch)
		return {
			scale = s,
			touch = d.touch,
			device = Scale.device(d.viewport, d.touch),
			viewport = d.viewport,
			design = Scale.designSize(d.viewport, s),
			safe = Scale.safeRect(d.viewport, s, 58, nil, { left = 18, top = 12, right = 18, bottom = 18 }),
			zones = if d.touch then Scale.touchZones(d.viewport, s, Theme.layout) else nil,
			topbarLeft = 260,
		}
	end

	function R.render(element: any, device: string): (any, string?)
		local Provider = R.shared("UI/StudKit/Core/Provider")
		local Theme = R.shared("UI/StudKit/Core/Theme")
		Provider.ThemeContext.current = Theme.build("Toy")
		Provider.ScaleContext.current = R.scaleFor(device)
		local ok, tree = pcall(Stub.render, element)
		Provider.ThemeContext.current = nil
		Provider.ScaleContext.current = nil
		if not ok then
			return nil, tostring(tree)
		end
		return tree, nil
	end

	return R
end

return UiRender
