local _, Q = ...
local Rules = {}
Q.Rules = Rules

function Rules.integer(value)
    local number = tonumber(value)
    if number and math.abs(number) <= 1000000000 and number == math.floor(number) then
        return number
    end
end

function Rules.bid(auction, player, amount, balance, now)
    amount = Rules.integer(amount)
    if now >= auction.deadline or auction.byPlayer[player] or not amount
        or amount < auction.minimum or amount > balance then
        return false
    end
    local bid = { player = player, amount = amount }
    auction.byPlayer[player] = bid
    table.insert(auction.bids, bid)
    return true
end

function Rules.result(auction, roll)
    local highest, price = nil, auction.minimum
    local tied = {}
    for _, bid in ipairs(auction.bids) do
        if not highest or bid.amount > highest then
            price = highest or auction.minimum
            highest = bid.amount
            tied = { bid.player }
        elseif bid.amount == highest then
            price = highest
            table.insert(tied, bid.player)
        else
            price = math.max(price, bid.amount)
        end
    end
    local rounds = {}
    while #tied > 1 do
        local best, nextRound, results = 0, {}, {}
        for _, player in ipairs(tied) do
            local value = roll(1, 100)
            table.insert(results, { player = player, value = value })
            if value > best then
                best, nextRound = value, { player }
            elseif value == best then
                table.insert(nextRound, player)
            end
        end
        table.insert(rounds, results)
        tied = nextRound
    end
    return tied[1], highest and price or 0, rounds
end
