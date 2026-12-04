--!strict
-- Scrolling shop. Buy sends the upgrade id and nothing else.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local contractModule = sharedFolder:WaitForChild("Contract")
local configFolder = sharedFolder:WaitForChild("Config")
local economyModule = configFolder:WaitForChild("Economy")
if not contractModule:IsA("ModuleScript") then
	error("Contract module missing")
end
if not economyModule:IsA("ModuleScript") then
	error("Economy module missing")
end

local Contract = require(contractModule)
local Economy = require(economyModule)

local Shop = {}

export type ShopController = {
	apply: (stats: Theme.Stats) -> (),
	setStatus: (message: string, tone: string?) -> (),
	open: () -> (),
	close: () -> (),
}

type ClickState = {
	owned: boolean,
	lastClick: number,
}

type Row = {
	id: string,
	frame: Frame,
	meta: TextLabel,
	button: TextButton,
	cost: number,
	kind: string,
	requires: { string },
	click: ClickState,
	affordable: boolean,
	isNext: boolean,
}

local ROW_HEIGHT = 222
local PAD = 12
local HEADER_HEIGHT = 92
local CLOSE_HEIGHT = Theme.ButtonHeight
local GAP = 8
local HELPER = "Each button sits beside its machine."

local function displayKind(kind: string): string
	if kind == "dropper" then
		return "Dropper"
	elseif kind == "belt" then
		return "Belt"
	elseif kind == "upgrader" then
		return "Upgrader"
	elseif kind == "collector" then
		return "Collector"
	elseif kind == "floor" then
		return "Floor"
	end
	return kind
end

local function requirementsMet(requires: { string }, owned: { [string]: boolean }): boolean
	for _, id in requires do
		if owned[id] ~= true then
			return false
		end
	end
	return true
end

local function paintRow(row: Row, isOwned: boolean, affordable: boolean, isNext: boolean)
	row.click.owned = isOwned
	row.affordable = affordable
	row.isNext = isNext

	local kind = displayKind(row.kind)
	local price = "$" .. Theme.formatAmount(row.cost)
	if isOwned then
		row.meta.Text = "Owned  ·  " .. kind
		row.meta.TextColor3 = Theme.Cream
		row.frame.BackgroundColor3 = Theme.Owned
		Theme.setStroke(row.frame, Theme.Cream, 2)
		row.button.Text = "Owned"
		row.button.Active = false
		row.button.AutoButtonColor = false
		row.button.Selectable = false
		row.button.BackgroundColor3 = Theme.Charcoal
		row.button.TextColor3 = Theme.Cream
		Theme.setStroke(row.button, Theme.Cream, 2)
		return
	end

	row.meta.Text = kind .. "  ·  " .. price
	row.button.Active = true
	row.button.AutoButtonColor = true
	row.button.Selectable = true
	if affordable then
		row.meta.TextColor3 = Theme.Amber
		row.frame.BackgroundColor3 = Theme.Ready
		Theme.setStroke(row.frame, Theme.Amber, 3)
		row.button.BackgroundColor3 = Theme.Amber
		row.button.TextColor3 = Theme.Charcoal
		Theme.setStroke(row.button, Theme.Charcoal, 2)
		row.button.Text = if isNext then "Next buy" else "Buy"
	else
		row.meta.TextColor3 = Theme.Cream
		row.frame.BackgroundColor3 = Theme.Raised
		Theme.setStroke(row.frame, Theme.Amber, 2)
		row.button.BackgroundColor3 = Theme.Charcoal
		row.button.TextColor3 = Theme.Cream
		Theme.setStroke(row.button, Theme.Amber, 2)
		row.button.Text = "Buy"
	end
end

function Shop.mount(parent: GuiObject, purchase: (upgradeId: string) -> ()): ShopController
	local overlay = Theme.frame(parent, {
		name = "ShopModal",
		size = UDim2.fromScale(1, 1),
		background = Theme.Charcoal,
		backgroundTransparency = 0.28,
		stroke = Theme.Amber,
		strokeTransparency = 0.35,
		padding = 0,
		visible = false,
		active = true,
		clips = true,
		zIndex = 20,
	})

	local sheet = Theme.frame(overlay, {
		name = "ShopSheet",
		size = UDim2.fromOffset(320, 480),
		background = Theme.Charcoal,
		stroke = Theme.Amber,
		strokeThickness = 2,
		padding = 0,
		clips = true,
		zIndex = 21,
	})
	Theme.bindBottomSheet(sheet, overlay, 0.94, 760)

	local header = Theme.frame(sheet, {
		name = "ShopHeader",
		size = UDim2.new(1, -PAD * 2, 0, HEADER_HEIGHT),
		position = UDim2.fromOffset(PAD, PAD),
		background = Theme.Raised,
		stroke = Theme.Amber,
		padding = 8,
		clips = true,
		zIndex = 22,
	})
	Theme.verticalList(header, 4)
	Theme.label(header, {
		name = "Title",
		text = "Shop",
		textSize = 22,
		color = Theme.Cream,
		size = UDim2.new(1, 0, 0, 28),
		layoutOrder = 1,
		zIndex = 23,
	})
	local status = Theme.label(header, {
		name = "Status",
		text = HELPER,
		textSize = 16,
		color = Theme.Cream,
		wrapped = true,
		size = UDim2.new(1, 0, 0, 40),
		yAlign = Enum.TextYAlignment.Top,
		layoutOrder = 2,
		zIndex = 23,
	})

	local scrollTop = PAD + HEADER_HEIGHT + GAP
	local scrollBottom = PAD + CLOSE_HEIGHT + GAP
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "UpgradeList"
	scroll.Position = UDim2.fromOffset(PAD, scrollTop)
	scroll.Size = UDim2.new(1, -PAD * 2, 1, -(scrollTop + scrollBottom))
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 8
	scroll.ScrollBarImageColor3 = Theme.Amber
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
	scrollPadding.PaddingTop = UDim.new(0, 2)
	scrollPadding.PaddingBottom = UDim.new(0, 8)
	scrollPadding.PaddingLeft = UDim.new(0, 0)
	scrollPadding.PaddingRight = UDim.new(0, 0)
	scrollPadding.Parent = scroll

	local list = Theme.verticalList(scroll, 8)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center

	local notice = Theme.label(scroll, {
		name = "LockedNotice",
		text = "Unlock earlier machines to see more.",
		textSize = 16,
		color = Theme.Cream,
		wrapped = true,
		size = UDim2.new(1, -8, 0, 72),
		xAlign = Enum.TextXAlignment.Center,
		yAlign = Enum.TextYAlignment.Center,
		layoutOrder = 0,
		zIndex = 23,
	})
	notice.Visible = false

	local rows: { Row } = {}
	local nextRow: Row? = nil
	local latestCash = 0
	local statusToken = 0

	local function showStatus(message: string, tone: string?)
		statusToken += 1
		local token = statusToken
		if message == "" then
			status.Text = HELPER
			status.TextColor3 = Theme.Cream
			return
		end
		status.Text = message
		status.TextColor3 = if tone == "good" then Theme.Amber else Theme.Ember
		task.delay(3.5, function()
			if token == statusToken then
				status.Text = HELPER
				status.TextColor3 = Theme.Cream
			end
		end)
	end

	local function scrollNextIntoView()
		local target = nextRow
		if target == nil or not target.frame.Visible then
			return
		end
		local y = target.frame.AbsolutePosition.Y - scroll.AbsolutePosition.Y + scroll.CanvasPosition.Y
		local maxY = math.max(0, scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y)
		scroll.CanvasPosition = Vector2.new(0, math.clamp(y - 8, 0, maxY))
	end

	for index, upgrade in Economy.upgrades do
		local upgradeId = upgrade.id
		local rowFrame = Theme.frame(scroll, {
			name = "Upgrade_" .. upgradeId,
			size = UDim2.new(1, -8, 0, ROW_HEIGHT),
			background = Theme.Raised,
			stroke = Theme.Amber,
			padding = 8,
			clips = true,
			visible = false,
			layoutOrder = index,
			zIndex = 23,
		})
		Theme.verticalList(rowFrame, 4)

		Theme.label(rowFrame, {
			name = "Name",
			text = upgrade.displayName,
			textSize = 18,
			color = Theme.Cream,
			size = UDim2.new(1, 0, 0, 24),
			truncate = true,
			layoutOrder = 1,
			zIndex = 24,
		})

		local meta = Theme.label(rowFrame, {
			name = "Meta",
			text = displayKind(upgrade.kind),
			textSize = 16,
			color = Theme.Cream,
			size = UDim2.new(1, 0, 0, 22),
			truncate = true,
			layoutOrder = 2,
			zIndex = 24,
		})

		Theme.label(rowFrame, {
			name = "Description",
			text = upgrade.description,
			textSize = 16,
			color = Theme.Cream,
			wrapped = true,
			size = UDim2.new(1, 0, 0, 64),
			yAlign = Enum.TextYAlignment.Top,
			layoutOrder = 3,
			zIndex = 24,
		})

		local click: ClickState = {
			owned = false,
			lastClick = 0,
		}
		local button = Theme.button(rowFrame, {
			name = "BuyButton",
			text = "Buy",
			size = UDim2.new(1, 0, 0, CLOSE_HEIGHT),
			background = Theme.Amber,
			textColor = Theme.Charcoal,
			stroke = Theme.Charcoal,
			layoutOrder = 4,
			zIndex = 24,
		})
		button:SetAttribute(Contract.Attributes.UpgradeId, upgradeId)

		local row: Row = {
			id = upgradeId,
			frame = rowFrame,
			meta = meta,
			button = button,
			cost = upgrade.cost,
			kind = upgrade.kind,
			requires = upgrade.requires,
			click = click,
			affordable = false,
			isNext = false,
		}
		button.Activated:Connect(function()
			Theme.punch(button)
			if row.click.owned then
				return
			end
			local now = os.clock()
			if now - row.click.lastClick < 0.25 then
				return
			end
			row.click.lastClick = now
			if not row.affordable then
				local shortfall = math.max(0, row.cost - latestCash)
				showStatus("Need $" .. Theme.formatAmount(shortfall) .. " more.", "bad")
			end
			purchase(upgradeId)
		end)
		table.insert(rows, row)
	end

	local function syncCanvas()
		scroll.CanvasSize = UDim2.new(1, 0, 0, list.AbsoluteContentSize.Y + 12)
	end
	list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(syncCanvas)
	syncCanvas()

	local function fitRows()
		local width = scroll.AbsoluteWindowSize.X
		if width < 8 then
			width = scroll.AbsoluteSize.X
		end
		width = math.max(48, width - 8)
		notice.Size = UDim2.fromOffset(width, 72)
		for _, row in rows do
			row.frame.Size = UDim2.fromOffset(width, ROW_HEIGHT)
		end
	end
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRows)
	scroll:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(fitRows)
	task.defer(fitRows)

	if #rows == 0 then
		notice.Text = "No machines are for sale."
		notice.Visible = true
	end

	Theme.button(sheet, {
		name = "CloseButton",
		text = "Close",
		size = UDim2.new(1, -PAD * 2, 0, CLOSE_HEIGHT),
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

	local controller: ShopController = {
		apply = function(stats: Theme.Stats)
			latestCash = stats.cash
			local visibleCount = 0
			local markedNext = false
			nextRow = nil
			for _, row in rows do
				local isOwned = stats.owned[row.id] == true
				local unlocked = isOwned or requirementsMet(row.requires, stats.owned)
				local affordable = unlocked and not isOwned and stats.cash >= row.cost
				local isNext = false
				if affordable and not markedNext then
					isNext = true
					markedNext = true
					nextRow = row
				end
				row.frame.Visible = unlocked
				if unlocked then
					visibleCount += 1
				end
				paintRow(row, isOwned, affordable, isNext)
			end
			if #rows == 0 then
				notice.Text = "No machines are for sale."
				notice.Visible = true
			else
				notice.Text = "Unlock earlier machines to see more."
				notice.Visible = visibleCount == 0
			end
		end,
		setStatus = function(message: string, tone: string?)
			showStatus(message, tone)
		end,
		open = function()
			overlay.Visible = true
			fitRows()
			task.defer(function()
				fitRows()
				scrollNextIntoView()
				task.delay(0.05, scrollNextIntoView)
			end)
		end,
		close = function()
			overlay.Visible = false
		end,
	}

	return controller
end

return Shop
