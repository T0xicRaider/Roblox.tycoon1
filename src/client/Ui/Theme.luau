--!strict
-- Foundry colors, text, and the chrome every Frame is required to carry.

local Theme = {
	Charcoal = Color3.fromRGB(28, 26, 24),
	Raised = Color3.fromRGB(46, 40, 34),
	Ready = Color3.fromRGB(88, 52, 24),
	Owned = Color3.fromRGB(42, 32, 30),
	Amber = Color3.fromRGB(255, 153, 51),
	Cream = Color3.fromRGB(255, 246, 230),
	Ember = Color3.fromRGB(255, 90, 70),
	EmberDeep = Color3.fromRGB(122, 46, 38),
	Margin = 12,
	ButtonHeight = 56,
	CornerRadius = 12,
}

export type Stats = {
	cash: number,
	rebirths: number,
	multiplier: number,
	incomePerSecond: number,
	owned: { [string]: boolean },
	nextRebirthCost: number,
	canRebirth: boolean,
	hasSnapshot: boolean,
}

export type FrameOptions = {
	name: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	background: Color3?,
	backgroundTransparency: number?,
	stroke: Color3?,
	strokeThickness: number?,
	strokeTransparency: number?,
	cornerRadius: number?,
	padding: number?,
	zIndex: number?,
	visible: boolean?,
	clips: boolean?,
	active: boolean?,
	layoutOrder: number?,
}

export type LabelOptions = {
	name: string?,
	text: string,
	textSize: number,
	color: Color3?,
	xAlign: Enum.TextXAlignment?,
	yAlign: Enum.TextYAlignment?,
	wrapped: boolean?,
	truncate: boolean?,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	layoutOrder: number?,
	zIndex: number?,
}

export type ButtonOptions = {
	name: string,
	text: string,
	size: UDim2,
	position: UDim2?,
	anchor: Vector2?,
	background: Color3,
	textColor: Color3,
	stroke: Color3,
	layoutOrder: number?,
	zIndex: number?,
	onActivated: (() -> ())?,
}

local function textSizeAtLeast(textSize: number): number
	if textSize < 14 then
		return 14
	end
	return textSize
end

local function guessedParentSize(parent: Instance): Vector2
	if parent:IsA("GuiBase2d") then
		local absolute = parent.AbsoluteSize
		if absolute.X >= 1 and absolute.Y >= 1 then
			return absolute
		end
	end
	local camera = workspace.CurrentCamera
	if camera ~= nil and camera.ViewportSize.X >= 1 and camera.ViewportSize.Y >= 1 then
		return camera.ViewportSize
	end
	return Vector2.new(390, 844)
end

local function aspectFor(parent: Instance, size: UDim2): number
	local bounds = guessedParentSize(parent)
	local width = size.X.Scale * bounds.X + size.X.Offset
	local height = size.Y.Scale * bounds.Y + size.Y.Offset
	if width < 1 then
		width = 1
	end
	if height < 1 then
		height = 1
	end
	return width / height
end

local function syncAspect(frame: Frame, constraint: UIAspectRatioConstraint)
	local parent = frame.Parent
	if parent == nil or not parent:IsA("GuiBase2d") then
		return
	end
	local bounds = parent.AbsoluteSize
	if bounds.X < 1 or bounds.Y < 1 then
		return
	end
	local width = frame.Size.X.Scale * bounds.X + frame.Size.X.Offset
	local height = frame.Size.Y.Scale * bounds.Y + frame.Size.Y.Offset
	if width < 1 then
		width = 1
	end
	if height < 1 then
		height = 1
	end
	local ratio = width / height
	if math.abs(constraint.AspectRatio - ratio) > 0.0005 then
		constraint.AspectRatio = ratio
	end
end

local function bindAspect(frame: Frame, constraint: UIAspectRatioConstraint)
	local parentConnection: RBXScriptConnection? = nil

	local function sync()
		syncAspect(frame, constraint)
	end

	local function watchParent()
		if parentConnection ~= nil then
			parentConnection:Disconnect()
			parentConnection = nil
		end
		local parent = frame.Parent
		if parent ~= nil and parent:IsA("GuiBase2d") then
			parentConnection = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(sync)
		end
		sync()
	end

	frame:GetPropertyChangedSignal("Size"):Connect(sync)
	frame.AncestryChanged:Connect(function()
		watchParent()
	end)
	watchParent()
	task.defer(sync)
end

function Theme.frame(parent: Instance, options: FrameOptions): Frame
	local frame = Instance.new("Frame")
	frame.Name = options.name
	frame.Size = options.size
	frame.Position = if options.position ~= nil then options.position else UDim2.fromScale(0, 0)
	frame.AnchorPoint = if options.anchor ~= nil then options.anchor else Vector2.zero
	frame.BackgroundColor3 = if options.background ~= nil then options.background else Theme.Charcoal
	frame.BackgroundTransparency = if options.backgroundTransparency ~= nil then options.backgroundTransparency else 0
	frame.BorderSizePixel = 0
	frame.ClipsDescendants = if options.clips ~= nil then options.clips else false
	frame.Active = options.active == true
	frame.Visible = if options.visible ~= nil then options.visible else true
	frame.ZIndex = if options.zIndex ~= nil then options.zIndex else 1
	if options.layoutOrder ~= nil then
		frame.LayoutOrder = options.layoutOrder
	end

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, if options.cornerRadius ~= nil then options.cornerRadius else Theme.CornerRadius)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = if options.stroke ~= nil then options.stroke else Theme.Amber
	stroke.Thickness = if options.strokeThickness ~= nil then options.strokeThickness else 2
	stroke.Transparency = if options.strokeTransparency ~= nil then options.strokeTransparency else 0
	stroke.Parent = frame

	local paddingAmount = if options.padding ~= nil then options.padding else 8
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, paddingAmount)
	padding.PaddingBottom = UDim.new(0, paddingAmount)
	padding.PaddingLeft = UDim.new(0, paddingAmount)
	padding.PaddingRight = UDim.new(0, paddingAmount)
	padding.Parent = frame

	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectType = Enum.AspectType.FitWithinMaxSize
	aspect.DominantAxis = Enum.DominantAxis.Width
	aspect.AspectRatio = aspectFor(parent, frame.Size)
	aspect.Parent = frame

	frame.Parent = parent
	bindAspect(frame, aspect)
	return frame
end

function Theme.setStroke(gui: Instance, color: Color3, thickness: number)
	local found = gui:FindFirstChildOfClass("UIStroke")
	if found ~= nil and found:IsA("UIStroke") then
		found.Color = color
		found.Thickness = thickness
		found.Transparency = 0
	end
end

function Theme.verticalList(parent: Instance, gap: number): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Top
	layout.Padding = UDim.new(0, gap)
	layout.Parent = parent
	return layout
end

function Theme.label(parent: Instance, options: LabelOptions): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = if options.name ~= nil then options.name else "Label"
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = options.text
	label.TextSize = textSizeAtLeast(options.textSize)
	label.TextColor3 = if options.color ~= nil then options.color else Theme.Cream
	label.TextStrokeTransparency = 1
	label.TextScaled = false
	label.TextWrapped = options.wrapped == true
	label.TextXAlignment = if options.xAlign ~= nil then options.xAlign else Enum.TextXAlignment.Left
	label.TextYAlignment = if options.yAlign ~= nil then options.yAlign else Enum.TextYAlignment.Center
	label.Size = options.size
	label.Position = if options.position ~= nil then options.position else UDim2.fromScale(0, 0)
	label.AnchorPoint = if options.anchor ~= nil then options.anchor else Vector2.zero
	local zIndex = 1
	if options.zIndex ~= nil then
		zIndex = options.zIndex
	elseif parent:IsA("GuiObject") then
		zIndex = parent.ZIndex
	end
	label.ZIndex = zIndex
	label.RichText = false
	label.AutoLocalize = false
	if options.layoutOrder ~= nil then
		label.LayoutOrder = options.layoutOrder
	end
	if options.truncate == true then
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local textCap = Instance.new("UITextSizeConstraint")
	textCap.MinTextSize = 14
	textCap.MaxTextSize = 32
	textCap.Parent = label

	label.Parent = parent
	return label
end

function Theme.button(parent: Instance, options: ButtonOptions): TextButton
	local button = Instance.new("TextButton")
	button.Name = options.name
	button.AutoButtonColor = true
	button.Font = Enum.Font.GothamBold
	button.Text = options.text
	button.TextSize = 18
	button.TextColor3 = options.textColor
	button.TextStrokeTransparency = 1
	button.TextScaled = false
	button.TextWrapped = false
	button.TextXAlignment = Enum.TextXAlignment.Center
	button.TextYAlignment = Enum.TextYAlignment.Center
	button.BackgroundColor3 = options.background
	button.BorderSizePixel = 0
	button.Size = options.size
	button.Position = if options.position ~= nil then options.position else UDim2.fromScale(0, 0)
	button.AnchorPoint = if options.anchor ~= nil then options.anchor else Vector2.zero
	button.ZIndex = if options.zIndex ~= nil then options.zIndex else 2
	button.AutoLocalize = false
	button.Active = true
	button.Selectable = true
	if options.layoutOrder ~= nil then
		button.LayoutOrder = options.layoutOrder
	end

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, Theme.CornerRadius)
	corner.Parent = button

	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Color = options.stroke
	stroke.Thickness = 2
	stroke.Parent = button

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = button

	local minimum = Instance.new("UISizeConstraint")
	minimum.MinSize = Vector2.new(48, 48)
	minimum.Parent = button

	local textCap = Instance.new("UITextSizeConstraint")
	textCap.MinTextSize = 14
	textCap.MaxTextSize = 28
	textCap.Parent = button

	if options.onActivated ~= nil then
		local callback = options.onActivated
		button.Activated:Connect(function()
			callback()
		end)
	end

	button.Parent = parent
	return button
end

function Theme.formatAmount(value: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		return "0"
	end
	local negative = value < 0
	local amount = math.abs(value)
	local suffix = ""
	local scaled = amount
	if amount >= 1e12 then
		scaled = amount / 1e12
		suffix = "T"
	elseif amount >= 1e9 then
		scaled = amount / 1e9
		suffix = "B"
	elseif amount >= 1e6 then
		scaled = amount / 1e6
		suffix = "M"
	elseif amount >= 1e3 then
		scaled = amount / 1e3
		suffix = "K"
	end

	local body: string
	if suffix == "" then
		if math.abs(scaled - math.floor(scaled + 1e-4)) < 0.001 then
			body = tostring(math.floor(scaled + 0.5))
		elseif scaled < 10 then
			body = string.format("%.2f", scaled)
			body = (string.gsub(body, "0+$", ""))
			body = (string.gsub(body, "%.$", ""))
		else
			body = string.format("%.1f", scaled)
		end
	elseif scaled >= 100 then
		body = tostring(math.floor(scaled + 0.5))
	else
		body = string.format("%.1f", scaled)
	end

	if negative then
		return "-" .. body .. suffix
	end
	return body .. suffix
end

function Theme.formatMultiplier(value: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		return "x1"
	end
	local rounded = math.floor(value * 100 + 0.5) / 100
	local text = string.format("%.2f", rounded)
	text = (string.gsub(text, "0+$", ""))
	text = (string.gsub(text, "%.$", ""))
	return "x" .. text
end

function Theme.bindBottomSheet(sheet: Frame, host: GuiObject, heightRatio: number, maxHeight: number)
	local inset = 8
	local function fit()
		local hostSize = host.AbsoluteSize
		if hostSize.X < 2 or hostSize.Y < 2 then
			return
		end
		local width = hostSize.X - inset * 2
		if width < 1 then
			width = 1
		end
		local available = hostSize.Y - inset
		if available < 1 then
			available = 1
		end
		local height = available * heightRatio
		if height > maxHeight then
			height = maxHeight
		end
		if height > available then
			height = available
		end
		if height < 1 then
			height = 1
		end
		sheet.AnchorPoint = Vector2.new(0, 1)
		sheet.Position = UDim2.new(0, inset, 1, -inset)
		sheet.Size = UDim2.fromOffset(width, height)
	end

	host:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	task.defer(fit)
end

return Theme
