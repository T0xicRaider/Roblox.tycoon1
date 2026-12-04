--!strict
-- Compact numbers for cash, prices, and multipliers. Pure Luau so UI and tests share it.

local SUFFIXES = { "K", "M", "B", "T" }

local Format = {}

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function trimZeros(text: string): string
	local trimmed = string.gsub(text, "0+$", "")
	trimmed = string.gsub(trimmed, "%.$", "")
	return trimmed
end

function Format.compact(value: number): string
	if not finite(value) then
		return "0"
	end

	local negative = value < 0
	local amount = math.abs(value)
	local tier = 0
	while amount >= 1000 and tier < #SUFFIXES do
		amount /= 1000
		tier += 1
	end
	if tier < #SUFFIXES and amount >= 999.95 then
		amount /= 1000
		tier += 1
	end

	local suffix = if tier == 0 then "" else SUFFIXES[tier]
	local body: string
	if suffix == "" then
		if math.abs(amount - math.floor(amount + 1e-4)) < 0.001 then
			body = tostring(math.floor(amount + 0.5))
		elseif amount < 10 then
			body = trimZeros(string.format("%.2f", amount))
		else
			body = trimZeros(string.format("%.1f", amount))
		end
	elseif amount >= 100 then
		body = tostring(math.floor(amount + 0.5))
	else
		body = trimZeros(string.format("%.1f", amount))
	end

	if body == "" then
		body = "0"
	end
	if negative and body ~= "0" then
		return "-" .. body .. suffix
	end
	return body .. suffix
end

function Format.multiplier(value: number): string
	if not finite(value) then
		return "x1"
	end
	local rounded = math.floor(value * 100 + 0.5) / 100
	local text = trimZeros(string.format("%.2f", rounded))
	if text == "" then
		text = "0"
	end
	return "x" .. text
end

return Format
