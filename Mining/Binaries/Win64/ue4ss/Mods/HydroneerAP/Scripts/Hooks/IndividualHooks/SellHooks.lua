---Sell-related hooks (Jeweller)
---Counts forged/craftable items sold at the Jeweller, keyed by material + item name
---(e.g. "IronSword").
---@class SellHooks
local SellHooks = {}
local TableHelpers = require "Utils.TableHelpers"

local JEWELLER = "/Game/WorldObj/WorldComposition/BP_Jeweller.BP_Jeweller_C"

---------------------------------------------------------------------------
-- Config
---------------------------------------------------------------------------

-- Blueprint struct field names inside CraftedMaterials (GUID suffix included)
local RESOURCE_FIELD = "Resource_3_CDB91F804F0CE0577D10B3BF85DC6D96"
local WEIGHT_FIELD   = "Weight_9_E0392D0F418E30BE21013C98B25D0507"

-- The first CraftedMaterials entry must have at least this weight to count
local MIN_WEIGHT     = 100

-- Dump class properties to see what the real data looks like.
-- Set DEBUG_DISCOVER to false once the layout is known.
local DEBUG_DISCOVER = false
local DISCOVER_EVERY_ITEM = false   -- true = dump on every item, not just the first of each class

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

-- Quantity of each item sold, keyed by short name: { IronSword = 3, GoldRing = 1, ... }
GlobalSoldItems = GlobalSoldItems or {}

-- Last known sell-box contents, per jeweller instance (list of keys)
local lastSnapshot = {}
-- Classes already dumped by Discover
local discovered = {}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function ClassName(obj)
    return obj:GetClass():GetFName():ToString()      -- e.g. "BP_CraftedSword_C"
end

local function IsValidObj(obj)
    return obj ~= nil and obj:IsValid()
end

-- "BP_CraftedSword_C" -> "CraftedSword"
local function ShortName(class)
    return class:match("^BP_(.+)_C$") or class
end

local function IsGrocer(jeweller)
    local ok, v = pcall(function() return jeweller["IsGrocer?"] end)
    return ok and v == true
end

-- All forged items appear to be BP_Crafted*_C (children of BP_ParentCraftedResource_C)
local function IsCraftable(class)
    return class:match("^BP_Crafted") ~= nil
end

local function CheckWeight(weight)
    return weight ~= nil and weight >= MIN_WEIGHT
end

local function CountSold(key)
    GlobalSoldItems[key] = (GlobalSoldItems[key] or 0) + 1
    print("GlobalSoldItems updated : " .. key .. " => " .. TableHelpers.Dump(GlobalSoldItems[key]))
end

---Dump a class's properties (and its parents') to learn what a sellable item exposes
local function Discover(item, class)
    if not DEBUG_DISCOVER then return end
    if not DISCOVER_EVERY_ITEM and discovered[class] then return end
    discovered[class] = true

    print("[SellHooks] DISCOVER " .. item:GetFullName())

    local ok, err = pcall(function()
        local cls = item:GetClass()
        while cls and cls:IsValid() do
            print("  -- " .. cls:GetFullName())
            cls:ForEachProperty(function(prop)
                print("     " .. prop:GetFName():ToString() .. " : " .. prop:GetClass():GetFName():ToString())
            end)
            cls = cls:GetSuperStruct()
        end
    end)
    if not ok then print("[SellHooks] DISCOVER failed: " .. tostring(err)) end
end

---Primary material = the FIRST entry of CraftedMaterials
---"BP_BarIron_C" -> "Iron", plus that entry's weight
---@return string|nil material, number|nil weight
local function GetMaterial(item)
    local material, weight = nil, nil
    local done = false

    local ok, err = pcall(function()
        item.CraftedMaterials:ForEach(function(_, elem)
            if done then return end
            done = true

            local entry = elem:get()
            local res = entry[RESOURCE_FIELD]
            if res == nil then return end

            local barClass = res:GetFName():ToString()          -- "BP_BarIron_C"
            material = barClass:match("^BP_Bar(.+)_C$") or barClass
            weight = entry[WEIGHT_FIELD]
        end)
    end)

    if not ok then print("[SellHooks] GetMaterial failed: " .. tostring(err)) end
    return material, weight
end

-- "BP_CraftedSword_C" + "Iron" -> "IronSword"
local function ItemKey(class, material)
    local base = class:match("^BP_Crafted(.+)_C$") or ShortName(class)
    return material .. base
end

---Read ItemsToSell directly -> list of keys like "IronSword" (craftables only)
local function SnapshotItems(jeweller)
    local out = {}
    local ok = pcall(function()
        jeweller.ItemsToSell:ForEach(function(_, elem)
            local item = elem:get()
            if not IsValidObj(item) then return end

            local class = ClassName(item)
            Discover(item, class)   -- also dumps non-matching classes so missed types are visible

            if not IsCraftable(class) then return end

            local material, weight = GetMaterial(item)
            if not material or not CheckWeight(weight) then return end

            out[#out + 1] = ItemKey(class, material)
        end)
    end)
    return ok and out or {}
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------

---@param hookManager HookManager
---@param dependencies table
function SellHooks:Register(hookManager, dependencies)
    local logger = dependencies.logger

    hookManager:Register(
        JEWELLER .. ":UpdateSalePrice",
        function(context, ...)
            self:UpdateSalePrice(context)
        end,
        "Jeweller - UpdateSalePrice"
    )
    hookManager:Register(
        JEWELLER .. ":SpawnCash",
        function(context, ...)
            self:SpawnCash(context)
        end,
        "Jeweller - SpawnCash"
    )
    logger:info("Sell hooks registered")
end

---------------------------------------------------------------------------
-- Hook handlers
---------------------------------------------------------------------------

---Keep a fresh copy of the sell box contents (fires whenever the price is recalculated)
function SellHooks:UpdateSalePrice(context)
    local jeweller = context:get()
    if not IsValidObj(jeweller) then return end

    local snap = SnapshotItems(jeweller)
    if #snap > 0 then
        lastSnapshot[jeweller:GetFullName()] = snap
    end
end

---Commit the sale when the payout is spawned
function SellHooks:SpawnCash(context)
    local jeweller = context:get()
    if not IsValidObj(jeweller) then return end
    if IsGrocer(jeweller) then return end

    local key = jeweller:GetFullName()
    local items = SnapshotItems(jeweller)                       -- live array, if not yet cleared
    if #items == 0 then items = lastSnapshot[key] or {} end     -- fall back to cached copy
    lastSnapshot[key] = nil

    for _, name in ipairs(items) do
        CountSold(name)
    end
    print("Sold " .. #items .. " craftables: " .. TableHelpers.Dump(items))
end

return SellHooks