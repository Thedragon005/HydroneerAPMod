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


--Wait for main menu ????????????? Mod is failing at first now
HooksRegistered = false


local function GetGM()
    local gm = FindFirstOf("GM_Hydroneer_C")
    if gm and gm:IsValid() and not gm:GetFullName():find("Default__", 1, true) then
        return gm
    end
end

local function QuerySlot()
    local lib = StaticFindObject("/Game/BPFL_Game.Default__BPFL_Game_C")
    if not (lib and lib:IsValid()) then return nil end
    local ctx = GetGM() or FindFirstOf("BP_GameState_C")
    local out = {}
    local ok = pcall(function() lib:GetRootSaveSlot(ctx, out) end)
    if not ok or out.Slot == nil then return nil end
    local ok2, s = pcall(function() return out.Slot:ToString() end)
    if ok2 and s and s ~= "" then return s end
    return nil
end

local function GetSlotWhenReady(tries)
    local s = QuerySlot()
    if s then CurrentSlot = s; print("Slot: " .. s); return end
    if (tries or 0) < 20 then
        ExecuteWithDelay(500, function() GetSlotWhenReady((tries or 0) + 1) end)
    else
        print("Slot not available after retries")
    end
end

local function IsInGame()
    local gm = GetGM()
    return gm ~= nil and gm["InGame?"] == true
end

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

-- Execute the hooking function if in-game, for debug maybe or AP-reconnection?
ExecuteInGameThread(function()
	if HooksRegistered == false then
		if IsInGame() then
			RegisterHooks()
			print(IsInGame())
			GetSlotWhenReady()
			SaveHooks:LoadGame()
			ShopHooks:ProcessShopItems()
		end
	end
end)

ExecuteInGameThread(function()
    RegisterHook(
        "/Game/GM_Hydroneer.GM_Hydroneer_C:OnCompleted_3F15BCF84DC8092F8F59C584D5404462", -- Game finished creating
        function(context, ...)
			if HooksRegistered == false then
				if IsInGame() then
					RegisterHooks()
					print(IsInGame())
					GetSlotWhenReady()
					SaveHooks:LoadGame()
					ShopHooks:ProcessShopItems()
				end
			end
        end
    )
end)

ExecuteInGameThread(function()
    RegisterHook(
        "/Game/GM_Hydroneer.GM_Hydroneer_C:OnCompleted_04443C294CDB96DED26005BF09499B5C", -- Game finished laoding
        function(context, ...)
			if HooksRegistered == false then
				if IsInGame() then
					RegisterHooks()
					print(IsInGame())
					GetSlotWhenReady()
					SaveHooks:LoadGame()
					ShopHooks:ProcessShopItems()
				end
			end
        end
    )
end)
ExecuteInGameThread(function()
    RegisterHook(
        "/Game/BP_GameController.BP_GameController_C:ReceiveDestroyed",
        function(context, ...)
            UnregisterHooks()
        end
    )
end)
ExecuteInGameThread(function()
    RegisterHook(
        "/Game/UI/MainMenu/UI_Menu_SaveManager.UI_Menu_SaveManager_C:SaveSelected",
        function(ctx, save)
            local ok, s = pcall(function() return save:get():ToString() end)
            if ok and s and s ~= "" then
                CurrentSlot = s
                print("Slot: " .. s .. "\n")
            end
        end
    )
end)

local function UMG(name) return StaticFindObject("/Script/UMG." .. name) end
local function New(className, outer) return StaticConstructObject(UMG(className), outer) end

local ConnectUI = { widget = nil, fields = {}, dismissed = false }

local FIELD_HEIGHT = 40
local FIELD_FONT_SIZE = 20

local function AddRow(vbox, tree, label, default, isPassword)
    local text = New("TextBlock", tree)
    text:SetText(FText(label))
    vbox:AddChildToVerticalBox(text)

    local box = New("EditableTextBox", tree)
    box:SetText(FText(default or ""))
    if isPassword then box:SetIsPassword(true) end

    -- Font size: the property location depends on the engine version
    local okFont = pcall(function() box.WidgetStyle.Font.Size = FIELD_FONT_SIZE end)
    if not okFont then
        pcall(function() box.WidgetStyle.TextStyle.Font.Size = FIELD_FONT_SIZE end)
    end

    -- Taller field
    local sizeBox = New("SizeBox", tree)
    pcall(function() sizeBox:SetMinDesiredHeight(FIELD_HEIGHT) end)
    pcall(function() sizeBox:SetHeightOverride(FIELD_HEIGHT) end)
    sizeBox:SetContent(box)

    local slot = vbox:AddChildToVerticalBox(sizeBox)
    pcall(function() slot:SetPadding({ Left = 0, Top = 0, Right = 0, Bottom = 8 }) end)

    return box   -- still return the text box, so GetValues() keeps working
end

function ConnectUI:Build()
    local pc = FindFirstOf("PlayerController")
    if not (pc and pc:IsValid()) then return end

    local widget = New("UserWidget", pc)
    widget.WidgetTree = New("WidgetTree", widget)
    local tree = widget.WidgetTree

    local canvas = New("CanvasPanel", tree)
    tree.RootWidget = canvas

    -- Transparent black box, centered on screen
    local border = New("Border", tree)
    border:SetBrushColor({ R = 0, G = 0, B = 0, A = 0.75 })
    border:SetPadding({ Left = 20, Top = 20, Right = 20, Bottom = 20 })

    local slot = canvas:AddChildToCanvas(border)
    slot:SetAnchors({ Minimum = { X = 0.5, Y = 0.5 }, Maximum = { X = 0.5, Y = 0.5 } })
    slot:SetAlignment({ X = 0.5, Y = 0.5 })
    slot:SetPosition({ X = -300, Y = 50 })
    slot:SetAutoSize(false)
	slot:SetSize({ X = 500, Y = 550 })
	pcall(function() border:SetMinDesiredWidth(550) end)

    local vbox = New("VerticalBox", tree)
    border:SetContent(vbox)

    self.fields.server   = AddRow(vbox, tree, "Server",              "archipelago.gg")
    self.fields.port     = AddRow(vbox, tree, "Port",                "")
    self.fields.slot     = AddRow(vbox, tree, "Slot name",           "")
    self.fields.password = AddRow(vbox, tree, "Password (optional)", "", true)

    local row = New("HorizontalBox", tree)
	local rowSlot = vbox:AddChildToVerticalBox(row)
	pcall(function() rowSlot:SetPadding({ Left = 0, Top = 10, Right = 0, Bottom = 0 }) end)

local function AddButton(text, fill)
    local btn = New("Button", tree)
    pcall(function() btn:SetBackgroundColor({ R = 0.25, G = 0.25, B = 0.25, A = 1 }) end)

    local label = New("TextBlock", tree)
    label:SetText(FText(text))
    btn:SetContent(label)

    local bslot = row:AddChildToHorizontalBox(btn)
    pcall(function()
        bslot:SetPadding({ Left = 5, Top = 10, Right = 5, Bottom = 0 })
        if fill then
            bslot:SetSize({ SizeRule = 1, Value = 1 })   -- Fill: takes the leftover space
        else
            bslot:SetSize({ SizeRule = 0, Value = 1 })   -- Auto: only as wide as its text
        end
        bslot:SetHorizontalAlignment(fill and 0 or 3)    -- Fill / Right
    end)
    return btn
end

	self.connectBtn = AddButton("Connect", true)
	self.vanillaBtn = AddButton("Vanilla", false)
    vbox:AddChildToVerticalBox(hint)
	
    self.widget = widget
end

function ConnectUI:Show()
    if self.dismissed then return end          -- Vanilla was chosen, don't reopen

    if not (self.widget and self.widget:IsValid()) then self:Build() end

    self.widget:AddToViewport(100)

    local pc = FindFirstOf("PlayerController")
    pc.bShowMouseCursor = true
    pcall(function()
        local lib = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
        lib:SetInputMode_UIOnlyEx(pc, self.widget, 0, false)
    end)
end

function ConnectUI:Hide()
    if self.widget and self.widget:IsValid() then
        self.widget:RemoveFromParent()
        local pc = FindFirstOf("PlayerController")
        pcall(function()
            StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary"):SetInputMode_GameOnly(pc)
        end)
    end
end

function ConnectUI:GetValues()
    local function get(box) return box:GetText():ToString() end
    return {
        server   = get(self.fields.server),
        port     = tonumber(get(self.fields.port)),
        slot     = get(self.fields.slot),
        password = get(self.fields.password),   -- "" if left empty
    }
end

RegisterKeyBind(Key.F4, function()
    ExecuteInGameThread(function()
        if ConnectUI.widget and ConnectUI.widget:IsValid() and ConnectUI.widget:IsInViewport() then
            ConnectUI:Hide()
        else
            ConnectUI:Show()
        end
    end)
end)

function ConnectUI:Connect()
    local v = self:GetValues()
    if v.server == "" or not v.port or v.slot == "" then
        print("[Connect] Server, port and slot name are required\n")
        return
    end
    print(string.format("[Connect] %s:%d as %s (password: %s)\n",
        v.server, v.port, v.slot, v.password ~= "" and "yes" or "none"))
    -- call your Archipelago connect function here, then:
    -- SetConnected(true)
    self:Hide()
end

function ConnectUI:Vanilla()
    print("[Vanilla] Playing without Archipelago\n")
    self.dismissed = true
    SetConnected(true)
    self:Hide()
end

-- Left click: fire whichever button the cursor is over
RegisterKeyBind(Key.LEFT_MOUSE_BUTTON, function()
    ExecuteInGameThread(function()
        local w = ConnectUI.widget
        if not (w and w:IsValid() and w:IsInViewport()) then return end

        if ConnectUI.connectBtn:IsValid() and ConnectUI.connectBtn:IsHovered() then
            ConnectUI:Connect()
        elseif ConnectUI.vanillaBtn:IsValid() and ConnectUI.vanillaBtn:IsHovered() then
            ConnectUI:Vanilla()
        end
    end)
end)

local connected = true   -- set to true once Archipelago has connected

-- widget variable names on UI_MainMenu_C
local LOCKED_BUTTONS = {
    "NewGameButton",
    "TutorialButton",
    "SaveManagerButton",
}

local originalEnabled = {}   -- remembers the game's own state for each button

local function ApplyMenuLock(menu)
    if not (menu and menu:IsValid()) then return end
    local menuKey = menu:GetFullName()

    for _, name in ipairs(LOCKED_BUTTONS) do
        pcall(function()
            local btn = menu[name]

            local key = menuKey .. "|" .. name
            if originalEnabled[key] == nil then
                originalEnabled[key] = btn:GetIsEnabled()   -- e.g. Continue may be off when there's no save
            end

            if connected then
                btn:SetIsEnabled(originalEnabled[key])      -- restore what the game wanted
                btn:SetRenderOpacity(1.0)
            else
                btn:SetIsEnabled(false)
                btn:SetRenderOpacity(0.4)
            end
        end)
    end
end

NotifyOnNewObject("/Script/UMG.UserWidget", function(widget)
    if widget:GetClass():GetFName():ToString() == "UI_MainMenu_C" then
        ExecuteWithDelay(300, function()
            ExecuteInGameThread(function() ApplyMenuLock(widget) end)
        end)
    end
end)

function SetConnected(state)
    connected = state
    ExecuteInGameThread(function()
        for _, menu in ipairs(FindAllOf("UI_MainMenu_C") or {}) do
            if menu:IsValid() and not menu:GetFullName():find("Default__", 1, true) then
                ApplyMenuLock(menu)
            end
        end
    end)
end