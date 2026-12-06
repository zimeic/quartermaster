# Quartermaster addon

Copy [Quartermaster](../src/addon/Quartermaster/) to `_forever_/Interface/AddOns/`
and restart WoW. The addon targets interface 16001. Each raider who wants to
bid needs the addon. The loot master needs a configured in-game guild officer
rank to run auctions.

Click the **Quartermaster coin** on the minimap to open **Guild DKP**,
**Master Loot**, or **Loot Auction**. Master Loot is available to the loot
master while the corpse loot window is open. Loot Auction reopens the current
or most recent auction once you have seen one this session.

## Loot

1. Use Master Looter and open the boss corpse. The loot list opens for the
   loot master. Use `/qm loot` to reopen the list while the corpse is open.
2. Select a raid disenchanter and enter a minimum DKP bid. Click a loot item
   to open a 20-second auction for the raid. Each player can make one accepted
   whole-number bid up to their current DKP. Only bidder names are displayed.
3. The highest bidder wins and pays the second-highest bid. A sole bidder
   pays the minimum. Tied leaders roll 1–100, and tied top rolls are rolled
   again. Only the winner pays. With no bids, the selected enchanter receives
   the item at zero cost.
4. The addon attempts the award and records a charge once WoW reports that
   the loot slot cleared. If the item stays on the corpse, use **Retry award**
   after addressing the issue. Shift-click a loot item to choose a recipient
   manually. Choosing a different recipient after bidding closes overrides
   the auction with no charge. Choose **Cancel auction** to close an unresolved
   auction without a charge. `/qm auction` reopens the most recent raid window.

## DKP and history

Open `/qm` to view your balance. Officers can choose a guild member and enter
a positive or negative adjustment, force a guild sync, and copy local history.
Firstbound, High Warden, and Oathkeeper have officer access by default.
Helping Hand and Kindred have member access. The guild leader can extend access
to lower ranks with `/qm rank 3` (cutoff range 2–9).
Run the command with members online to distribute the cutoff to their addons.
Use `/qm check` to see the rank Quartermaster detects and whether it grants officer access.

New balance changes are sent over guild addon chat. **Force guild sync**
replays the sender's known ledger to guild members who are online and running
the addon. Replayed transactions apply once. Run sync after a member joins or
misses updates, and before bidding if the loot master's balance data is stale.

The host records auction timestamps, item, minimum, ordered bids and amounts,
tie rolls, outcome, and DKP charge. History is local to the hosting WoW
installation. WoW writes `Quartermaster.lua` under the account's
`SavedVariables` folder after a normal logout or UI reload. External import
is a future milestone.

## Verification

Run `lua tests/addon.lua` with Lua 5.1 from the repository root. For a live
smoke test on build 71309, use `/qm check` to inspect client capability, then
try a solo bid, a tie, no bids, and a failed award with a second raid client.
Confirm that the loot slot clears and the balance changes only after delivery.
Raid, guild, and whisper message delivery and automatic loot awards require
in-game verification.
