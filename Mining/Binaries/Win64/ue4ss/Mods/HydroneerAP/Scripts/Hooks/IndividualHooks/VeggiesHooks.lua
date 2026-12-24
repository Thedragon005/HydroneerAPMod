---Battle-related hooks
---@class ShopHooks
local VeggiesHooks = {}
local TableHelpers = require "Utils.TableHelpers"

---Register all battle hooks
---@param hookManager HookManager
---@param dependencies table

local function ClassName(obj)
    return obj:GetClass():GetFName():ToString()      -- e.g. "BP_UncutRuby_C"
end

local function IsValidObj(obj)
    return obj ~= nil and obj:IsValid()
end

local function GetVegInfo(Veg)
    return {
        class        = ClassName(Veg),
        owner        = Veg:GetOwner(),
        attachParent = Veg:GetAttachParentActor(),
        outer        = Veg:GetOuter(),
    }
end

GlobalVeggiesDict = GlobalVeggiesDict or {}

local PARENT_VEG = "/Game/WorldObj/Items/Resources/Veg/BP_ParentVeg.BP_ParentVeg_C"
local TRACKED = {
    BP_VegTomato_C   = "Tomato",
    BP_VegCarrot_C   = "Carrot",
    BP_VegCorn_C     = "Corn",
    BP_VegOnion_C    = "Onion",
    BP_VegBroccoli_C = "Broccoli",
    BP_VegBeetroot_C = "Beetroot",
}

function VeggiesHooks:Register(hookManager, dependencies)
    local logger = dependencies.logger

    hookManager:Register(
        PARENT_VEG + ":ScaleIn",
        function(context, ...)
            self:GrowVeggies(context)
			--self.dumpProps(context, ...)
        end,
        "Veggies - ReceiveBeginPlay"
    )
    logger:info("Veggies hooks registered")
	print("Veggies hooks registered")
end

function VeggiesHooks:GrowVeggies(context)

	local veg = context:get()
    if not (veg and veg:IsValid()) then return end

    local class = veg:GetClass():GetFName():ToString()
    local key = veg:GetFullName()
    print("[Veg ScaleIn] " .. class .. " | " .. key .. "\n")  -- remove once it works

    local label = TRACKED[class]
    if not label then return end        -- not one we count


    GlobalVeggiesDict[label] = (GlobalVeggiesDict[label] or 0) + 1
	print("GlobalVeggiesDict updated : "..label.." =>"..TableHelpers.Dump(GlobalVeggiesDict[label]))

end

local CAVE_PATH = "/Game/WorldObj/WorldComposition/BP_Cave.BP_Cave_C"
local hooked = false

RegisterKeyBind(Key.F8, function()
    ExecuteInGameThread(function()
        local cave = FindFirstOf("BP_Cave_C")
        if not (cave and cave:IsValid()) then return end
        cave:GetClass():ForEachProperty(function(p)
            local name = p:GetFName():ToString()
            local ok, v = pcall(function() return cave[name] end)
            local shown = tostring(v)
            if ok and type(v) == "userdata" and v.IsValid and v:IsValid() then
                shown = v:GetFullName()
            end
            print("  " .. name .. " = " .. shown .. "\n")
        end)
    end)
end)

local CAVE_PATH = "/Game/WorldObj/WorldComposition/BP_Cave.BP_Cave_C"

GlobalRelicDict = GlobalRelicDict or {}   -- [className] = true, each relic type counted once
local caveOpenedSent = false
local hooked = false

local function OnNewRelic(className)
    print("[Relic] New relic placed: " .. className .. "\n")
    -- send your Archipelago location check here, e.g. SendLocationCheck(className)
end

local function ScanCave(cave)
    if not (cave and cave:IsValid()) then return end

    for i = 1, 4 do
        local ok, relic = pcall(function() return cave["Relic" .. i] end)
        if ok and relic and relic:IsValid() then
            local class = relic:GetClass():GetFName():ToString()
            if not GlobalRelicDict[class] then
                GlobalRelicDict[class] = true
                OnNewRelic(class)
            end
        end
    end

    local okOpen, opened = pcall(function() return cave["Opened?"] end)
    if okOpen and opened == true and not caveOpenedSent then
        caveOpenedSent = true
        print("[Relic] Secret door opened\n")
        -- send your "door opened" check here
    end
end

local function OnRelicEntered(self)
    local cave = self:get()
    ExecuteWithDelay(300, function()          -- let the Blueprint store the relic first
        ExecuteInGameThread(function() ScanCave(cave) end)
    end)
end

-- BP_Cave may not be loaded at startup, so retry until the hook registers
LoopAsync(2000, function()
    if hooked then return true end
    ExecuteInGameThread(function()
        if hooked then return end
        local ok = pcall(RegisterHook, CAVE_PATH .. ":NewRelicEntered", function() end, OnRelicEntered)
        if ok then
            hooked = true
            print("[Cave] hook registered\n")
        end
    end)
    return false
end)

return VeggiesHooks