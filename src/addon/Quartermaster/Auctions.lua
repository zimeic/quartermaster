local _, Q = ...
local Client, Ledger, Rules = Q.Client, Q.Ledger, Q.Rules
local Auctions = { duration = 20 }
Q.Auctions = Auctions

local function announce(auction, kind, value)
    return Client.send("RAID", nil, kind, auction.id, value)
end

local function source(slot)
    if not GetLootSourceInfo then return end
    local guid = GetLootSourceInfo(slot)
    if Client.readable(guid) then return guid end
end

function Auctions.give(slot, link, recipient, auction)
    if Auctions.pending or not Auctions.lootOpen or not Client.isMaster() or Client.item(slot) ~= link then
        Client.notice("Open the original loot window before attempting the award.")
        return
    end
    local pending = { slot = slot, auction = auction, recipient = recipient, session = Auctions.session }
    Auctions.pending = pending
    local accepted, reason = Client.give(slot, recipient)
    if not accepted then
        Auctions.pending = nil
        Client.notice(reason)
        return
    end
    C_Timer.After(4, function()
        if Auctions.pending == pending then
            Auctions.pending = nil
            Client.notice("The game has not confirmed the award. Check the loot window before retrying.")
            Q.Windows.refreshLoot()
        end
    end)
end

function Auctions.retry()
    local auction = Auctions.active
    if not auction or not auction.closed or not auction.localHost or not auction.recipient then return end
    if auction.session ~= Auctions.session and (not auction.source or source(auction.slot) ~= auction.source) then
        Client.notice("The original loot slot could not be verified. Use the manual award path.")
        return
    end
    if Ledger.db ~= auction.db or (auction.price > 0 and Ledger.balance(auction.recipient) < auction.price) then
        Client.notice("The DKP ledger changed. Resolve the award manually.")
        return
    end
    Auctions.give(auction.slot, auction.link, auction.recipient, auction)
end

function Auctions.finish(auction)
    if Auctions.active ~= auction then return end
    local winner, price, rolls = Rules.result(auction, math.random)
    local recipient = winner or auction.enchanter
    auction.closed, auction.recipient, auction.price = true, recipient, price
    auction.winner, auction.rolls = winner, rolls
    auction.status = winner and auction.names[winner] or ("Disenchant: " .. auction.names[recipient])
    announce(auction, "END", auction.status)
    Q.Windows.refreshAuction()
    Auctions.retry()
    Q.Windows.refreshLoot()
end

function Auctions.start(slot, link, minimum, enchanter)
    if Auctions.active or Auctions.pending or not Ledger.officer(Client.me()) or not Client.isMaster() then
        return Client.notice("An officer who is master looter can start one auction at a time.")
    end
    local names = Client.raid()
    if not enchanter or not names[enchanter] then return Client.notice("Select a raid enchanter first.") end
    if not minimum or minimum < 0 then return Client.notice("Enter a nonnegative whole-number minimum bid.") end
    if Client.item(slot) ~= link then return end
    local item = link:match("%[([^%]]+)%]") or link
    local auction = {
        id = Ledger.id(), slot = slot, link = link, item = item, minimum = minimum, enchanter = enchanter,
        localHost = true, names = names, namesShown = {}, bids = {}, byPlayer = {}, db = Ledger.db,
        started = GetServerTime(), deadline = GetTime() + Auctions.duration,
        session = Auctions.session, source = source(slot),
    }
    if not Client.send("RAID", nil, "OPEN", auction.id, minimum, auction.started, item) then
        return Client.notice("The client could not send the raid auction message.")
    end
    Ledger.db.minimum = minimum
    Auctions.active, Auctions.display = auction, auction
    Q.Windows.showAuction()
    C_Timer.After(Auctions.duration, function() Auctions.finish(auction) end)
end

local function hostBid(auction, player, amount)
    if not auction.names[player] or not Client.raid()[player] or Ledger.db ~= auction.db then return end
    if Rules.bid(auction, player, amount, Ledger.balance(player), GetTime()) then
        local name = auction.names[player]
        table.insert(auction.namesShown, name)
        announce(auction, "NAME", name)
        Q.Windows.refreshAuction()
    elseif not auction.byPlayer[player] then
        if player == Client.me() then
            auction.sent = nil
            Client.notice("Bid rejected. Check your balance, minimum, and time remaining.")
            Q.Windows.refreshAuction()
        else
            Client.send("WHISPER", auction.names[player], "REJECT", auction.id)
        end
    end
end

function Auctions.submit(amount)
    local auction = Auctions.display
    if not auction or auction.closed or auction.sent or GetTime() >= auction.deadline then return end
    if not amount or amount < auction.minimum or amount > Ledger.balance(Client.me()) then
        return Client.notice("Enter a whole-number bid between the minimum and your DKP balance.")
    end
    auction.sent = true
    if auction.localHost then
        hostBid(auction, Client.me(), amount)
    elseif not Client.send("WHISPER", auction.hostName, "BID", auction.id, amount) then
        auction.sent = nil
        Client.notice("The client could not send your bid.")
    end
    Q.Windows.refreshAuction()
end

function Auctions.receive(sender, rawSender, channel, fields)
    local kind, id, value, started, item = unpack(fields)
    local active, display = Auctions.active, Auctions.display
    if kind == "BID" and channel == "WHISPER" and active and active.id == id then
        if not active.closed then hostBid(active, sender, value) end
        return
    end
    if sender == Client.me() or sender ~= Client.master() then return end
    if kind == "REJECT" and channel == "WHISPER" and display and display.id == id and not display.closed then
        display.sent = nil
        Client.notice("The master looter rejected your bid.")
        Q.Windows.refreshAuction()
    elseif channel == "RAID" then
        if kind == "OPEN" and id and item then
            local minimum, timestamp = Rules.integer(value), tonumber(started)
            if not minimum or minimum < 0 or not timestamp then return end
            local remaining = math.min(Auctions.duration, timestamp + Auctions.duration - GetServerTime())
            if remaining <= 0 then return end
            Auctions.display = { id = id, item = item, minimum = minimum, hostName = rawSender,
                deadline = GetTime() + remaining, namesShown = {} }
            Q.Windows.showAuction()
        elseif display and display.id == id and value then
            if kind == "NAME" then table.insert(display.namesShown, value) end
            if kind == "END" then display.status, display.closed = value, true end
            Q.Windows.refreshAuction()
        end
    end
end

function Auctions.manual(slot, link, recipient)
    local auction = Auctions.active
    if auction and auction.slot == slot and auction.link == link then
        if not auction.closed then return Client.notice("Wait for bidding to close before overriding this award.") end
        if auction.session ~= Auctions.session and (not auction.source or source(slot) ~= auction.source) then
            return Client.notice("The original loot slot could not be verified. Cancel the auction before a manual award.")
        end
        if recipient == auction.recipient then return Auctions.retry() end
        return Auctions.give(slot, link, recipient, auction)
    end
    Auctions.give(slot, link, recipient)
end

function Auctions.cleared(slot)
    local pending = Auctions.pending
    if not pending or pending.slot ~= slot or pending.session ~= Auctions.session then return end
    Auctions.pending = nil
    local auction = pending.auction
    local recipient = pending.recipient
    if auction then
        local override = recipient ~= auction.recipient
        local charge = override and 0 or auction.price
        local db = auction.db
        if charge > 0 then
            if Ledger.db == db then
                Ledger.adjust(recipient, -charge, auction.id)
            else
                db.changes[auction.id] = { player = recipient, delta = -charge }
            end
        end
        table.insert(db.logs, {
            id = auction.id, started = auction.started, finished = GetServerTime(), item = auction.item,
            link = auction.link, minimum = auction.minimum, bids = auction.bids, rolls = auction.rolls,
            winner = auction.winner, recipient = recipient, dkpChange = -charge,
            outcome = override and "manual override" or (auction.winner and "auction" or "disenchant"),
        })
        if override then
            auction.status = "Manually awarded: " .. (Client.raid()[recipient] or recipient)
            announce(auction, "END", auction.status)
        end
        Auctions.active = nil
        Q.Windows.refreshAuction()
    elseif Ledger.officer(Client.me()) then
        -- Standalone manual loot never changes balances.
        Client.notice("Manual loot awarded without a DKP charge.")
    end
end

function Auctions.cancel()
    local auction = Auctions.active
    if not auction or Auctions.pending then return end
    auction.closed, auction.status = true, "Cancelled"
    announce(auction, "END", auction.status)
    table.insert(auction.db.logs, {
        id = auction.id, started = auction.started, finished = GetServerTime(), item = auction.item,
        link = auction.link, minimum = auction.minimum, bids = auction.bids, rolls = auction.rolls or {},
        winner = auction.winner, dkpChange = 0, outcome = "cancelled",
    })
    Auctions.active = nil
    Q.Windows.refreshAuction()
    Q.Windows.refreshLoot()
end
