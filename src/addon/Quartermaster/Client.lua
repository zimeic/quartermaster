local _, Q = ...
local Client = { prefix = "QM_DKP1" }
Q.Client = Client

local guildRankOrder = {
    ["firstbound"] = 0,
    ["high warden"] = 1,
    ["oathkeeper"] = 2,
    ["helping hand"] = 3,
    ["kindred"] = 4,
}

function Client.readable(value)
    return not issecretvalue or not issecretvalue(value)
end

function Client.name(value)
    if Client.readable(value) and type(value) == "string" then
        -- Forever uses a hyphen for surnames. Keep the whole name.
        return (value:gsub("[%s_]+", "-")):lower()
    end
end

function Client.me()
    return Client.name(UnitName("player"))
end

function Client.raid()
    local roster = {}
    if IsInRaid() then
        for index = 1, GetNumGroupMembers() do
            local name = GetRaidRosterInfo(index)
            local key = Client.name(name)
            if key then roster[key] = name end
        end
    end
    return roster
end

function Client.guild()
    local roster = {}
    for index = 1, GetNumGuildMembers() do
        local name, rank, rankIndex = GetGuildRosterInfo(index)
        local key = Client.name(name)
        if key then
            roster[key] = { name = name, rank = rank, index = rankIndex }
        end
    end
    return roster
end

local function rankOrder(rank, index)
    if not Client.readable(rank) or type(rank) ~= "string" then rank = nil end
    local order = rank and guildRankOrder[rank:lower()]
    if order ~= nil then return order, rank end
    if Client.readable(index) and type(index) == "number" then return index, rank end
    return nil, rank
end

function Client.guildRank(player)
    if not player then return end
    if player == Client.me() then
        local _, rank, index = GetGuildInfo("player")
        local order, label = rankOrder(rank, index)
        if order ~= nil then return order, label end
    end
    local member = Client.guild()[player]
    if member then return rankOrder(member.rank, member.index) end
end

function Client.master()
    if not IsInRaid() then return end
    if IsMasterLooter and IsMasterLooter() then return Client.me() end
    local getMethod = C_PartyInfo and C_PartyInfo.GetLootMethod or GetLootMethod
    if not getMethod then return end
    local method, party, raid = getMethod()
    if Client.readable(method) and Client.readable(raid) and Client.readable(party)
        and (method == "master" or (Enum and Enum.LootMethod and method == Enum.LootMethod.Masterlooter)) then
        if raid and raid > 0 then return Client.name(GetRaidRosterInfo(raid)) end
        if party == 0 then return Client.me() end
    end
end

function Client.isMaster()
    local me = Client.me()
    return me ~= nil and Client.master() == me
end

function Client.item(slot)
    local link = GetLootSlotLink(slot)
    if Client.readable(link) and link then return link end
end

function Client.give(slot, recipient)
    if not (GetMasterLootCandidate and GiveMasterLoot) then
        return false, "The client does not expose the master loot APIs."
    end
    for index = 1, GetNumGroupMembers() do
        local name = GetMasterLootCandidate(slot, index)
        if Client.name(name) == recipient then
            local ok, result = pcall(GiveMasterLoot, slot, index)
            if ok and result ~= false then return true end
            return false, "The client rejected the award. Try again from the loot window."
        end
    end
    return false, "That player is not eligible for this loot slot."
end

function Client.send(channel, target, ...)
    local fields = { ... }
    for index, field in ipairs(fields) do
        fields[index] = tostring(field):gsub("%%", "%%25"):gsub("|", "%%7C")
    end
    local message = table.concat(fields, "|")
    if #message > 255 or not C_ChatInfo or not C_ChatInfo.SendAddonMessage then return false end
    local ok, result = pcall(C_ChatInfo.SendAddonMessage, Client.prefix, message, channel, target)
    return ok and (result == nil or result == true or result == 0
        or (Enum and Enum.SendAddonMessageResult and result == Enum.SendAddonMessageResult.Success))
end

function Client.decode(message)
    local fields = {}
    for field in (message .. "|"):gmatch("(.-)|") do
        table.insert(fields, (field:gsub("%%(%x%x)", function(hex)
            return string.char(tonumber(hex, 16))
        end)))
    end
    return fields
end

function Client.notice(message)
    print("Quartermaster: " .. message)
end
