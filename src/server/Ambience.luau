--!strict
-- Daylight foundry. These values are reapplied when the server starts, so Studio
-- lighting edits are overwritten on play. Tweak them here.
-- Lighting.Technology is not scriptable. ShadowMap stays in default.project.json.

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Layout = require(game:GetService("ReplicatedStorage").Shared.Config.Layout)
local Palette = require(game:GetService("ReplicatedStorage").Shared.Config.Palette)

local Ambience = {}

local function adopt(className: string, name: string): Instance
	local existing = Lighting:FindFirstChild(name)
	if existing ~= nil and existing.ClassName == className then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = Lighting
	return created
end

function Ambience.apply(baseplateSize: number)
	Lighting.Ambient = Color3.fromRGB(90, 96, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(180, 150, 120)
	Lighting.Brightness = 2.6
	Lighting.ClockTime = 15.6
	Lighting.GeographicLatitude = 18
	Lighting.GlobalShadows = true
	Lighting.Outlines = false
	Lighting.ExposureCompensation = 0.04
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.7
	Lighting.ShadowSoftness = 0.28
	Lighting.ColorShift_Top = Color3.fromRGB(255, 220, 180)
	Lighting.ColorShift_Bottom = Color3.fromRGB(180, 200, 220)
	Lighting.FogColor = Color3.fromRGB(255, 214, 186)
	Lighting.FogStart = 0
	Lighting.FogEnd = 100000

	local atmosphere = adopt("Atmosphere", "FoundryAtmosphere") :: Atmosphere
	atmosphere.Density = 0.26
	atmosphere.Offset = 0.12
	atmosphere.Color = Color3.fromRGB(255, 214, 186)
	atmosphere.Decay = Color3.fromRGB(110, 150, 170)
	atmosphere.Glare = 0.12
	atmosphere.Haze = 1.3

	local correction = adopt("ColorCorrectionEffect", "FoundryColor") :: ColorCorrectionEffect
	correction.Saturation = 0.18
	correction.Contrast = 0.06
	correction.Brightness = 0.02
	correction.TintColor = Color3.fromRGB(255, 246, 236)
	correction.Enabled = true

	local bloom = adopt("BloomEffect", "FoundryBloom") :: BloomEffect
	bloom.Intensity = 0.35
	bloom.Size = 18
	bloom.Threshold = 1.15
	bloom.Enabled = true

	local sun = adopt("SunRaysEffect", "FoundrySun") :: SunRaysEffect
	sun.Intensity = 0.07
	sun.Spread = 0.12
	sun.Enabled = true

	local size = math.max(512, baseplateSize)
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate == nil or not baseplate:IsA("BasePart") then
		local created = Instance.new("Part")
		created.Name = "Baseplate"
		created.Anchored = true
		created.Locked = true
		created.Parent = Workspace
		baseplate = created
	end
	baseplate.Anchored = true
	baseplate.Size = Vector3.new(size, Layout.baseplateThickness, size)
	baseplate.Position = Vector3.new(0, Layout.baseplateCenterY(), 0)
	baseplate.Color = Palette.base
	baseplate.Material = Enum.Material.Concrete
	baseplate.TopSurface = Enum.SurfaceType.Smooth
	baseplate.BottomSurface = Enum.SurfaceType.Smooth
end

return Ambience
