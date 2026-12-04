--!strict
-- This file is the Client LocalScript, so Ui and TycoonClient are its children.

local Ui = require(script:WaitForChild("Ui"))
local TycoonClient = require(script:WaitForChild("TycoonClient"))

Ui.start()
TycoonClient.start()
