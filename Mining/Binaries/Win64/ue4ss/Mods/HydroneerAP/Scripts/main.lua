-- HydroneerAP mod
-- Created by UE4SS Lua Debugger
Logger     = require "Logger"
Hooks      = require "Hooks.index"
--Data       = require "Data"
--Debug      = require "Archipelago.Debug"
--Storage    = require "Storage.index" ---@type Storage
--Inventory  = require "Game.Inventory"
--Capacities = require "Game.Capacities"
--Characters = require "Game.Characters"
--Quests     = require "Game.Quests"
--Save       = require "Game.Save"
--ClientBP   = require "Game.ClientBP"
--Battle     = require "Game.Battle"
--CONSTANTS  = require "Constants.index"
Utils      = require "Utils.index"
--Commands   = require "Commands"

Archipelago	= require "Archipelago"
InGameUI 	= require "Archipelago.InGameUI"

HooksRegistered = false

print("[HydroneerAP] Mod loaded!")
Logger:initialize()   -- sets logFile so Logger doesn't fall back to Debug.print

local function RegisterHooks()
	print("[HydroneerAP - Hooks] - Loading completed, registering hooks\n")
	local ok, err = pcall(function() Hooks:Register() end)
	HooksRegistered = true
	if not ok then
		print("[HydroneerAP - Hooks] - Hooks:Register failed: " .. tostring(err) .. "\n")
	end
end
local function UnregisterHooks()
	print("[HydroneerAP - Hooks] - Player exiting, removing hooks\n")
	local ok, err = pcall(function() Hooks:Unregister() end)
	HooksRegistered = false
	if not ok then
		print("[HydroneerAP - Hooks] - Hooks:Unregister failed: " .. tostring(err) .. "\n")
	end
end