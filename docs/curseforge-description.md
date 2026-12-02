# Stonks Forever

**An auction house and gold addon for WoW Forever, in the spirit of TSM, but simpler.**

Stonks Forever tells you what every item is worth, what to do with it (auction it, vendor it, craft it or disenchant it), where your gold comes from and where it goes. It also shows which zones pay off best for farming. The interface is available in **English and Spanish**.

All your data stays on your PC, in the game's `WTF` folder. The addon never sends anything over the internet.

---

## Features

### Prices in every tooltip
- The **current auction house minimum**, the **highest price of the last hour**, and when the item was last scanned.
- The **vendor price**, and the NPC that sells the item, if there is one.
- A clear **recommendation**: *Sell on the auction house*, *Sell to a vendor*, *Craft → …* or *Disenchant → …*.
- **Refining:** what each unit is worth if you turn it into something else (ore → bars, bars → alloys…), counting only recipes your character knows.
- **Crafted items:** whether it's cheaper to make the item or to buy it.

### Auction house scanning
- **Automatic scanning** when you open the auction house, repeated whenever the server allows (every 15 minutes).
- A **scan panel** next to the auction house with a progress bar, status, the next available scan and a live log ("Asking the server…", "Received 12,345 auctions…", "Scan ready…").
- Falls back to page-by-page scanning if the server doesn't send the full replicate scan.
- **Quick sell:** lists everything in your bags that's worth auctioning, at the current minimum price. Click once per post.

### Sell or craft?
- Compares selling a material as is with refining it, after the auction house cut. For example: copper ore vs. copper bars vs. bronze.
- Follows chains of several steps (ore → bar → alloy).
- **Crafts** section: every profitable craft, colored green or red. You can view only the recipes you know, or all of them to plan your alts.

### Disenchanting
- Knows WoW Forever's enchanting materials, and what each green, blue or purple weapon or armor piece gives by item level.
- Works out the **expected value** of the materials at auction prices and compares it with selling the item.
- **Enchanters** see the full breakdown in the tooltip: materials, chance, amount, price, expected value and required skill. Items worth disenchanting are marked in purple in your bags.
- **Non-enchanters** only get a hint when disenchanting pays more, so you know when to ask an enchanter.

### Bag highlighting
Every item in your bags gets a colored frame that matches its recommendation:
- 🟩 **Green:** craft or refine
- 🟦 **Blue:** sell on the auction house
- 🟨 **Yellow:** sell to a vendor
- 🟪 **Purple:** disenchant (enchanters only)

### Gold balance
- Income and expenses by category: loot, quests, auction sales, vendor sales, repairs, auction deposits and fees, and more.
- Net balance, a short written analysis, and 14-day charts.
- **Loot and bags:** what you've looted (this session, today, 7 days) and what's in your bags right now, with its value and what to do with each item.

### Farming sessions
- Start, pause and stop farming sessions yourself, from the panel, the minimap button (right-click) or `/sf farm`.
- A floating tracker shows the time, the gold you've **cashed** (real gold), what's still **to be sold** (estimated), and gold per hour.
- A history of sessions that you can sort by most recent, most gold or gold per hour, and delete sessions from one by one.

### Tips
- **Gold per hour for every zone** you farm (dungeons marked in purple, capitals excluded).
- **Materials:** the best thing your gathering professions can collect in your current zone, adapted to the zone's level, and what you'll unlock next.
- **Vendor resale:** items sold by NPCs that go for much more on the auction house.
- **Top of the scan:** the most expensive items on the auction house, for those "I wish this would drop" moments.

### Auction house sales
- A log of your auction house sales, with quantities and unit prices.
- **Losses:** deposits lost on expired auctions and cancellation fees, so you see what the auction house really costs you.

### Statistics
Lifetime totals and records of your gold journey: most gold ever held, biggest income, biggest expense, best and worst day, and best streak.

### Account
The gold and progress of all your characters in one place, and a character selector to see one character or all of them together.

### Quality of life
All optional, and off by default:
- **Auto-sell junk** (gray items) when you open a vendor.
- **Auto-sell greens:** uncommon weapons and armor.
  - By default, only those worth more at the vendor than on the auction house.
  - Never touches items in an equipment set, or items worth disenchanting if you're an enchanter.
- **Auto-repair**, using guild funds if your guild allows it.
- A preview of what would be sold, and a **Sell now** button.

### Also
- A **welcome guide** the first time you install it (and anytime with `/sf help` or the **?** button).
- A **minimap button**: left-click opens the panel, right-click opens a quick menu.
- **English and Spanish**, detected automatically, and switchable anytime.

---

## Commands

| Command | What it does |
|---|---|
| `/sf` | Open or close the panel |
| `/sf help` | Open the guide |
| `/sf scan` | Scan the auction house |
| `/sf auto` | Turn automatic scanning on or off |
| `/sf bags` | Value your bags |
| `/sf craft` | See which crafts are profitable |
| `/sf tips` | See what pays off to farm |
| `/sf farm` | Start or finish a farming session |
| `/sf farm pause` | Pause or resume the farming session |
| `/sf qol` | Quality of life options |
| `/sf highlight` | Turn bag highlighting on or off |
| `/sf tooltip` | Show or hide the tooltip info |
| `/sf minimap` | Show or hide the minimap button |
| `/sf <item link>` | Full report for an item (shift + click the item) |
| `/sf lang en\|es\|auto` | Change the language |

---

## Getting started

1. Install the addon and log in.
2. Open the auction house: the first scan starts by itself.
3. Hover over any item to see what it's worth and what to do with it.
4. Open your profession windows once, so the addon learns your recipes.
5. Type `/sf` to open the panel and explore.

---

## Notes

- Made for **WoW Forever**.
- The game allows only one full auction house scan every 15 minutes. Searches you make yourself also update prices.
- The game requires one click per auction you post, so Quick sell can't post everything at once.
- Addons can't see other players' sales. "Highest (last hour)" is the highest the auction house minimum has been during the last hour.
- Bag highlighting works with the default game bags, not with bag replacement addons.

Feedback and suggestions are welcome in the comments!
