--!nocheck
-- tools/lib/reactstub.luau
-- A tiny stand-in for React-lua and the Roblox services, so `lune run check` can render every kit
-- component to a tree of host elements (a "shallow-deep" render: function components run once with
-- their hooks' initial values, effects don't run). Tests then look for texts, sizes and props, and
-- any runtime error in a render path (a nil index, a bad prop) fails the check in both presets.

local roblox = require("@lune/roblox")

local Stub = {}

-- Bindings: map() runs eagerly on the current value.
local function binding(value)
	local b = { __binding = true, value = value }
	function b.getValue(self)
		return self.value
	end
	function b.map(self, fn)
		return binding(fn(self.value))
	end
	return b
end
Stub.binding = binding

function Stub.react()
	local React = {}
	React.Fragment = "Fragment"
	React.None = setmetatable({}, { __tostring = function()
		return "None"
	end })
	React.Event = setmetatable({}, { __index = function(_, k)
		return "Event." .. k
	end })
	React.Change = setmetatable({}, { __index = function(_, k)
		return "Change." .. k
	end })
	React.Tag = "Tag"

	function React.createElement(t, props, children)
		assert(t ~= nil, "createElement with a nil component")
		local p = if props then table.clone(props) else {}
		-- like React: `key` and `ref` never reach the component
		local key = p.key
		p.key = nil
		p.ref = nil
		if children ~= nil then
			p.children = children
		end
		return { __element = true, type = t, props = p, key = key }
	end
	function React.cloneElement(el, props)
		local p = table.clone(el.props)
		for k, v in props or {} do
			p[k] = v
		end
		return { __element = true, type = el.type, props = p }
	end
	function React.createContext(default)
		local ctx = { default = default, current = nil }
		ctx.Provider = { __provider = ctx }
		return ctx
	end
	function React.useContext(ctx)
		if ctx.current ~= nil then
			return ctx.current
		end
		return ctx.default
	end
	function React.useState(init)
		local v = if type(init) == "function" then init() else init
		return v, function() end
	end
	function React.useReducer(_, init)
		return init, function() end
	end
	function React.useBinding(v)
		return binding(v), function() end
	end
	React.createBinding = React.useBinding
	function React.joinBindings(map)
		local values = {}
		for k, b in map do
			values[k] = b.value
		end
		return binding(values)
	end
	function React.useRef(v)
		return { current = v }
	end
	React.createRef = function()
		return { current = nil }
	end
	function React.useEffect() end
	React.useLayoutEffect = React.useEffect
	function React.useMemo(fn)
		return fn()
	end
	function React.useCallback(fn)
		return fn
	end
	-- like React-lua: memo returns a wrapper object (not a function), so a render path that
	-- calls a memoized component directly, or a module that returns one, is exercised here
	function React.memo(component, compare)
		assert(type(component) == "function", "React.memo of a non-function")
		return { __memo = true, type = component, compare = compare }
	end
	return React
end

-- Roblox globals for the sandbox: services, Instance.new, task, workspace, TweenInfo.
function Stub.globals(now: number?)
	local signal = {}
	function signal.Connect()
		return { Disconnect = function() end }
	end
	signal.Once = signal.Connect
	local function service(extra)
		local s = setmetatable(extra or {}, {
			__index = function(_, k)
				-- any unknown member is a signal-ish table or a no-op method
				return signal
			end,
		})
		return s
	end
	local services = {
		UserInputService = service({
			InputBegan = signal,
			InputEnded = signal,
			InputChanged = signal,
			TouchEnabled = false,
			KeyboardEnabled = true,
			GetLastInputType = function()
				return roblox.Enum.UserInputType.MouseMovement
			end,
			GetMouseLocation = function()
				return roblox.Vector2.new(0, 0)
			end,
		}),
		TweenService = service({
			Create = function()
				return { Play = function() end, Cancel = function() end, Completed = signal }
			end,
			GetValue = function(_, a)
				return a
			end,
		}),
		RunService = service({ Heartbeat = signal, RenderStepped = signal }),
		GuiService = service({ ReducedMotionEnabled = false }),
		SoundService = service({ PlayLocalSound = function() end }),
		Players = service({
			LocalPlayer = { UserId = 1, Name = "Player", DisplayName = "Player" },
			GetUserThumbnailAsync = function()
				return "rbxthumb://type=AvatarHeadShot&id=1&w=150&h=150", true
			end,
		}),
		ReplicatedStorage = service({}),
	}
	local game = {
		GetService = function(_, name)
			return services[name] or service({})
		end,
	}
	local Instance = {
		new = function(class)
			return setmetatable({ ClassName = class }, {
				__index = function(_, k)
					if k == "Destroy" or k == "Play" or k == "Stop" then
						return function() end
					end
					return nil
				end,
			})
		end,
	}
	local task = {
		delay = function()
			return {}
		end,
		spawn = function() end,
		defer = function() end,
		cancel = function() end,
		wait = function()
			return 0
		end,
	}
	local workspace = {
		CurrentCamera = { ViewportSize = roblox.Vector2.new(1920, 1080), GetPropertyChangedSignal = function()
			return signal
		end },
		GetServerTimeNow = function()
			return now or 1700000000
		end,
	}
	local TweenInfo = {
		new = function(...)
			return { __tweenInfo = true, args = { ... } }
		end,
	}
	return { game = game, Instance = Instance, task = task, workspace = workspace, TweenInfo = TweenInfo }
end

--------------------------------------------------------------------------------
-- Render
--------------------------------------------------------------------------------

local renderChildren

-- render(element) -> host tree { type, props, children = { [key] = node } } or nil
local function render(el)
	if el == nil or el == false or el == true then
		return nil
	end
	if type(el) ~= "table" then
		return nil
	end
	if not el.__element then
		-- a children map
		return { type = "Fragment", props = {}, children = renderChildren(el) }
	end
	local t = el.type
	if type(t) == "function" then
		return render(t(el.props))
	end
	if type(t) == "table" and t.__memo then
		return render(t.type(el.props))
	end
	if t == "Fragment" then
		return { type = "Fragment", props = el.props, children = renderChildren(el.props.children) }
	end
	if type(t) == "table" and t.__provider then
		local ctx = t.__provider
		local old = ctx.current
		ctx.current = el.props.value
		local kids = renderChildren(el.props.children)
		ctx.current = old
		return { type = "Fragment", props = {}, children = kids }
	end
	assert(type(t) == "string", "unknown element type " .. tostring(t))
	return { type = t, props = el.props, children = renderChildren(el.props.children) }
end

function renderChildren(children)
	local out = {}
	if children == nil then
		return out
	end
	if type(children) == "table" and children.__element then
		out[1] = render(children)
		return out
	end
	if type(children) == "table" then
		for k, v in children do
			out[k] = render(v)
		end
	end
	return out
end
Stub.render = render

-- walk(tree, fn(node)) over host nodes (fragments are passed through)
function Stub.walk(node, fn)
	if node == nil then
		return
	end
	if node.type ~= "Fragment" then
		fn(node)
	end
	for _, child in node.children or {} do
		Stub.walk(child, fn)
	end
end

local function textOf(v)
	if type(v) == "table" and v.__binding then
		return v.value
	end
	return v
end

-- every Text shown (TextLabel / TextBox / TextButton), skipping the drop copies of stroked text
function Stub.texts(tree)
	local out = {}
	Stub.walk(tree, function(n)
		local t = textOf(n.props.Text)
		if (n.type == "TextLabel" or n.type == "TextBox") and type(t) == "string" and t ~= "" then
			if n.props.ZIndex ~= 1 or n.type == "TextBox" then
				table.insert(out, t)
			end
		end
		local p = textOf(n.props.PlaceholderText)
		if n.type == "TextBox" and type(p) == "string" and p ~= "" then
			table.insert(out, p)
		end
	end)
	return out
end

function Stub.hasText(tree, text): boolean
	for _, t in Stub.texts(tree) do
		if t == text or string.find(t, text, 1, true) then
			return true
		end
	end
	return false
end

function Stub.count(tree, pred): number
	local n = 0
	Stub.walk(tree, function(node)
		if pred(node) then
			n += 1
		end
	end)
	return n
end

function Stub.find(tree, pred)
	local found = nil
	Stub.walk(tree, function(node)
		if found == nil and pred(node) then
			found = node
		end
	end)
	return found
end

return Stub
