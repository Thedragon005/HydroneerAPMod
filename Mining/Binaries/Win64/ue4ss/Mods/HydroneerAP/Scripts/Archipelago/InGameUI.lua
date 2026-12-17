local function UMG(name) return StaticFindObject("/Script/UMG." .. name) end
local function New(className, outer) return StaticConstructObject(UMG(className), outer) end
local StatsUI = { widget = nil, text = nil, visible = false, looping = false }

-- Fixed display order (pairs() order is random in Lua)
local SECTIONS = {
    { title = "ORES",    dict = "GlobalOreDict",
      keys = { "OreIron", "OreGold", "OreCloutium", "OreCorestone", "OreScrap", "OreShard" } },
	{ title = "GEMS",    dict = "GlobalOreDict",
      keys = { "GemSaphire", "GemRuby", "GemEmerald", "GemDiamond", "GemOnyx" } },
    { title = "VEGGIES", dict = "GlobalVeggiesDict",
      keys = { "Tomato", "Carrot", "Corn", "Onion", "Broccoli", "Beetroot" } },
    { title = "QUESTS",  dict = "GlobalQuestDict",
      keys = { "Farming", "Prospecting", "Crafting",
               "KingGuard01", "KingGuard02", "KingGuard03", "KingGuard04", "King" } },
}

local function FormatValue(v)
    if type(v) == "boolean" then return v and "Done" or "-" end
    return tostring(v or 0)
end

local function BuildStatsText()
    local lines = {}
    for _, section in ipairs(SECTIONS) do
        local dict = _G[section.dict] or {}          -- looked up each time, so reassigned tables still work
        table.insert(lines, "-- " .. section.title .. " --")
        for _, key in ipairs(section.keys) do
            table.insert(lines, string.format("%s: %s", key, FormatValue(dict[key])))
        end
        table.insert(lines, "")
    end
    return table.concat(lines, "\n")
end

function StatsUI:Build()
    local pc = FindFirstOf("PlayerController")
    if not (pc and pc:IsValid()) then return end

    local widget = New("UserWidget", pc)
    widget.WidgetTree = New("WidgetTree", widget)
    local tree = widget.WidgetTree

    local canvas = New("CanvasPanel", tree)
    tree.RootWidget = canvas

    local border = New("Border", tree)
    border:SetBrushColor({ R = 0, G = 0, B = 0, A = 0.6 })
    border:SetPadding({ Left = 15, Top = 12, Right = 15, Bottom = 12 })

    local slot = canvas:AddChildToCanvas(border)
    slot:SetAnchors({ Minimum = { X = 1, Y = 0 }, Maximum = { X = 1, Y = 0 } })  -- top-right corner
    slot:SetAlignment({ X = 1, Y = 0 })
    slot:SetPosition({ X = -20, Y = 60 })
    local okAuto = pcall(function() slot:SetAutoSize(true) end)
    if not okAuto then slot:SetSize({ X = 260, Y = 560 }) end

    local text = New("TextBlock", tree)
	text:SetText(FText(BuildStatsText()))

	local FONT_SIZE = 14
	local ok = pcall(function() text.Font.Size = FONT_SIZE end)
		if not ok then
			pcall(function()
			local f = text:GetFont()
			f.Size = FONT_SIZE
			text:SetFont(f)
		end)
	end

border:SetContent(text)
    text:SetText(FText(BuildStatsText()))
    border:SetContent(text)

    -- Purely informational: clicks pass through, no cursor, game input untouched
    widget:SetVisibility(3)   -- HitTestInvisible

    self.widget = widget
    self.text = text
end

function StatsUI:Refresh()
    if self.text and self.text:IsValid() then
        self.text:SetText(FText(BuildStatsText()))
    end
end

function StatsUI:Show()
    if not (self.widget and self.widget:IsValid()) then self:Build() end
    if not self.widget then return end

    self.widget:AddToViewport(50)
    self.visible = true
    self:Refresh()

    -- Keep it up to date while visible (runs every 500 ms, stops itself when hidden)
    if not self.looping then
        self.looping = true
        LoopAsync(500, function()
            if not self.visible then
                self.looping = false
                return true                        -- true = stop the loop
            end
            ExecuteInGameThread(function() self:Refresh() end)
            return false
        end)
    end
end

function StatsUI:Hide()
    self.visible = false
    if self.widget and self.widget:IsValid() then
        self.widget:RemoveFromParent()
    end
end

RegisterKeyBind(Key.F5, function()
    ExecuteInGameThread(function()
        if StatsUI.visible and StatsUI.widget and StatsUI.widget:IsValid() then
            StatsUI:Hide()
        else
            StatsUI:Show()
        end
    end)
end)