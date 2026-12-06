local _, Q = ...
local Client, Ledger, Auctions, Rules = Q.Client, Q.Ledger, Q.Auctions, Q.Rules
local Windows = {}
Q.Windows = Windows

local function panel(title, width, height, x)
    local frame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetPoint("CENTER", x, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", edgeSize = 24,
        insets = { left = 5, right = 5, top = 5, bottom = 5 } })
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    heading:SetPoint("TOPLEFT", 18, -17)
    heading:SetText(title)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() frame:Hide() end)
    frame:Hide()
    return frame
end

local function label(parent, text, x, y)
    local widget = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    widget:SetPoint("TOPLEFT", x, -y)
    widget:SetJustifyH("LEFT")
    widget:SetText(text)
    return widget
end

local function button(parent, text, x, y, width, action)
    local widget = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    widget:SetSize(width, 24)
    widget:SetPoint("TOPLEFT", x, -y)
    widget:SetText(text)
    widget:SetScript("OnClick", action)
    return widget
end

local function input(parent, x, y, width)
    local widget = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    widget:SetSize(width, 24)
    widget:SetPoint("TOPLEFT", x, -y)
    widget:SetAutoFocus(false)
    widget:SetScript("OnEscapePressed", widget.ClearFocus)
    return widget
end

local function scroll(parent, x, y, width, height)
    local widget = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    widget:SetPoint("TOPLEFT", x, -y)
    widget:SetSize(width, height)
    local child = CreateFrame("Frame", nil, widget)
    child:SetSize(width, 1)
    widget:SetScrollChild(child)
    return widget, child
end

local function choices(parent, x, y, width, height)
    local widget, child = scroll(parent, x, y, width, height)
    local rows = {}
    return function(items, action)
        widget:SetVerticalScroll(0)
        for _, row in ipairs(rows) do row:Hide() end
        child:SetHeight(math.max(1, #items * 26))
        for index, item in ipairs(items) do
            local row = rows[index]
            if not row then
                row = button(child, "", 0, (index - 1) * 26, width, nil)
                rows[index] = row
            end
            row:SetText(item.text)
            row:SetScript("OnClick", function() action(item) end)
            row:Show()
        end
    end
end

local function people(roster)
    local items = {}
    for key, name in pairs(roster) do
        table.insert(items, { key = key, text = type(name) == "table" and name.name or name })
    end
    table.sort(items, function(a, b) return a.key < b.key end)
    return items
end

local function selectPerson(title, roster, callback)
    if not Windows.picker then
        Windows.picker = panel("Quartermaster", 310, 365, 0)
        Windows.pickTitle = label(Windows.picker, "", 18, 45)
        Windows.pickRows = choices(Windows.picker, 18, 68, 250, 273)
    end
    Windows.pickTitle:SetText(title)
    Windows.pickRows(people(roster), function(item)
        Windows.picker:Hide()
        callback(item.key, item.text)
    end)
    Windows.picker:Show()
end

function Windows.showAuction()
    if not Windows.auction then
        local frame = panel("Loot auction", 395, 350, 240)
        Windows.auction = frame
        Windows.timer = label(frame, "", 18, 44)
        Windows.item = label(frame, "", 18, 67)
        Windows.item:SetWidth(355)
        Windows.minimum = label(frame, "", 18, 96)
        Windows.amount = input(frame, 24, 118, 100)
        local function submit()
            Auctions.submit(Rules.integer(Windows.amount:GetText()))
            Windows.amount:ClearFocus()
        end
        Windows.amount:SetScript("OnEnterPressed", submit)
        Windows.bid = button(frame, "Submit bid", 135, 118, 115, submit)
        label(frame, "Bidders", 18, 157)
        local _, child = scroll(frame, 18, 181, 330, 147)
        Windows.bidChild = child
        Windows.bidders = label(child, "", 0, 0)
        frame:SetScript("OnUpdate", function()
            local auction = Auctions.display
            if not auction or auction.closed then return end
            local seconds = math.max(0, math.ceil(auction.deadline - GetTime()))
            Windows.timer:SetText(seconds > 0 and ("%d seconds remaining"):format(seconds) or "Bidding closed")
            Windows.bid:SetEnabled(seconds > 0 and not auction.sent)
        end)
    end
    Windows.amount:SetText("")
    Windows.refreshAuction()
    Windows.auction:Show()
end

function Windows.refreshAuction()
    local auction = Auctions.display
    if not Windows.auction or not auction then return end
    Windows.timer:SetText(auction.status or "Bidding open")
    Windows.item:SetText(auction.item)
    Windows.minimum:SetText(("Minimum DKP: %d"):format(auction.minimum))
    Windows.amount:SetShown(not auction.closed)
    Windows.bid:SetShown(not auction.closed)
    Windows.bid:SetText(auction.sent and "Bid sent" or "Submit bid")
    Windows.bidders:SetText(table.concat(auction.namesShown, "\n"))
    Windows.bidChild:SetHeight(math.max(1, #auction.namesShown * 16))
end

function Windows.showLoot()
    if not Windows.loot then
        local frame = panel("Master loot", 400, 420, -240)
        Windows.loot = frame
        label(frame, "Minimum DKP", 18, 52)
        Windows.lootMinimum = input(frame, 125, 46, 70)
        button(frame, "Choose enchanter", 18, 78, 140, function()
            selectPerson("Disenchanter", Client.raid(), function(key, name)
                Windows.enchanter = key
                Windows.enchanterName = name
                Windows.refreshLoot()
            end)
        end)
        Windows.enchanterLabel = label(frame, "", 166, 84)
        label(frame, "Click to auction. Shift-click to award manually.", 18, 114)
        Windows.lootRows = choices(frame, 18, 140, 337, 211)
        Windows.retry = button(frame, "Retry award", 18, 370, 125, Auctions.retry)
        Windows.cancel = button(frame, "Cancel auction", 152, 370, 125, Auctions.cancel)
    end
    Windows.lootMinimum:SetText(tostring(Ledger.db and Ledger.db.minimum or 1))
    Windows.refreshLoot()
    Windows.loot:Show()
end

function Windows.refreshLoot()
    if not Windows.loot then return end
    Windows.enchanterLabel:SetText(Windows.enchanterName or "No enchanter selected")
    local items = {}
    if Auctions.lootOpen and Client.isMaster() then
        for slot = 1, GetNumLootItems() do
            local link = Client.item(slot)
            if link then table.insert(items, { slot = slot, text = link }) end
        end
    end
    Windows.lootRows(items, function(item)
        if IsShiftKeyDown() then
            local session = Auctions.session
            selectPerson("Award " .. (item.text:match("%[([^%]]+)%]") or "loot"), Client.raid(), function(key)
                if session == Auctions.session then Auctions.manual(item.slot, item.text, key) end
            end)
        else
            Auctions.start(item.slot, item.text, Rules.integer(Windows.lootMinimum:GetText()), Windows.enchanter)
        end
    end)
    local active, pending = Auctions.active, Auctions.pending
    Windows.retry:SetEnabled(active ~= nil and active.closed and not pending)
    Windows.cancel:SetEnabled(active ~= nil and not pending)
end

local function history()
    local lines = {}
    for index = #Ledger.db.logs, 1, -1 do
        local entry = Ledger.db.logs[index]
        table.insert(lines, ("%s UTC  %s  [%s]"):format(date("!%Y-%m-%d %H:%M:%S", entry.finished), entry.item, entry.outcome))
        table.insert(lines, ("Opened %s UTC | Minimum %d | Winner %s | Recipient %s | DKP %+d"):format(
            date("!%H:%M:%S", entry.started), entry.minimum, entry.winner or "-", entry.recipient or "-", entry.dkpChange))
        for order, bid in ipairs(entry.bids) do
            table.insert(lines, ("  Bid %d: %s (%d)"):format(order, bid.player, bid.amount))
        end
        for round, results in ipairs(entry.rolls) do
            for _, roll in ipairs(results) do
                table.insert(lines, ("  Roll %d: %s (%d)"):format(round, roll.player, roll.value))
            end
        end
        table.insert(lines, "")
    end
    return #lines > 0 and table.concat(lines, "\n") or "No local auction history."
end

function Windows.showManagement()
    if not Windows.management then
        local frame = panel("Guild DKP", 540, 500, 0)
        Windows.management = frame
        Windows.balance = label(frame, "", 18, 48)
        Windows.officerControls = CreateFrame("Frame", nil, frame)
        Windows.officerControls:SetAllPoints()
        local controls = Windows.officerControls
        local player, playerLabel
        button(controls, "Choose member", 18, 76, 130, function()
            selectPerson("Adjust DKP", Client.guild(), function(key, name)
                player = key
                playerLabel:SetText(("%s (%d)"):format(name, Ledger.balance(key)))
            end)
        end)
        playerLabel = label(controls, "No member selected", 158, 82)
        local delta = input(controls, 24, 109, 90)
        button(controls, "Apply DKP change", 123, 109, 135, function()
            local amount = Rules.integer(delta:GetText())
            if not Ledger.officer(Client.me()) or not player or not Client.guild()[player] or not amount or amount == 0 then
                return Client.notice("Select a guild member and enter a nonzero signed whole number.")
            end
            Ledger.adjust(player, amount, Ledger.id())
            playerLabel:SetText(("%s (%d)"):format(Client.guild()[player].name, Ledger.balance(player)))
            delta:SetText("")
            Windows.showManagement()
        end)
        button(controls, "Force guild sync", 270, 109, 135, Ledger.sync)
        label(controls, "Local auction history", 18, 150)
        local scroller = scroll(controls, 18, 176, 480, 300)
        local copy = CreateFrame("EditBox", nil, scroller)
        copy:SetMultiLine(true)
        copy:SetAutoFocus(false)
        copy:SetFontObject(ChatFontNormal)
        copy:SetWidth(480)
        copy:SetScript("OnEscapePressed", copy.ClearFocus)
        copy:SetScript("OnTextChanged", function(self, userInput)
            if userInput then self:SetText(history()) end
        end)
        scroller:SetScrollChild(copy)
        Windows.history = copy
    end
    Windows.balance:SetText(("Your balance: %d DKP"):format(Ledger.balance(Client.me())))
    local officer = Ledger.officer(Client.me())
    Windows.officerControls:SetShown(not not officer)
    Windows.history:SetText(officer and history() or "")
    Windows.management:Show()
end

function Windows.updateManagement()
    if Windows.management and Windows.management:IsShown() then Windows.showManagement() end
end

local function canOpenLoot()
    return Auctions.lootOpen and Client.isMaster() or false
end

local function canOpenAuction()
    return Windows.auction ~= nil and Auctions.display ~= nil
end

function Windows.openLoot()
    if canOpenLoot() then Windows.showLoot() end
end

function Windows.openAuction()
    if canOpenAuction() then Windows.auction:Show() end
end

function Windows.createMinimapButton()
    if Windows.minimapButton or not Minimap or not MenuUtil or not MenuUtil.CreateContextMenu then return end

    local launcher = CreateFrame("Button", "QuartermasterMinimapButton", Minimap)
    launcher:SetSize(31, 31)
    launcher:SetPoint("CENTER", Minimap, "BOTTOMLEFT", 24, 14)
    launcher:SetFrameLevel(Minimap:GetFrameLevel() + 8)

    local icon = launcher:CreateTexture(nil, "ARTWORK")
    icon:SetSize(19, 19)
    icon:SetPoint("CENTER")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_01")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local border = launcher:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    launcher:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    launcher:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Quartermaster")
        GameTooltip:Show()
    end)
    launcher:SetScript("OnLeave", function() GameTooltip:Hide() end)
    launcher:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        MenuUtil.CreateContextMenu(self, function(_, menu)
            menu:CreateTitle("Quartermaster")
            menu:CreateButton("Guild DKP", Windows.showManagement)
            menu:CreateButton("Master Loot", Windows.openLoot):SetEnabled(canOpenLoot())
            menu:CreateButton("Loot Auction", Windows.openAuction):SetEnabled(canOpenAuction())
        end)
    end)
    Windows.minimapButton = launcher
end
