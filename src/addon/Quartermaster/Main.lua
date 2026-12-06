local addon, Q = ...
local Client, Ledger, Auctions, Windows = Q.Client, Q.Ledger, Q.Auctions, Q.Windows
local frame = CreateFrame("Frame")
local events = {}

function events.ADDON_LOADED(name)
    if name ~= addon then return end
    Ledger.initialize()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        C_ChatInfo.RegisterAddonMessagePrefix(Client.prefix)
    end
    frame:UnregisterEvent("ADDON_LOADED")
end

function events.PLAYER_ENTERING_WORLD()
    Windows.createMinimapButton()
    Ledger.selectGuild()
    if C_GuildInfo and C_GuildInfo.GuildRoster and IsInGuild() then C_GuildInfo.GuildRoster() end
end

function events.GUILD_ROSTER_UPDATE()
    Ledger.selectGuild()
    Windows.updateManagement()
end

events.PLAYER_GUILD_UPDATE = events.GUILD_ROSTER_UPDATE

function events.LOOT_OPENED()
    if not Client.isMaster() then return end
    Auctions.lootOpen = true
    Auctions.session = (Auctions.session or 0) + 1
    Windows.showLoot()
end

function events.LOOT_CLOSED()
    Auctions.lootOpen = false
    if Windows.loot then Windows.loot:Hide() end
    if Windows.picker then Windows.picker:Hide() end
end

function events.LOOT_SLOT_CLEARED(slot)
    Auctions.cleared(slot)
    Windows.refreshLoot()
    Windows.updateManagement()
end

function events.CHAT_MSG_ADDON(prefix, message, channel, rawSender)
    if prefix ~= Client.prefix or not Client.readable(message) or not Client.readable(channel) then return end
    local sender = Client.name(rawSender)
    if not sender then return end
    local fields = Client.decode(message)
    if channel == "GUILD" then
        Ledger.receive(sender, fields)
        Windows.updateManagement()
    else
        Auctions.receive(sender, rawSender, channel, fields)
    end
end

for event in pairs(events) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, ...) events[event](...) end)

SLASH_QUARTERMASTER1 = "/quartermaster"
SLASH_QUARTERMASTER2 = "/qm"
SlashCmdList.QUARTERMASTER = function(command)
    if command == "loot" then
        Windows.openLoot()
    elseif command == "auction" then
        Windows.openAuction()
    elseif command == "check" then
        Client.notice(("Master looter: %s | Loot award API: %s | Addon messages restricted: %s"):format(
            tostring(Client.master()), tostring(type(GiveMasterLoot) == "function" and type(GetMasterLootCandidate) == "function"),
            tostring(C_ChatInfo and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted
                and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted())))
        local rank, label = Client.guildRank(Client.me())
        Client.notice(("Guild rank: %s (%s) | Officer access: %s"):format(
            label or "unknown", rank == nil and "unknown" or tostring(rank),
            Ledger.officer(Client.me()) and "yes" or "no"))
    else
        local rank = command:match("^rank%s+([0-9])$")
        if rank then
            if not Ledger.db or Client.guildRank(Client.me()) ~= 0 then return Client.notice("Only the guild leader can set officer ranks.") end
            if not Ledger.setOfficerRank(tonumber(rank)) then
                return Client.notice("Choose a cutoff from 2 to 9. The top three guild ranks always have officer access.")
            end
            Ledger.sync()
        else
            Windows.showManagement()
        end
    end
end
