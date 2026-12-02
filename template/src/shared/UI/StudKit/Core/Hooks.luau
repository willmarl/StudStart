-- StudKit/Core/Hooks
-- Cheap-render helpers for HUDs that sit on top of game state (attributes, a pushed save):
--   Hooks.useAttributes(instance, names) -> { [name]: value }
--       re-renders ONLY when one of `names` changes on `instance` (not on every attribute:
--       HP regen writes an attribute ~5x a second, and a whole-HUD re-render costs ~20 ms)
--   Hooks.same(a, b) -> boolean     deep equality for plain data (save slices, prop tables)
--   Hooks.memo(component, eq?)      React.memo with a shallow prop compare (a plain function
--                                   when the React in use has no memo: the Lune stand-in)
--   Hooks.shallowEqual(a, b)
-- Rule of thumb: a component subscribes to the few values it draws and nothing else; a
-- parent never subscribes on behalf of its children.

local React = require(script.Parent.Parent.Packages).React

local Hooks = {}

-- deep equality for plain data (numbers, strings, booleans, tables of them); cycles not expected
local function same(a: any, b: any, depth: number?): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	local d = depth or 0
	if d > 8 then
		return false
	end
	for k, v in a do
		if not same(v, b[k], d + 1) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end
Hooks.same = same

function Hooks.shallowEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in a do
		if b[k] ~= v then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- React.memo(component) with a shallow prop compare. React-lua's memo compares props with
-- `==` per key, which is by value for UDim2 / Color3 / Vector2 (so a re-created Position is
-- "the same"); a fresh table or closure is not, so pass stable ones (useMemo / useCallback).
function Hooks.memo(component: any, eq: ((any, any) -> boolean)?): any
	local memo = (React :: any).memo
	if type(memo) ~= "function" then
		return component
	end
	return memo(component, eq)
end

local function snapshot(instance: Instance, names: { string }): { [string]: any }
	local out = {}
	for _, n in names do
		out[n] = instance:GetAttribute(n)
	end
	return out
end

-- the attributes `names` of `instance`, re-rendering only when one of them changes
function Hooks.useAttributes(instance: Instance, names: { string }): { [string]: any }
	local key = table.concat(names, "\0")
	local attrs, setAttrs = React.useState(function()
		return snapshot(instance, names)
	end)
	React.useEffect(function()
		local watch = {}
		for _, n in names do
			watch[n] = true
		end
		local function refresh(name: string?)
			setAttrs(function(old)
				if name then
					local v = instance:GetAttribute(name)
					if old[name] == v then
						return old
					end
					local n = table.clone(old)
					n[name] = v
					return n
				end
				local now = snapshot(instance, names)
				return if same(old, now) then old else now
			end)
		end
		local conn = instance.AttributeChanged:Connect(function(name: string)
			if watch[name] then
				refresh(name)
			end
		end)
		refresh(nil) -- (anything that changed between the first render and this effect)
		return function()
			conn:Disconnect()
		end
	end, { instance, key } :: { any })
	return attrs
end

return Hooks
