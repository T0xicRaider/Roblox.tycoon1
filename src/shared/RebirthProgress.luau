--!strict
-- How close the bay is to the next rebirth. Display only. The server still allows or refuses it.
-- Saving is unchanged: this module never reads or writes a profile.

local RebirthProgress = {}

export type Phase = "syncing" | "building" | "cash" | "ready" | "blocked"

export type View = {
	phase: Phase,
	progress: number,
	ownedDroppers: number,
	requiredDroppers: number,
	ownedSteps: number,
	totalSteps: number,
	remainingCash: number,
	nextMultiplier: number,
	headline: string,
	requirement: string,
	payoff: string,
}

export type Input = {
	upgrades: { any },
	owned: { [string]: boolean },
	cash: number,
	rebirths: number,
	minimumOwnedDroppers: number,
	multiplierPerRebirth: number,
	nextRebirthCost: number,
	canRebirth: boolean,
	hasSnapshot: boolean,
}

export type Phrases = {
	compact: (number) -> string,
	multiplier: (number) -> string,
}

local GENERIC_PAYOFF = "Rebirth clears the bay, resets cash, and multiplies every part after that."

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function whole(value: any): number
	if typeof(value) ~= "number" or not finite(value) or value < 0 then
		return 0
	end
	return math.floor(value)
end

local function money(amount: number, compact: (number) -> string): string
	local text = compact(amount)
	if typeof(text) ~= "string" or text == "" then
		text = "0"
	end
	if text == "0" and amount > 0 then
		return "$0.01"
	end
	return "$" .. text
end

local function count(upgrades: { any }, owned: { [string]: boolean }): (number, number, number)
	local seen: { [string]: boolean } = {}
	local totalSteps = 0
	local ownedSteps = 0
	local ownedDroppers = 0
	if typeof(upgrades) ~= "table" or typeof(owned) ~= "table" then
		return 0, 0, 0
	end
	for _, upgrade in ipairs(upgrades) do
		if typeof(upgrade) == "table" then
			local id = upgrade.id
			if typeof(id) == "string" and id ~= "" and seen[id] ~= true then
				seen[id] = true
				totalSteps += 1
				if owned[id] == true then
					ownedSteps += 1
					if upgrade.kind == "dropper" then
						ownedDroppers += 1
					end
				end
			end
		end
	end
	return ownedSteps, totalSteps, ownedDroppers
end

local function make(
	phase: Phase,
	progress: number,
	ownedDroppers: number,
	requiredDroppers: number,
	ownedSteps: number,
	totalSteps: number,
	remainingCash: number,
	nextMultiplier: number,
	headline: string,
	requirement: string,
	payoff: string
): View
	return {
		phase = phase,
		progress = math.clamp(progress, 0, 1),
		ownedDroppers = ownedDroppers,
		requiredDroppers = requiredDroppers,
		ownedSteps = ownedSteps,
		totalSteps = totalSteps,
		remainingCash = remainingCash,
		nextMultiplier = nextMultiplier,
		headline = headline,
		requirement = requirement,
		payoff = payoff,
	}
end

function RebirthProgress.read(input: Input, phrases: Phrases): View
	local compact = phrases.compact
	local multiplier = phrases.multiplier
	local ownedSteps, totalSteps, ownedDroppers = count(input.upgrades, input.owned)
	local requiredDroppers = whole(input.minimumOwnedDroppers)
	local rebirths = whole(input.rebirths)
	local per = input.multiplierPerRebirth
	if typeof(per) ~= "number" or not finite(per) or per < 0 then
		per = 0
	end
	local nextMultiplier = 1 + (rebirths + 1) * per
	if not finite(nextMultiplier) or nextMultiplier <= 0 then
		nextMultiplier = 1
	end
	local multiplierText = multiplier(nextMultiplier)
	if typeof(multiplierText) ~= "string" or multiplierText == "" then
		multiplierText = "x1"
	end
	local payoff = "Rebirth clears the bay, resets cash, and raises income to " .. multiplierText .. "."

	if input.hasSnapshot ~= true then
		return make(
			"syncing",
			0,
			0,
			requiredDroppers,
			0,
			totalSteps,
			0,
			nextMultiplier,
			"Rebirth goal is syncing.",
			"Checking whether rebirth is allowed.",
			GENERIC_PAYOFF
		)
	end

	if input.canRebirth == true then
		return make(
			"ready",
			1,
			ownedDroppers,
			requiredDroppers,
			ownedSteps,
			totalSteps,
			0,
			nextMultiplier,
			"Rebirth now  ·  income becomes " .. multiplierText,
			"Rebirth is allowed.",
			payoff
		)
	end

	local cash = input.cash
	if typeof(cash) ~= "number" or not finite(cash) or cash < 0 then
		cash = 0
	end
	local cost = input.nextRebirthCost
	local cashKnown = typeof(cost) == "number" and finite(cost) and cost >= 0
	local remaining = 0
	local cashMet = false
	if cashKnown then
		if cash >= cost then
			cashMet = true
		else
			remaining = cost - cash
		end
	end

	local pressesMet = ownedDroppers >= requiredDroppers
	local stepsText = tostring(math.min(ownedSteps, totalSteps)) .. "/" .. tostring(totalSteps)
	local buildProgress = if totalSteps > 0 then ownedSteps / totalSteps else 0

	if not pressesMet then
		local headline: string
		local progress: number
		local requirement: string
		if totalSteps > 0 and ownedSteps < totalSteps then
			headline = "Rebirth to " .. multiplierText .. "  ·  " .. stepsText
			progress = buildProgress
			requirement = "You have "
				.. tostring(ownedDroppers)
				.. " of "
				.. tostring(requiredDroppers)
				.. " presses. The bar counts every machine on the way ("
				.. stepsText
				.. ")."
		else
			local shown = math.min(ownedDroppers, requiredDroppers)
			local pressText = tostring(shown) .. "/" .. tostring(requiredDroppers)
			headline = "Rebirth to " .. multiplierText .. "  ·  " .. pressText .. " presses"
			progress = if requiredDroppers > 0 then shown / requiredDroppers else 0
			requirement = "You have " .. tostring(ownedDroppers) .. " of " .. tostring(requiredDroppers) .. " presses."
		end
		return make(
			"building",
			progress,
			ownedDroppers,
			requiredDroppers,
			ownedSteps,
			totalSteps,
			remaining,
			nextMultiplier,
			headline,
			requirement,
			payoff
		)
	end

	if not cashMet then
		local headline = "Keep saving to reach " .. multiplierText
		local requirement = "You have the presses. Keep saving for rebirth."
		if cashKnown then
			local price = money(remaining, compact)
			headline = "Need " .. price .. " to reach " .. multiplierText
			requirement = "You have the presses. Save " .. price .. " more."
		end
		return make(
			"cash",
			1,
			ownedDroppers,
			requiredDroppers,
			ownedSteps,
			totalSteps,
			remaining,
			nextMultiplier,
			headline,
			requirement,
			payoff
		)
	end

	return make(
		"blocked",
		1,
		ownedDroppers,
		requiredDroppers,
		ownedSteps,
		totalSteps,
		0,
		nextMultiplier,
		"Rebirth is not allowed yet.",
		"Rebirth is not allowed yet.",
		payoff
	)
end

return RebirthProgress
