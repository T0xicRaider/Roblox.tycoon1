--!strict
-- Rebirth prompt. The confirm button fires RequestRebirth with no payload.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RebirthProgress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RebirthProgress"))
local Theme = require(script.Parent:WaitForChild("Theme"))

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local economyModule = sharedFolder:WaitForChild("Config"):WaitForChild("Economy")
if not economyModule:IsA("ModuleScript") then
	error("Foundry rebirth is missing its economy")
end
local Economy = require(economyModule)

local Rebirth = {}

export type RebirthController = {
	apply: (stats: Theme.Stats) -> (),
	open: () -> (),
	close: () -> (),
}

local PAD = 12
local BUTTON_HEIGHT = Theme.ButtonHeight
local GAP = 8

function Rebirth.mount(parent: GuiObject, requestRebirth: () -> ()): RebirthController
	local overlay = Theme.frame(parent, {
		name = "RebirthModal",
		size = UDim2.fromScale(1, 1),
		background = Theme.Charcoal,
		backgroundTransparency = 0.28,
		stroke = Theme.Ember,
		strokeTransparency = 0.35,
		padding = 0,
		visible = false,
		active = true,
		clips = true,
		zIndex = 20,
	})

	local sheet = Theme.frame(overlay, {
		name = "RebirthSheet",
		size = UDim2.fromOffset(320, 420),
		background = Theme.Charcoal,
		stroke = Theme.Ember,
		strokeThickness = 2,
		padding = 0,
		clips = true,
		zIndex = 21,
	})
	Theme.bindBottomSheet(sheet, overlay, 0.9, 460)

	local scrollTop = PAD
	local footer = PAD + BUTTON_HEIGHT + GAP + BUTTON_HEIGHT + GAP
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "RebirthCopy"
	scroll.Position = UDim2.fromOffset(PAD, scrollTop)
	scroll.Size = UDim2.new(1, -PAD * 2, 1, -(scrollTop + footer))
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Theme.Ember
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
	scroll.VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	scroll.CanvasSize = UDim2.fromScale(1, 0)
	scroll.ScrollingEnabled = true
	scroll.Active = true
	scroll.ClipsDescendants = true
	scroll.ZIndex = 22
	scroll.Parent = sheet

	local scrollPadding = Instance.new("UIPadding")
	scrollPadding.PaddingBottom = UDim.new(0, 4)
	scrollPadding.Parent = scroll

	local list = Theme.verticalList(scroll, 8)
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		scroll.CanvasSize = UDim2.new(1, 0, 0, list.AbsoluteContentSize.Y + 8)
	end)

	local copy: { TextLabel } = {}
	local function addCopy(options: Theme.LabelOptions): TextLabel
		local label = Theme.label(scroll, options)
		table.insert(copy, label)
		return label
	end

	addCopy({
		name = "Title",
		text = "Rebirth",
		textSize = 22,
		color = Theme.Cream,
		size = UDim2.new(1, 0, 0, 32),
		layoutOrder = 1,
		zIndex = 23,
	})
	local effectLabel = addCopy({
		name = "Effect",
		text = "Rebirth clears the bay, resets cash, and multiplies every part after that.",
		textSize = 16,
		color = Theme.Cream,
		wrapped = true,
		size = UDim2.new(1, 0, 0, 72),
		yAlign = Enum.TextYAlignment.Top,
		layoutOrder = 2,
		zIndex = 23,
	})
	local costLabel = addCopy({
		name = "Cost",
		text = "Next rebirth cost is syncing.",
		textSize = 18,
		color = Theme.Amber,
		wrapped = true,
		size = UDim2.new(1, 0, 0, 32),
		yAlign = Enum.TextYAlignment.Top,
		layoutOrder = 3,
		zIndex = 23,
	})
	local statusLabel = addCopy({
		name = "Status",
		text = "Checking whether rebirth is allowed.",
		textSize = 16,
		color = Theme.Cream,
		wrapped = true,
		size = UDim2.new(1, 0, 0, 88),
		yAlign = Enum.TextYAlignment.Top,
		layoutOrder = 4,
		zIndex = 23,
	})

	local function fitCopy()
		local width = scroll.AbsoluteWindowSize.X
		if width < 8 then
			width = scroll.AbsoluteSize.X
		end
		width = math.max(48, width - 4)
		for _, label in copy do
			label.Size = UDim2.fromOffset(width, label.Size.Y.Offset)
		end
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitCopy)
	scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(fitCopy)
	task.defer(fitCopy)

	local allowed = false
	local lastClick = 0

	local function paintConfirm(button: TextButton)
		button.Active = allowed
		button.AutoButtonColor = allowed
		button.Selectable = allowed
		if allowed then
			button.BackgroundColor3 = Theme.Ember
			button.TextColor3 = Theme.Charcoal
			Theme.setStroke(button, Theme.Charcoal, 2)
		else
			button.BackgroundColor3 = Theme.EmberDeep
			button.TextColor3 = Theme.Cream
			Theme.setStroke(button, Theme.Ember, 2)
		end
	end

	local confirm = Theme.button(sheet, {
		name = "RebirthConfirm",
		text = "Rebirth",
		size = UDim2.new(1, -PAD * 2, 0, BUTTON_HEIGHT),
		position = UDim2.new(0, PAD, 1, -(PAD + BUTTON_HEIGHT + GAP)),
		anchor = Vector2.new(0, 1),
		background = Theme.EmberDeep,
		textColor = Theme.Cream,
		stroke = Theme.Ember,
		zIndex = 24,
	})
	confirm.Activated:Connect(function()
		Theme.punch(confirm)
		if not allowed then
			return
		end
		local now = os.clock()
		if now - lastClick < 0.4 then
			return
		end
		lastClick = now
		requestRebirth()
	end)
	paintConfirm(confirm)

	Theme.button(sheet, {
		name = "CloseButton",
		text = "Close",
		size = UDim2.new(1, -PAD * 2, 0, BUTTON_HEIGHT),
		position = UDim2.new(0, PAD, 1, -PAD),
		anchor = Vector2.new(0, 1),
		background = Theme.Raised,
		textColor = Theme.Cream,
		stroke = Theme.Amber,
		zIndex = 24,
		onActivated = function()
			overlay.Visible = false
		end,
	})

	local phrases: RebirthProgress.Phrases = {
		compact = Theme.formatAmount,
		multiplier = Theme.formatMultiplier,
	}

	local controller: RebirthController = {
		apply = function(stats: Theme.Stats)
			local goal = RebirthProgress.read({
				upgrades = Economy.upgrades,
				owned = stats.owned,
				cash = stats.cash,
				rebirths = stats.rebirths,
				minimumOwnedDroppers = Economy.rebirth.minimumOwnedDroppers,
				multiplierPerRebirth = Economy.rebirth.multiplierPerRebirth,
				nextRebirthCost = stats.nextRebirthCost,
				canRebirth = stats.canRebirth,
				hasSnapshot = stats.hasSnapshot,
			}, phrases)
			effectLabel.Text = goal.payoff
			statusLabel.Text = goal.requirement
			if stats.hasSnapshot then
				costLabel.Text = "Next rebirth costs $" .. Theme.formatAmount(stats.nextRebirthCost)
				costLabel.TextColor3 = Theme.Amber
			else
				costLabel.Text = "Next rebirth cost is syncing."
				costLabel.TextColor3 = Theme.Cream
			end

			allowed = stats.hasSnapshot and stats.canRebirth
			if goal.phase == "ready" then
				statusLabel.TextColor3 = Theme.Amber
			elseif goal.phase == "syncing" then
				statusLabel.TextColor3 = Theme.Cream
			else
				statusLabel.TextColor3 = Theme.Ember
			end
			paintConfirm(confirm)
		end,
		open = function()
			overlay.Visible = true
			fitCopy()
			task.defer(fitCopy)
		end,
		close = function()
			overlay.Visible = false
		end,
	}

	return controller
end

return Rebirth
