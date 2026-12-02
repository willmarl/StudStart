-- StudKit/Primitives/ModelView
-- A 3D model rendered in a ViewportFrame: item art for cards, nav buttons and reward reveals
-- (a pet, a vehicle, a crate) straight from the game's own models, no screenshots to upload.
-- The camera frames the model's bounding box tightly for the chosen angle (Core/Geometry),
-- so any model size fills the box the same way. Static by default (a ViewportFrame only
-- re-renders when something in it moves); `spin` turns the camera slowly (reduced motion:
-- static). Pass it as an `icon` / `image` anywhere the kit takes one (Icon renders elements).

local Packages = require(script.Parent.Parent.Packages)
local React = Packages.React
local Motion = require(script.Parent.Parent.Core.Motion)
local Geometry = require(script.Parent.Parent.Core.Geometry)

local e = React.createElement

local function boundsOf(object: Instance): (CFrame, Vector3)
	if object:IsA("Model") then
		return object:GetBoundingBox()
	elseif object:IsA("BasePart") then
		return object.CFrame, object.Size
	end
	return CFrame.new(), Vector3.one
end

--[[
	props:
	  model         Model / BasePart (cloned once per mount) or function() -> Model (called once)
	  key           rebuild only when this changes (pass it when `model` is an inline function;
	                without a key the model is rebuilt whenever `model` is a new value)
	  yaw, pitch    degrees (default 35 / 18): yaw 0 = the model's front (-Z)
	  fov           default 30
	  fill          share of the view the model fills (default 0.9)
	  focus         Vector3 offset added to the box centre
	  spin          degrees per second (default 0 = static)
	  ambient, lightColor, lightDirection
	  tint, transparency   ImageColor3 / ImageTransparency (black tint = silhouette)
	  Size, Position, AnchorPoint, ZIndex, LayoutOrder, Rotation, Visible
]]
local function ModelView(props: any)
	local viewportRef = React.useRef(nil)
	local state = React.useRef({ camera = nil :: Camera?, centre = Vector3.zero, dist = 1 })
	local yaw = props.yaw or 35
	local pitch = props.pitch or 18
	local fov = props.fov or 30

	React.useEffect(function()
		local vp = viewportRef.current
		if not vp then
			return nil
		end
		local source = props.model
		local ok, made = pcall(function()
			if type(source) == "function" then
				return source()
			end
			return source and source:Clone()
		end)
		if not ok or typeof(made) ~= "Instance" then
			if not ok then
				warn("StudKit ModelView: building the model failed: " .. tostring(made))
			end
			return nil
		end
		local model = made :: Instance
		for _, d in model:GetDescendants() do
			-- lights and particles don't render in a viewport; scripts must never run from UI art
			if d:IsA("Light") or d:IsA("ParticleEmitter") or d:IsA("BaseScript") then
				d:Destroy()
			end
		end
		model.Parent = vp
		local cf, size = boundsOf(model)
		local centre = cf.Position + (props.focus or Vector3.zero)
		local look = Geometry.lookDirection(yaw, pitch)
		local dist = Geometry.fitDistance(size, look, fov, 1, props.fill)
		local camera = Instance.new("Camera")
		camera.FieldOfView = fov
		camera.CFrame = CFrame.lookAt(centre - look * dist, centre)
		camera.Parent = vp
		vp.CurrentCamera = camera
		state.current = { camera = camera, centre = centre, dist = dist }
		return function()
			state.current = { camera = nil, centre = Vector3.zero, dist = 1 }
			model:Destroy()
			camera:Destroy()
		end
	end, { if props.key ~= nil then props.key else props.model, yaw, pitch, fov, props.fill } :: { any })

	local spin = props.spin or 0
	Motion.useFrame(function(_, now)
		local st = state.current
		if st.camera then
			local look = Geometry.lookDirection(yaw + (now * spin) % 360, pitch)
			st.camera.CFrame = CFrame.lookAt(st.centre - look * st.dist, st.centre)
		end
	end, spin ~= 0 and not Motion.reduced())

	return e("ViewportFrame", {
		ref = viewportRef,
		Size = props.Size or UDim2.fromOffset(128, 128),
		Position = props.Position,
		AnchorPoint = props.AnchorPoint,
		ZIndex = props.ZIndex,
		LayoutOrder = props.LayoutOrder,
		Rotation = props.Rotation,
		Visible = props.Visible,
		BackgroundTransparency = 1,
		Ambient = props.ambient or Color3.fromRGB(175, 175, 180),
		LightColor = props.lightColor or Color3.new(1, 1, 1),
		LightDirection = props.lightDirection or Vector3.new(-0.5, -1, -0.6),
		ImageColor3 = props.tint or Color3.new(1, 1, 1),
		ImageTransparency = props.transparency or 0,
	})
end

return ModelView
