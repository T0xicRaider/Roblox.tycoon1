--!strict
-- Phone HUD: cash, income, rebirths, multiplier, and the two thumb actions.

local Theme = require(script.Parent:WaitForChild("Theme"))

local Hud = {}

export type HudController = {
	apply: (stats: Theme.Stats) -> (),
	setBanner: (message: string) -> (),
}

local CARD_HEIGHT = 64
local CARD_STRIDE = 72
local BUTTON_HEIGHT = Theme.ButtonHeight
local MARGIN = Theme.Margin

local function statCard(parent: Instance, name: string, caption: string, column: number, row: number, valueColor: Color3): TextLabel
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
		size = UDim2.new(1, -MARGIN * 2, 0, CARD_STRIDE + CARD_HEIGHT + 4),
		position = UDim2.fromOffset(MARGIN, MARGIN),
		backgroundTransparency = 1,
		strokeTransparency = 1,
		padding = 0,
		zIndex = 2,
	})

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

	Theme.button(actions, {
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

	local controller: HudController = {
		apply = function(nextStats: Theme.Stats)
			cashValue.Text = "$" .. Theme.formatAmount(nextStats.cash)
			incomeValue.Text = Theme.formatAmount(nextStats.incomePerSecond) .. "/s"
			rebirthValue.Text = Theme.formatAmount(nextStats.rebirths)
			multiplierValue.Text = Theme.formatMultiplier(nextStats.multiplier)
		end,
		setBanner = function(message: string)
			if message == "" then
				banner.Visible = false
				bannerText.Text = ""
				return
			end
			bannerText.Text = message
			bannerText.TextColor3 = Theme.Ember
			banner.Visible = true
		end,
	}

	return controller
end

return Hud
