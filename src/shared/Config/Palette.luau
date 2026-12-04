--!strict
-- Foundry color. Dark structure, saturated bays, molten heat as the accent.
-- Lighting knobs live in Ambience so this stays the material palette.

local Palette = {
	floor = Color3.fromRGB(34, 42, 78),
	floorAlt = Color3.fromRGB(28, 52, 88),
	wall = Color3.fromRGB(22, 26, 52),
	metal = Color3.fromRGB(86, 98, 128),
	dark = Color3.fromRGB(16, 18, 32),
	rail = Color3.fromRGB(255, 186, 64),
	claim = Color3.fromRGB(255, 176, 32),
	claimOwned = Color3.fromRGB(72, 168, 156),
	molten = Color3.fromRGB(255, 96, 40),
	copper = Color3.fromRGB(232, 118, 52),
	inactive = Color3.fromRGB(46, 52, 78),
	owned = Color3.fromRGB(124, 230, 150),
	apron = Color3.fromRGB(42, 36, 72),
	path = Color3.fromRGB(255, 148, 48),
	plaza = Color3.fromRGB(54, 46, 92),
	belt = Color3.fromRGB(24, 26, 38),
	slat = Color3.fromRGB(72, 226, 214),
	collector = Color3.fromRGB(42, 168, 132),
	sign = Color3.fromRGB(255, 220, 140),
	base = Color3.fromRGB(16, 18, 34),
	smoke = Color3.fromRGB(198, 206, 224),
	pad = {
		dropper = Color3.fromRGB(255, 122, 48),
		belt = Color3.fromRGB(255, 196, 72),
		upgrader = Color3.fromRGB(48, 214, 196),
		collector = Color3.fromRGB(72, 220, 130),
		floor = Color3.fromRGB(132, 152, 255),
	},
	zones = {
		Color3.fromRGB(255, 140, 48),
		Color3.fromRGB(255, 96, 122),
		Color3.fromRGB(255, 198, 72),
		Color3.fromRGB(64, 214, 176),
		Color3.fromRGB(124, 154, 255),
		Color3.fromRGB(255, 128, 186),
		Color3.fromRGB(176, 136, 255),
		Color3.fromRGB(96, 220, 128),
	},
}

function Palette.zone(index: number): Color3
	local list = Palette.zones
	local wrapped = (index % #list) + 1
	return list[wrapped]
end

return Palette
