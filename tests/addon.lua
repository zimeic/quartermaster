local Q = {}
local folder = "src/addon/Quartermaster/"
local toc = assert(io.open(folder .. "Quartermaster.toc"))
for line in toc:lines() do
    if line:match("%.lua$") then assert(loadfile(folder .. line)) end
end
toc:close()
for _, module in ipairs({ "Rules", "Client", "Ledger", "Auctions" }) do
    assert(loadfile(folder .. module .. ".lua"))("Quartermaster", Q)
end

local Rules, Client, Ledger, Auctions = Q.Rules, Q.Client, Q.Ledger, Q.Auctions
local function equal(actual, expected)
    assert(actual == expected, ("expected %s, got %s"):format(tostring(expected), tostring(actual)))
end

local function lot()
    return { deadline = 20, minimum = 10, bids = {}, byPlayer = {} }
end

local auction = lot()
equal(Rules.result(auction, math.random), nil)
assert(not Rules.bid(auction, "a", 9, 100, 0))
assert(not Rules.bid(auction, "a", 20.5, 100, 0))
assert(not Rules.bid(auction, "a", 101, 100, 0))
assert(not Rules.bid(auction, "a", 25, 100, 20))
assert(Rules.bid(auction, "a", 25, 100, 19.9))
assert(not Rules.bid(auction, "a", 26, 100, 19.9))
local winner, price = Rules.result(auction, math.random)
equal(winner, "a")
equal(price, 10)
assert(Rules.bid(auction, "b", 15, 100, 1))
assert(Rules.bid(auction, "c", 30, 100, 2))
winner, price = Rules.result(auction, math.random)
equal(winner, "c")
equal(price, 25)
assert(Rules.bid(auction, "d", 30, 100, 3))
local numbers, rolls = { 100, 100, 20, 99 }, nil
winner, price, rolls = Rules.result(auction, function() return table.remove(numbers, 1) end)
equal(winner, "d")
equal(price, 30)
equal(#rolls, 2)
equal(rolls[1][1].value, 100)
equal(rolls[2][2].value, 99)
print("PASS auction rules")

local now, items, timers, messages, awards = 0, {}, {}, {}, {}
local roster = {
    host = { name = "Host", index = 0 }, a = { name = "A", index = 3 },
    b = { name = "B", index = 2 }, enchanter = { name = "Enchanter", index = 1 },
}
local currentPlayer, currentMaster = "host", "host"
local function raid()
    local names = {}
    for key, member in pairs(roster) do names[key] = member.name end
    return names
end

function GetGuildInfo() return "Guild" end
function GetRealmName() return "Realm" end
function GetServerTime() return 100000 + now end
function GetTime() return now end
function UnitGUID() return "Player-1" end
function GetLootSourceInfo() return "Creature-1" end
C_Timer = { After = function(delay, callback) table.insert(timers, { now + delay, callback }) end }
local function advance(seconds)
    local untilTime = now + seconds
    while #timers > 0 do
        table.sort(timers, function(a, b) return a[1] < b[1] end)
        if timers[1][1] > untilTime then break end
        local timer = table.remove(timers, 1)
        now = timer[1]
        timer[2]()
    end
    now = untilTime
end

Client.me = function() return currentPlayer end
Client.master = function() return currentMaster end
Client.guild, Client.raid = function() return roster end, raid
Client.item = function(slot) return items[slot] end
Client.give = function(slot, recipient)
    table.insert(awards, { slot = slot, recipient = recipient })
    return true
end
Client.notice = function() end
C_ChatInfo = { SendAddonMessage = function(_, payload, channel, target)
    table.insert(messages, { channel = channel, target = target, fields = Client.decode(payload) })
    return 0
end }
Q.Windows = { refreshLoot = function() end, showAuction = function() end, refreshAuction = function() end }
Ledger.initialize()
equal(Ledger.db.officerRank, 2)
Ledger.db.officerRank = 1
local existingGuild = Ledger.db
Ledger.initialize()
equal(Ledger.db, existingGuild)
equal(Ledger.db.officerRank, 2)
assert(Ledger.officer("host") and Ledger.officer("enchanter") and Ledger.officer("b"))
assert(not Ledger.officer("a"))
assert(not Ledger.setOfficerRank(1))
Ledger.receive("host", { "RANK", "1" })
equal(Ledger.db.officerRank, 2)
Ledger.receive("b", { "RANK", "3" })
equal(Ledger.db.officerRank, 2)
Ledger.receive("host", { "RANK", "3" })
Ledger.selectGuild()
assert(Ledger.officer("a"))
Ledger.receive("host", { "RANK", "2" })
assert(not Ledger.officer("a"))
Ledger.receive("a", { "DKP", "invalid-writer", "a", "100" })
equal(Ledger.balance("a"), 0)
Ledger.receive("host", { "DKP", "seed-a", "a", "100" })
Ledger.receive("host", { "DKP", "seed-a", "a", "100" })
Ledger.receive("b", { "DKP", "seed-b", "b", "100" })
equal(Ledger.balance("a"), 100)
Ledger.sync()
advance(1)
equal(#messages, 3)
equal(messages[1].fields[1], "RANK")
print("PASS permission checks, guild sync, and transaction deduplication")

local playerRank, playerRankIndex
function GetGuildInfo(unit)
    equal(unit, "player")
    return "Guild", playerRank, playerRankIndex
end
currentPlayer = "unlisted"
for _, example in ipairs({
    { "Firstbound", 0 }, { "High Warden", 1 }, { "Oathkeeper", 2 },
    { "Helping Hand", 3 }, { "Kindred", 4 },
}) do
    playerRank, playerRankIndex = example[1], 5
    local order, label = Client.guildRank(currentPlayer)
    equal(order, example[2])
    equal(label, playerRank)
    equal(Ledger.officer(currentPlayer), example[2] <= 2)
end
playerRank, playerRankIndex = "High Warden", nil
assert(Ledger.officer(currentPlayer))
local previousRosterRank = roster.b.index
roster.b.rank, roster.b.index = "Oathkeeper", nil
assert(Ledger.officer("b"))
roster.b.rank, roster.b.index = "Kindred", 1
assert(not Ledger.officer("b"))
roster.b.rank, roster.b.index = nil, previousRosterRank
currentPlayer, playerRank, playerRankIndex = "host", nil, nil
print("PASS named guild ranks without a matching local roster entry")

local function start()
    items[1] = "[Item]"
    Auctions.lootOpen, Auctions.session = true, (Auctions.session or 0) + 1
    Auctions.start(1, items[1], 10, "enchanter")
    assert(Auctions.active)
    return Auctions.active
end

local function bid(lot, player, amount)
    Auctions.receive(player, roster[player].name, "WHISPER", { "BID", lot.id, tostring(amount) })
end

local function clear()
    items[1] = nil
    Auctions.cleared(1)
end

local tied = start()
bid(tied, "a", 70)
bid(tied, "b", 70)
equal(messages[#messages - 1].fields[3], "A")
equal(messages[#messages].fields[3], "B")
equal(#messages[#messages].fields, 3)
local random = math.random
local tieRolls = { 1, 100 }
math.random = function() return table.remove(tieRolls, 1) end
advance(20)
math.random = random
equal(messages[#messages].fields[3], "B")
equal(awards[#awards].recipient, "b")
equal(Ledger.balance("b"), 100)
clear()
Auctions.cleared(1)
equal(Ledger.balance("b"), 30)
equal(Ledger.balance("a"), 100)
equal(#Ledger.db.logs, 1)
equal(Ledger.db.logs[1].bids[1].amount, 70)
equal(Ledger.db.logs[1].rolls[1][2].value, 100)
equal(Ledger.db.logs[1].dkpChange, -70)

start()
advance(20)
equal(awards[#awards].recipient, "enchanter")
clear()
equal(Ledger.db.logs[2].outcome, "disenchant")
equal(Ledger.db.logs[2].dkpChange, 0)

local failed = start()
bid(failed, "a", 25)
advance(24)
assert(not Auctions.pending)
equal(Ledger.balance("a"), 100)
Auctions.manual(1, items[1], "b")
clear()
equal(Ledger.db.logs[3].outcome, "manual override")
equal(Ledger.balance("a"), 100)
equal(Ledger.balance("b"), 30)

local retry = start()
bid(retry, "a", 25)
advance(24)
Auctions.retry()
clear()
equal(Ledger.balance("a"), 90)
equal(Ledger.db.logs[4].dkpChange, -10)
print("PASS auction messages, confirmed award, disenchant, failed award, manual override, and retry")

currentPlayer = "a"
Auctions.receive("b", "B", "RAID", { "OPEN", "rogue", "10", GetServerTime(), "Item" })
assert(Auctions.display.id ~= "rogue")
Auctions.receive("host", "Host", "RAID", { "OPEN", "next", "10", GetServerTime(), "Item" })
Auctions.submit(20)
equal(messages[#messages].channel, "WHISPER")
equal(messages[#messages].target, "Host")
equal(messages[#messages].fields[3], "20")
local count = #messages
Auctions.submit(30)
equal(#messages, count)
Auctions.receive("host", "Host", "RAID", { "NAME", "next", "A" })
Auctions.receive("host", "Host", "RAID", { "END", "next", "A" })
equal(Auctions.display.namesShown[1], "A")
equal(Auctions.display.status, "A")
print("PASS raid client bid and results")

assert(loadfile(folder .. "Windows.lua"))("Quartermaster", Q)
local Windows = Q.Windows
local function noop() end
local officerControlsShown
Windows.management = { Show = noop }
Windows.balance = { SetText = noop }
Windows.officerControls = { SetShown = function(_, shown) officerControlsShown = shown end }
Windows.history = { SetText = noop }
date = os.date
currentPlayer, playerRank = "unlisted", "High Warden"
Windows.showManagement()
equal(officerControlsShown, true)
playerRank = "Helping Hand"
Windows.showManagement()
equal(officerControlsShown, false)
currentPlayer, playerRank = "a", nil
print("PASS Guild DKP officer interface visibility")

local texture = { SetSize = noop, SetPoint = noop, SetTexture = noop, SetTexCoord = noop }
local launcher = {
    SetSize = noop, SetPoint = noop, SetFrameLevel = noop, SetHighlightTexture = noop,
    CreateTexture = function() return texture end,
    SetScript = function(self, event, callback) self[event] = callback end,
}
local created, entries, opened = 0, {}, nil
Minimap = { GetFrameLevel = function() return 1 end }
GameTooltip = { Hide = noop }
function CreateFrame(kind, name, parent)
    equal(kind, "Button")
    equal(name, "QuartermasterMinimapButton")
    equal(parent, Minimap)
    created = created + 1
    return launcher
end
MenuUtil = { CreateContextMenu = function(owner, populate)
    equal(owner, launcher)
    entries = {}
    populate(owner, {
        CreateTitle = noop,
        CreateButton = function(_, text, callback)
            local entry = { enabled = true, open = callback }
            entries[text] = entry
            return { SetEnabled = function(_, enabled) entry.enabled = enabled end }
        end,
    })
end }
Windows.showManagement = function() opened = "dkp" end
Windows.showLoot = function() opened = "loot" end
Windows.createMinimapButton()
Windows.createMinimapButton()
equal(created, 1)

launcher:OnClick()
equal(entries["Master Loot"].enabled, false)
equal(entries["Loot Auction"].enabled, false)
entries["Guild DKP"].open()
equal(opened, "dkp")

currentPlayer = "host"
Windows.auction = { Show = function() opened = "auction" end }
launcher:OnClick()
equal(entries["Master Loot"].enabled, true)
equal(entries["Loot Auction"].enabled, true)
entries["Master Loot"].open()
equal(opened, "loot")
entries["Loot Auction"].open()
equal(opened, "auction")

Auctions.lootOpen = false
entries["Master Loot"].open()
equal(opened, "auction")
launcher:OnClick()
equal(entries["Master Loot"].enabled, false)
print("PASS minimap menu actions and availability")
