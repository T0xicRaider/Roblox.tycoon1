--!strict
-- Phone HUD: cash, income, rebirths, multiplier, the next buy, the rebirth goal, and the two thumb actions.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local NextGoal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("NextGoal"))
local RebirthProgress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RebirthProgress"))
local Theme = require(script.Parent:WaitForChild("Theme"))
local Economy = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Economy"))

local Hud = {}

export type HudController = {
	apply: (stats: Theme.Stats) -> (),
	setBanner: (message: string, tone: string?) -> (),
}

local CARD_HEIGHT = 64
local CARD_STRIDE = 72
local GOAL_GAP = 8
local GOAL_HEIGHT = 56
local REBIRTH_GAP = 8
local REBIRTH_HEIGHT = 48
local GOAL_TOP = CARD_STRIDE + CARD_HEIGHT + 4 + GOAL_GAP
local REBIRTH_TOP = GOAL_TOP + GOAL_HEIGHT + REBIRTH_GAP
local STATS_HEIGHT = REBIRTH_TOP + REBIRTH_HEIGHT
local BUTTON_HEIGHT = Theme.ButtonHeight
local MARGIN = Theme.Margin

local function statCard(
	parent: Instance,
	name: string,
	caption: string,
	column: number,
	row: number,
	valueColor: Color3
): TextLabel
	local xScale = 0
	local xOffset = 0
	if column ~= 0 then
		xScale = 0.5
		xOffset = 4
	end
	local card = Theme.frame(parent, {
		name = name,
		size = UDim2.new(0.5, -4, 0, CARD_HEIGHT),
		position = UDim2.new(xScale, xOffset, 0, row * CARD_STRIDE),
		background = Theme.Raised,
		stroke = Theme.Amber,
		strokeThickness = 2,
		padding = 6,
		clips = true,
		zIndex = 2,
	})
	Theme.verticalList(card, 2)

	Theme.label(card, {
		name = "Caption",
		text = caption,
		textSize = 16,
		color = Theme.Cream,
		size = UDim2.new(1, 0, 0, 18),
		layoutOrder = 1,
		truncate = true,
		zIndex = 3,
	})

	return Theme.label(card, {
		name = "Value",
		text = "0",
		textSize = 22,
		color = valueColor,
		size = UDim2.new(1, 0, 0, 26),
		layoutOrder = 2,
		truncate = true,
		zIndex = 3,
	})
end

function Hud.mount(parent: GuiObject, openShop: () -> (), openRebirth: () -> ()): HudController
	local stats = Theme.frame(parent, {
		name = "Stats",
		size = UDim2.new(1, -MARGIN * 2, 0, STATS_HEIGHT),
		position = UDim2.fromOffset(MARGIN, MARGIN),
		backgroundTransparency = 1,
		strokeTransparency = 1,
		padding = 0,
		zIndex = 2,
	})

	local goalCard = Theme.frame(stats, {
		name = "NextGoal",
		size = UDim2.new(1, 0, 0, GOAL_HEIGHT),
		position = UDim2.fromOffset(0, GOAL_TOP),
		background = Theme.Raised,
		stroke = Theme.Amber,
		strokeThickness = 2,
		padding = 8,
		clips = true,
		zIndex = 2,
	})
	local goalTitle = Theme.label(goalCard, {
		name = "Title",
		text = "Next buy",
		textSize = 16,
		color = Theme.Cream,
		size = UDim2.new(1, 0, 0, 18),
		truncate = true,
		zIndex = 3,
	})
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BackgroundColor3 = Theme.Charcoal
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(0, 24)
	track.Size = UDim2.new(1, 0, 0, 12)
	track.ZIndex = 3
	track.Parent = goalCard
	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(0, 6)
	trackCorner.Parent = track
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Theme.Amber
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 4
	fill.Parent = track
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 6)
	fillCorner.Parent = fill

	local function showGoal(nextStats: Theme.Stats)
		if not nextStats.hasSnapshot then
			goalTitle.Text = "Loading your bay..."
			fill.Size = UDim2.fromScale(0, 1)
			fill.BackgroundColor3 = Theme.Amber
			return
		end
		local goal = NextGoal.pick(Economy.upgrades, nextStats.owned, nextStats.cash)
		if goal == nil then
			goalTitle.Text = "Bay complete. Rebirth multiplies every part."
			fill.Size = UDim2.fromScale(1, 1)
			fill.BackgroundColor3 = Theme.Mint
			return
		end
		local price = if goal.cost <= 0 then "Free" else "$" .. Theme.formatAmount(goal.cost)
		if goal.affordable then
			goalTitle.Text = "Next: " .. goal.displayName .. "  ·  " .. price
		else
			goalTitle.Text = "Next: " .. goal.displayName .. "  ·  need $" .. Theme.formatAmount(goal.remaining)
		end
		fill.Size = UDim2.fromScale(goal.progress, 1)
		fill.BackgroundColor3 = if goal.affordable then Theme.Mint else Theme.Amber
	end

	local rebirthCard = Theme.frame(stats, {
		name = "RebirthGoal",
		size = UDim2.new(1, 0, 0, REBIRTH_HEIGHT),
		position = UDim2.fromOffset(0, REBIRTH_TOP),
		background = Theme.Raised,
		stroke = Theme.Ember,
		strokeThickness = 2,
		padding = 8,
		clips = true,
		zIndex = 2,
	})
	local rebirthTitle = Theme.label(rebirthCard, {
		name = "Title",
		text = "Rebirth goal is syncing.",
		textSize = 16,
		color = Theme.Cream,
		size = UDim2.new(1, 0, 0, 18),
		truncate = true,
		zIndex = 3,
	})
	local rebirthTrack = Instance.new("Frame")
	rebirthTrack.Name = "Track"
	rebirthTrack.BackgroundColor3 = Theme.Charcoal
	rebirthTrack.BorderSizePixel = 0
	rebirthTrack.Position = UDim2.fromOffset(0, 22)
	rebirthTrack.Size = UDim2.new(1, 0, 0, 10)
	rebirthTrack.ZIndex = 3
	rebirthTrack.Parent = rebirthCard
	local rebirthTrackCorner = Instance.new("UICorner")
	rebirthTrackCorner.CornerRadius = UDim.new(0, 5)
	rebirthTrackCorner.Parent = rebirthTrack
	local rebirthFill = Instance.new("Frame")
	rebirthFill.Name = "Fill"
	rebirthFill.BackgroundColor3 = Theme.Ember
	rebirthFill.BorderSizePixel = 0
	rebirthFill.Size = UDim2.fromScale(0, 1)
	rebirthFill.ZIndex = 4
	rebirthFill.Parent = rebirthTrack
	local rebirthFillCorner = Instance.new("UICorner")
	rebirthFillCorner.CornerRadius = UDim.new(0, 5)
	rebirthFillCorner.Parent = rebirthFill

	local phrases: RebirthProgress.Phrases = {
		compact = Theme.formatAmount,
		multiplier = Theme.formatMultiplier,
	}
	local BASE_STATS_HEIGHT = GOAL_TOP + GOAL_HEIGHT
	local CLEARANCE = 8
	local latestGoal: RebirthProgress.View? = nil
	local layoutGoal: () -> () = function() end

	local function buttonLabel(goal: RebirthProgress.View): string
		if goal.phase == "building" and goal.totalSteps > 0 then
			local owned = math.min(goal.ownedSteps, goal.totalSteps)
			return "Rebirth " .. tostring(owned) .. "/" .. tostring(goal.totalSteps)
		end
		if goal.phase == "building" and goal.requiredDroppers > 0 then
			local owned = math.min(goal.ownedDroppers, goal.requiredDroppers)
			return "Rebirth " .. tostring(owned) .. "/" .. tostring(goal.requiredDroppers)
		end
		if goal.phase == "cash" and goal.remainingCash > 0 then
			return "Need $" .. Theme.formatAmount(goal.remainingCash)
		end
		return "Rebirth"
	end

	local function showRebirth(nextStats: Theme.Stats)
		local goal = RebirthProgress.read({
			upgrades = Economy.upgrades,
			owned = nextStats.owned,
			cash = nextStats.cash,
			rebirths = nextStats.rebirths,
			minimumOwnedDroppers = Economy.rebirth.minimumOwnedDroppers,
			multiplierPerRebirth = Economy.rebirth.multiplierPerRebirth,
			nextRebirthCost = nextStats.nextRebirthCost,
			canRebirth = nextStats.canRebirth,
			hasSnapshot = nextStats.hasSnapshot,
		}, phrases)
		latestGoal = goal
		rebirthTitle.Text = goal.headline
		rebirthFill.Size = UDim2.fromScale(goal.progress, 1)
		local accent = if goal.phase == "ready" then Theme.Mint else Theme.Ember
		rebirthFill.BackgroundColor3 = accent
		rebirthTitle.TextColor3 = if goal.phase == "ready" then Theme.Mint else Theme.Cream
		Theme.setStroke(rebirthCard, accent, 2)
		layoutGoal()
	end

	local cashValue = statCard(stats, "CashCard", "Cash", 0, 0, Theme.Amber)
	local incomeValue = statCard(stats, "IncomeCard", "Income", 1, 0, Theme.Amber)
	local rebirthValue = statCard(stats, "RebirthCard", "Rebirths", 0, 1, Theme.Ember)
	local multiplierValue = statCard(stats, "MultiplierCard", "Multiplier", 1, 1, Theme.Amber)

	local banner = Theme.frame(parent, {
		name = "NoticeBanner",
		size = UDim2.new(1, -MARGIN * 2, 0, 56),
		position = UDim2.new(0, MARGIN, 1, -(MARGIN + BUTTON_HEIGHT + 8 + 56)),
		anchor = Vector2.new(0, 1),
		background = Theme.Charcoal,
		stroke = Theme.Ember,
		strokeThickness = 2,
		padding = 8,
		visible = false,
		clips = true,
		zIndex = 4,
	})
	local bannerText = Theme.label(banner, {
		name = "Message",
		text = "",
		textSize = 16,
		color = Theme.Ember,
		wrapped = true,
		size = UDim2.fromScale(1, 1),
		yAlign = Enum.TextYAlignment.Center,
		zIndex = 5,
	})

	local actions = Theme.frame(parent, {
		name = "ActionBar",
		size = UDim2.new(1, -MARGIN * 2, 0, BUTTON_HEIGHT),
		position = UDim2.new(0, MARGIN, 1, -MARGIN),
		anchor = Vector2.new(0, 1),
		backgroundTransparency = 1,
		strokeTransparency = 1,
		padding = 0,
		zIndex = 3,
	})

	Theme.button(actions, {
		name = "ShopButton",
		text = "Shop",
		size = UDim2.new(0.5, -4, 1, 0),
		position = UDim2.fromScale(0, 0),
		background = Theme.Amber,
		textColor = Theme.Charcoal,
		stroke = Theme.Charcoal,
		zIndex = 4,
		onActivated = openShop,
	})

	local rebirthButton = Theme.button(actions, {
		name = "RebirthButton",
		text = "Rebirth",
		size = UDim2.new(0.5, -4, 1, 0),
		position = UDim2.new(0.5, 4, 0, 0),
		background = Theme.Ember,
		textColor = Theme.Charcoal,
		stroke = Theme.Charcoal,
		zIndex = 4,
		onActivated = openRebirth,
	})
	rebirthButton.TextTruncate = Enum.TextTruncate.AtEnd

	-- The rebirth bar sits under the cash cards. On a short window it would land on
	-- Shop and Rebirth, so it folds away and the count moves onto the Rebirth button.
	layoutGoal = function()
		local showBar = true
		if parent.AbsoluteSize.Y > 1 and actions.AbsoluteSize.Y > 1 then
			local limit = actions.AbsolutePosition.Y - CLEARANCE
			if banner.Visible and banner.AbsoluteSize.Y > 1 then
				limit = math.min(limit, banner.AbsolutePosition.Y - CLEARANCE)
			end
			local barBottom = parent.AbsolutePosition.Y + MARGIN + STATS_HEIGHT
			showBar = barBottom <= limit
		end
		rebirthCard.Visible = showBar
		local statsHeight = if showBar then STATS_HEIGHT else BASE_STATS_HEIGHT
		if stats.Size.Y.Offset ~= statsHeight then
			stats.Size = UDim2.new(1, -MARGIN * 2, 0, statsHeight)
		end
		local goal = latestGoal
		if showBar or goal == nil then
			rebirthButton.Text = "Rebirth"
		else
			rebirthButton.Text = buttonLabel(goal)
		end
	end
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutGoal)
	actions:GetPropertyChangedSignal("AbsolutePosition"):Connect(layoutGoal)
	actions:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutGoal)
	banner:GetPropertyChangedSignal("Visible"):Connect(layoutGoal)
	task.defer(layoutGoal)

	local primed = false
	local lastCash = 0
	local bucket = 0
	local lastPop = 0
	local bannerToken = 0
	local pulse: Tween? = nil
	local pulseScale: UIScale? = nil

	local function spawnPopup(amount: number)
		local label = Instance.new("TextLabel")
		label.Name = "CashPop"
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextSize = 20
		label.TextColor3 = Theme.Amber
		label.Text = "+$" .. Theme.formatAmount(amount)
		label.AnchorPoint = Vector2.new(0.5, 1)
		label.Position = UDim2.new(0.25, 0, 0, 6)
		label.Size = UDim2.fromOffset(180, 28)
		label.ZIndex = 8
		label.Parent = stats
		local stroke = Instance.new("UIStroke")
		stroke.Color = Theme.Charcoal
		stroke.Thickness = 1.5
		stroke.Parent = label
		local rise = TweenService:Create(label, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.25, 0, 0, -32),
			TextTransparency = 1,
		})
		TweenService:Create(stroke, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Transparency = 1,
		}):Play()
		rise.Completed:Connect(function()
			label:Destroy()
		end)
		rise:Play()
	end

	local function setRebirthPulse(active: boolean)
		if active then
			if pulse ~= nil then
				return
			end
			local scale = Instance.new("UIScale")
			scale.Name = "PulseScale"
			scale.Parent = rebirthButton
			pulseScale = scale
			local created = TweenService:Create(
				scale,
				TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Scale = 1.06 }
			)
			pulse = created
			created:Play()
			return
		end
		if pulse ~= nil then
			pulse:Cancel()
			pulse = nil
		end
		if pulseScale ~= nil then
			pulseScale:Destroy()
			pulseScale = nil
		end
	end

	local controller: HudController = {
		apply = function(nextStats: Theme.Stats)
			cashValue.Text = "$" .. Theme.formatAmount(nextStats.cash)
			incomeValue.Text = Theme.formatAmount(nextStats.incomePerSecond) .. "/s"
			rebirthValue.Text = Theme.formatAmount(nextStats.rebirths)
			multiplierValue.Text = Theme.formatMultiplier(nextStats.multiplier)
			showGoal(nextStats)
			showRebirth(nextStats)
			setRebirthPulse(nextStats.canRebirth)
			if not nextStats.hasSnapshot or not primed then
				primed = nextStats.hasSnapshot
				lastCash = nextStats.cash
				bucket = 0
				return
			end
			if nextStats.cash > lastCash + 0.01 then
				bucket += nextStats.cash - lastCash
			end
			lastCash = nextStats.cash
			local now = os.clock()
			if bucket > 0 and now - lastPop >= 0.35 then
				spawnPopup(bucket)
				bucket = 0
				lastPop = now
			end
		end,
		setBanner = function(message: string, tone: string?)
			bannerToken += 1
			local token = bannerToken
			if message == "" then
				banner.Visible = false
				bannerText.Text = ""
				return
			end
			local color = if tone == "good" then Theme.Amber else Theme.Ember
			bannerText.Text = message
			bannerText.TextColor3 = color
			Theme.setStroke(banner, color, 2)
			banner.Visible = true
			task.delay(4, function()
				if token == bannerToken then
					banner.Visible = false
					bannerText.Text = ""
				end
			end)
		end,
	}

	return controller
end

return Hud
