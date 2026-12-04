--!strict
-- First-minute hints. Dismiss hides them until a rebirth clears the bay.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = require(script.Parent:WaitForChild("Theme"))

local sharedFolder = ReplicatedStorage:WaitForChild("Shared")
local contractModule = sharedFolder:WaitForChild("Contract")
local economyModule = sharedFolder:WaitForChild("Config"):WaitForChild("Economy")
if not contractModule:IsA("ModuleScript") or not economyModule:IsA("ModuleScript") then
	error("Foundry onboarding is missing its modules")
end

local Contract = require(contractModule)
local Economy = require(economyModule)

local Onboarding = {}

export type OnboardingController = {
	apply: (stats: Theme.Stats) -> (),
}

local HINT_HEIGHT = 118
local HINT_GAP = 8
local CLEARANCE = 8

function Onboarding.mount(parent: GuiObject): OnboardingController
	local player = Players.LocalPlayer
	local statsCard = parent:FindFirstChild("Stats")
	local top = Theme.Margin + 150
	if statsCard ~= nil and statsCard:IsA("GuiObject") then
		top = statsCard.Position.Y.Offset + statsCard.Size.Y.Offset + HINT_GAP
	end

	local card = Theme.frame(parent, {
		name = "Onboarding",
		size = UDim2.new(1, -Theme.Margin * 2, 0, HINT_HEIGHT),
		position = UDim2.fromOffset(Theme.Margin, top),
		background = Theme.Charcoal,
		stroke = Theme.Amber,
		strokeThickness = 2,
		padding = 8,
		clips = true,
		zIndex = 6,
	})
	Theme.verticalList(card, 6)
	local message = Theme.label(card, {
		name = "Hint",
		text = "Loading your foundry...",
		textSize = 16,
		color = Theme.Cream,
		wrapped = true,
		size = UDim2.new(1, 0, 0, 44),
		yAlign = Enum.TextYAlignment.Top,
		layoutOrder = 1,
		zIndex = 7,
	})
	local dismiss = Theme.button(card, {
		name = "Dismiss",
		text = "Got it",
		size = UDim2.new(1, 0, 0, 44),
		background = Theme.Raised,
		textColor = Theme.Cream,
		stroke = Theme.Amber,
		layoutOrder = 2,
		zIndex = 7,
	})

	local dismissed = false
	local fits = true
	local ownsPlot = false
	local previousOwned = 0

	local function owns(): boolean
		if player == nil then
			return false
		end
		for _, plot in CollectionService:GetTagged(Contract.Tags.Plot) do
			if plot:GetAttribute(Contract.Attributes.OwnerUserId) == player.UserId then
				return true
			end
		end
		return false
	end

	local first = Economy.upgrades[1]
	local firstHint = "Buy the first machine. Its button is beside it."
	if first ~= nil then
		if first.cost <= 0 then
			firstHint = first.displayName .. " is free. Stand on the button beside it."
		else
			firstHint = "Buy " .. first.displayName .. ". The button is beside the machine."
		end
	end

	local function ownedCount(stats: Theme.Stats): number
		local count = 0
		for _, isOwned in stats.owned do
			if isOwned then
				count += 1
			end
		end
		return count
	end

	local latest: Theme.Stats? = nil
	local function render()
		local stats = latest
		if stats == nil then
			return
		end
		local count = ownedCount(stats)
		if previousOwned > 0 and count == 0 then
			dismissed = false
		end
		previousOwned = count
		ownsPlot = owns()
		if dismissed or not fits then
			card.Visible = false
			return
		end
		local text: string? = nil
		if not stats.hasSnapshot then
			text = "Loading your foundry..."
		elseif not ownsPlot and count > 0 then
			text = "Claim a gold pad to bring your machines back."
		elseif not ownsPlot then
			text = "Step on a gold CLAIM pad. That bay is yours."
		elseif count <= 0 then
			text = firstHint
		elseif count == 1 then
			text = "Cash is paid when a part reaches the collector at the end of the belt."
		end
		if text == nil then
			card.Visible = false
			return
		end
		message.Text = text
		card.Visible = true
	end

	local function watchPlot(plot: Instance)
		plot:GetAttributeChangedSignal(Contract.Attributes.OwnerUserId):Connect(function()
			render()
		end)
	end

	for _, plot in CollectionService:GetTagged(Contract.Tags.Plot) do
		watchPlot(plot)
	end
	CollectionService:GetInstanceAddedSignal(Contract.Tags.Plot):Connect(function(plot: Instance)
		watchPlot(plot)
		render()
	end)

	dismiss.Activated:Connect(function()
		Theme.punch(dismiss)
		dismissed = true
		card.Visible = false
	end)

	-- Keep the hint above Shop and Rebirth. A short window hides it instead of covering them.
	local function place()
		local topOffset = top
		if statsCard ~= nil and statsCard:IsA("GuiObject") then
			if statsCard.AbsoluteSize.Y > 1 and parent.AbsoluteSize.Y > 1 then
				topOffset = statsCard.AbsolutePosition.Y
					+ statsCard.AbsoluteSize.Y
					+ HINT_GAP
					- parent.AbsolutePosition.Y
			else
				topOffset = statsCard.Position.Y.Offset + statsCard.Size.Y.Offset + HINT_GAP
			end
		end
		local nextFits = true
		if parent.AbsoluteSize.Y > 1 then
			local limit: number? = nil
			local actions = parent:FindFirstChild("ActionBar")
			if actions ~= nil and actions:IsA("GuiObject") and actions.AbsoluteSize.Y > 1 then
				limit = actions.AbsolutePosition.Y
			end
			local banner = parent:FindFirstChild("NoticeBanner")
			if banner ~= nil and banner:IsA("GuiObject") and banner.Visible and banner.AbsoluteSize.Y > 1 then
				local bannerTop = banner.AbsolutePosition.Y
				if limit == nil or bannerTop < limit then
					limit = bannerTop
				end
			end
			if limit ~= nil then
				local cardBottom = parent.AbsolutePosition.Y + topOffset + HINT_HEIGHT
				nextFits = cardBottom <= limit - CLEARANCE
			end
		end
		card.Position = UDim2.fromOffset(Theme.Margin, topOffset)
		fits = nextFits
		if not fits then
			card.Visible = false
			return
		end
		render()
	end

	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	if statsCard ~= nil and statsCard:IsA("GuiObject") then
		statsCard:GetPropertyChangedSignal("Size"):Connect(place)
		statsCard:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	end
	local actions = parent:FindFirstChild("ActionBar")
	if actions ~= nil and actions:IsA("GuiObject") then
		actions:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
		actions:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	end
	local banner = parent:FindFirstChild("NoticeBanner")
	if banner ~= nil and banner:IsA("GuiObject") then
		banner:GetPropertyChangedSignal("Visible"):Connect(place)
		banner:GetPropertyChangedSignal("AbsolutePosition"):Connect(place)
	end
	task.defer(place)

	return {
		apply = function(stats: Theme.Stats)
			latest = stats
			render()
		end,
	}
end

return Onboarding
