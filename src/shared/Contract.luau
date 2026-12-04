--!strict
-- Frozen API for the hybrid tycoon. Gameplay, economy, and UI all import this module.
-- Do not add required fields or rename remotes, tags, or attributes.

export type UpgradeKind = "dropper" | "belt" | "upgrader" | "collector" | "floor"

export type UpgradeConfig = {
	id: string,
	displayName: string,
	description: string,
	kind: UpgradeKind,
	cost: number,
	requires: { string },
	cashPerDrop: number?,
	dropInterval: number?,
	valueMultiplier: number?,
	beltSpeed: number?,
}

export type RebirthConfig = {
	minimumOwnedDroppers: number,
	baseCost: number,
	costGrowth: number,
	multiplierPerRebirth: number,
}

export type EconomyConfig = {
	startingCash: number,
	rebirth: RebirthConfig,
	upgrades: { UpgradeConfig },
}

export type TycoonSnapshot = {
	cash: number,
	rebirths: number,
	multiplier: number,
	incomePerSecond: number,
	owned: { [string]: boolean },
	nextRebirthCost: number,
	canRebirth: boolean,
}

local Contract = {
	RemotesFolderName = "Remotes",
	Remotes = {
		RequestPurchase = "RequestPurchase",
		RequestRebirth = "RequestRebirth",
		Snapshot = "Snapshot",
		PurchaseResult = "PurchaseResult",
	},
	Tags = {
		Plot = "TycoonPlot",
		Pad = "TycoonPad",
		Dropper = "TycoonDropper",
		Collector = "TycoonCollector",
		Belt = "TycoonBelt",
		Claim = "TycoonClaim",
	},
	Attributes = {
		Cash = "Cash",
		Rebirths = "Rebirths",
		Multiplier = "Multiplier",
		IncomePerSecond = "IncomePerSecond",
		UpgradeId = "UpgradeId",
		OwnerUserId = "OwnerUserId",
		Cost = "Cost",
		Owned = "Owned",
	},
	PlotCount = 6,
	Theme = "Foundry",
}

return Contract
