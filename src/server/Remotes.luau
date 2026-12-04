--!strict

local Contract = require(game:GetService("ReplicatedStorage").Shared.Contract)

export type RemoteSet = {
	folder: Folder,
	requestPurchase: RemoteEvent,
	requestRebirth: RemoteEvent,
	snapshot: RemoteEvent,
	purchaseResult: RemoteEvent,
}

local Remotes = {}

local function adopt(parent: Instance, name: string, className: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing ~= nil then
		if existing.ClassName == className then
			return existing
		end
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

local function asFolder(instance: Instance): Folder
	if instance:IsA("Folder") then
		return instance
	end
	error("Expected Remotes to be a Folder")
end

local function asRemote(instance: Instance): RemoteEvent
	if instance:IsA("RemoteEvent") then
		return instance
	end
	error("Expected a RemoteEvent")
end

function Remotes.create(parent: Instance): RemoteSet
	local folder = asFolder(adopt(parent, Contract.RemotesFolderName, "Folder"))
	local names = Contract.Remotes
	return {
		folder = folder,
		requestPurchase = asRemote(adopt(folder, names.RequestPurchase, "RemoteEvent")),
		requestRebirth = asRemote(adopt(folder, names.RequestRebirth, "RemoteEvent")),
		snapshot = asRemote(adopt(folder, names.Snapshot, "RemoteEvent")),
		purchaseResult = asRemote(adopt(folder, names.PurchaseResult, "RemoteEvent")),
	}
end

return Remotes
