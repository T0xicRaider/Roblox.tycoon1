--!strict
-- The line shown after the server accepts a purchase.
-- An id is only turned into a name when it matches a known upgrade. Anything else stays generic,
-- so a stray remote payload is never printed on the banner.

local PurchaseNotice = {}

local GENERIC = "Added to your bay."
local MAX_NAME = 48

local function cleanName(value: any): string?
	if typeof(value) ~= "string" then
		return nil
	end
	local trimmed = string.gsub(value, "^%s*(.-)%s*$", "%1")
	if trimmed == "" or #trimmed > MAX_NAME or string.match(trimmed, "%c") ~= nil then
		return nil
	end
	return trimmed
end

function PurchaseNotice.line(upgradeId: any, upgrades: { any }): string
	if typeof(upgradeId) ~= "string" or upgradeId == "" or typeof(upgrades) ~= "table" then
		return GENERIC
	end
	for _, upgrade in ipairs(upgrades) do
		if typeof(upgrade) == "table" and upgrade.id == upgradeId then
			local name = cleanName(upgrade.displayName)
			if name == nil then
				return GENERIC
			end
			return name .. " added to your bay."
		end
	end
	return GENERIC
end

return PurchaseNotice
