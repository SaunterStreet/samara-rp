--!strict
-- All merchandise in a scrolling grid shares a camera and a render target.
local View = {}
function View.new(parent: ScrollingFrame, width: number, height: number)
	local vp = Instance.new("ViewportFrame")
	vp.Name = "CataloguePictures"
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromOffset(width, height)
	vp.ZIndex = 4
	vp.Active = false
	vp.Ambient = Color3.fromRGB(212, 212, 207)
	vp.LightColor = Color3.fromRGB(255, 247, 227)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.Parent = parent
	local unit = 0.08
	local cam = Instance.new("Camera")
	cam.FieldOfView = 8
	cam.CFrame = CFrame.new(0, 0, height * unit / (2 * math.tan(math.rad(cam.FieldOfView / 2))))
	cam.Parent, vp.CurrentCamera = vp, cam
	return function(model: Model, x: number, y: number, w: number, h: number, facing: Vector3)
		local box, sz = model:GetBoundingBox()
		local orient = CFrame.lookAt(Vector3.zero, -facing).Rotation:Inverse()
		local axes = orient * box.Rotation
		local px = math.abs(axes.RightVector.X) * sz.X
			+ math.abs(axes.UpVector.X) * sz.Y
			+ math.abs(axes.LookVector.X) * sz.Z
		local py = math.abs(axes.RightVector.Y) * sz.X
			+ math.abs(axes.UpVector.Y) * sz.Y
			+ math.abs(axes.LookVector.Y) * sz.Z
		local scale = math.min(w / math.max(px, 0.01), h / math.max(py, 0.01)) * unit * 0.83
		model:ScaleTo(scale)
		box = model:GetBoundingBox()
		local location = CFrame.new((x - width / 2) * unit, (height / 2 - y) * unit, 0)
		model:PivotTo(location * orient * CFrame.new(-box.Position) * model:GetPivot())
		model.Parent = vp
	end
end
return View
