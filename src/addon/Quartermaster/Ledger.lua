local _, Q = ...
local Client, Rules = Q.Client, Q.Rules
local Ledger = { minimumOfficerRank = 2 }
Q.Ledger = Ledger

function Ledger.initialize()
    QuartermasterDB = QuartermasterDB or { guilds = {} }
    Ledger.selectGuild()
end

function Ledger.selectGuild()
    local name = GetGuildInfo("player")
    if not Client.readable(name) or not name then
        Ledger.db = nil
        return
    end
    local key = GetRealmName() .. ":" .. name
    local db = QuartermasterDB.guilds[key]
    if not db then
        db = { changes = {}, logs = {}, sequence = 0, minimum = 1 }
        QuartermasterDB.guilds[key] = db
    end
    db.officerRank = math.max(Ledger.minimumOfficerRank, db.officerRank or 0)
    Ledger.db = db
end

function Ledger.setOfficerRank(rank)
    if not rank or rank < Ledger.minimumOfficerRank or rank > 9 then return false end
    Ledger.db.officerRank = rank
    return true
end

function Ledger.officer(player)
    if not Ledger.db or not player then return false end
    local rank = Client.guildRank(player)
    return rank ~= nil and rank <= Ledger.db.officerRank
end

function Ledger.balance(player)
    local total = 0
    if Ledger.db then
        for _, change in pairs(Ledger.db.changes) do
            if change.player == player then total = total + change.delta end
        end
    end
    return total
end

function Ledger.record(id, player, delta)
    if Ledger.db.changes[id] then return false end
    Ledger.db.changes[id] = { player = player, delta = delta }
    return true
end

function Ledger.id()
    local db = Ledger.db
    db.sequence = db.sequence + 1
    return ("%s:%d:%d"):format(UnitGUID("player"), GetServerTime(), db.sequence)
end

local function broadcast(id, change)
    return Client.send("GUILD", nil, "DKP", id, change.player, change.delta)
end

function Ledger.adjust(player, delta, id)
    if not Ledger.record(id, player, delta) then return end
    if not broadcast(id, Ledger.db.changes[id]) then
        Client.notice("DKP saved locally. Use Force guild sync when addon messaging is available.")
    end
end

function Ledger.receive(sender, fields)
    if not Ledger.db then return end
    local rank = Client.guildRank(sender)
    if rank == nil or rank > Ledger.db.officerRank then return end
    local kind, id, player, delta = unpack(fields)
    if kind == "RANK" then
        if rank == 0 then Ledger.setOfficerRank(Rules.integer(id)) end
    elseif kind == "DKP" and id and id:match("^[%w:-]+$") and player and #player > 0 then
        delta = Rules.integer(delta)
        if delta then Ledger.record(id, player, delta) end
    end
end

function Ledger.sync()
    if not Ledger.officer(Client.me()) or Ledger.syncing then return end
    local db, entries, failed = Ledger.db, {}, 0
    for id in pairs(db.changes) do table.insert(entries, id) end
    if Client.guildRank(Client.me()) == 0 then
        Client.send("GUILD", nil, "RANK", db.officerRank)
    end
    Ledger.syncing = true
    local function step(index)
        if Ledger.db ~= db or not Ledger.officer(Client.me()) then
            Ledger.syncing = false
            return
        end
        local id = entries[index]
        if not id then
            Ledger.syncing = false
            Client.notice(("Guild sync sent %d of %d DKP changes."):format(#entries - failed, #entries))
            return
        end
        if not broadcast(id, db.changes[id]) then failed = failed + 1 end
        C_Timer.After(0.25, function() step(index + 1) end)
    end
    step(1)
end
