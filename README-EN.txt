==============================================================
  Stonks Forever v0.3.30  -  Auction & gold for WoW Forever
==============================================================

A TSM-style addon:

  * Shows what every item you pick up is worth (auction market
    price, minimum price and vendor price).
  * Tells you whether it pays more to sell it as is or to craft it.
    Example: copper ore -> copper bar -> bronze bar.
  * Keeps a balance of your gold: what you earn from loot, vendor
    sales, auction sales and quests, and what you spend on repairs,
    the auction house, training, flights...
  * Logs your auction house operations (posts, sales, purchases,
    cancellations, expirations).
  * Includes Stonks Desktop, a small program to see all of this on
    your PC without opening the game (its page is in Spanish).

This is a test version (0.3.30): if you get a Lua error, send a
screenshot to whoever gave you the addon.


--------------------------------------------------------------
 LANGUAGE
--------------------------------------------------------------

The addon picks English automatically unless your game is in
Spanish. To switch by hand:
  - Click the "ES" / "EN" button at the bottom of the panel, or
  - Type  /sf lang en   (or  /sf lang es,  /sf lang auto)
The interface reloads to apply the change.

What's new in each version: CHANGELOG-EN.txt


--------------------------------------------------------------
 1. INSTALL THE ADDON
--------------------------------------------------------------

1. Close the game.
2. Copy the  StonksForever  folder into:

     World of Warcraft\<WoW Forever folder>\Interface\AddOns\

   It must end up like this:
     ...\Interface\AddOns\StonksForever\StonksForever.toc

   (Don't put the folder inside another folder with the same name.)
3. Start the game. On the character list click "AddOns" and make
   sure Stonks Forever is enabled.

If it shows as "out of date":
  - In game, type in chat:  /dump select(4, GetBuildInfo())
  - Open  StonksForever\StonksForever.toc  with Notepad and put
    that number on the first line:  ## Interface: <number>


--------------------------------------------------------------
 2. USING THE ADDON
--------------------------------------------------------------

1. Go to the auction house. With the "Auto" box ticked (on by
   default) it scans by itself when you open it and repeats every
   15 minutes while it stays open. That's the server's limit.
   You can also scan with the "Stonks Forever: Scan" button.
   "Quick sell" gets everything in your bags worth auctioning ready
   to post at the minimum price; each click posts one.
2. Open your professions once so the addon learns your recipes.
3. Hover over any item: you'll see its value and whether crafting
   it pays off.
4. Type  /sf  to open the panel. The menu on the left has 5
   sections (8):
     - Balance: income, expenses, net balance, gold per hour,
       a written analysis and charts of the last 14 days.
     - Loot & bags: on the left what you're looting (session, today
       or 7 days) and on the right what's in your bags, with its
       value and what to do with each item.
     - Sessions: press "Start farming" when you head out and "Finish
       session" when you're done. It tells you how much you made and
       per hour, with a small on-screen counter while you farm.
     - Crafting: which crafts are profitable. By default only the
       recipes your character knows; "All" shows the rest.
     - AH Sales: log of your auction house operations and what
       you lost in deposits on auctions that didn't sell.
     - Tips: what pays off to farm. It measures the gold per hour
       each zone gives you and tells you which material is worth
       most to gather with your professions and level. "Materials"
       adapts to the zone you're in (by its level and what you've
       already gathered there). "Vendor
       resale" lists items sold by NPCs that go for more at the
       auction house (it learns what each vendor sells when you open
       their window). "Scan top" shows the most expensive items at
       the auction house: what you'd love to see drop.
     - Deals: what the last scan found far below its normal price or
       below what the vendor pays, with the discount and your profit
       per unit. "Watched" lists the items you track and whether they
       are already below your alert.
     - Statistics: your money journey. Totals earned and spent and
       records: most gold ever, best and worst day, biggest single
       income and expense, best auction sale, best farming session,
       streaks of days in profit...
     - Account (at the bottom of the menu): all your characters with
       their level, gold and what they made today and over 7 days.
   The character selector at the top lets you see one character
   or all of them together (it doesn't show in Account, which always
   covers the whole account). When you log in with another
   character, it switches to that one by itself.

   There is also a button next to the minimap:
     left click  = open the panel
     right click = menu: start, pause or finish the farming
                   session, see your bags...

Commands:
  /sf                  open or close the panel
  /sf help             see the guide
  /sf scan             scan the auction house
  /sf auto             turn auto-scan on or off
  /sf bags             value your bags
  /sf craft            see which crafts are profitable
  /sf tips             see what pays off to farm
  /sf farm             start or finish a farming session
  /sf farm pause       pause or resume the farming session
  /sf <link>           price, 14-day chart and alert for an item
                       (shift + click the item)
  /sf minimap          show or hide the minimap button
  /sf tooltip          show or hide the info in tooltips
  /sf heat             what time each item is cheapest
  /sf qol              quality of life: sell junk and greens, repair
                       and fast loot
  /sf nodes            show or hide gathered nodes on the map
  /sf nodes clear      delete the saved nodes
  /sf nodes minimap    show or hide the nodes on the minimap
  /sf where iron       see which zones have the most of an ore or herb
  /sf skin             change the look of the windows
  /sf character        give this character the data saved without a surname
  /sf routes           open the Nodes and routes section
  /sf route            make or clear the route through your nodes in the zone
  /sf highlight        color bag items by their recommendation
                       (green craft, blue auction, yellow vendor)
  /sf reset session    reset the session counter
  /sf lang en|es|auto  change the language


--------------------------------------------------------------
 3. STONKS DESKTOP (your economy without opening the game)
--------------------------------------------------------------

1. Play at least once with the addon and log out (or type
   /reload). That's when the game saves the data.
2. Open the  StonksDesktop  folder and double-click:
     StonksDesktop.exe
   Nothing to install. The first time, Windows may warn that it
   doesn't know the program, because it has no paid signature.
3. You'll see the gold of all your characters, income and expenses,
   daily balance, items, crafting and a price search (in Spanish).

It also does this:
  - Long history: keeps every day's prices with no limit (the addon
    only remembers 14 days).
  - Backups: saves a copy of your data every time the game writes
    it. Restore them at the bottom of the panel, with the game
    closed.
  - Closing the window leaves it next to the clock so it doesn't
    miss anything. Right-click its icon to quit or to start it with
    Windows.

Notes:
  - The program finds your data by itself. If it can't, paste the
    path of your World of Warcraft folder into the panel.
  - Data updates when the game saves: on logout, when you switch
    characters or on /reload.
  - Everything runs on your PC: nothing is sent to the internet. The
    history and backups are in the folder opened by the panel's
    "Abrir carpeta" button.
  - Prefer the browser? With Python 3 installed you can use
    Abrir StonksDesktop.bat, which does the same without a window.


--------------------------------------------------------------
 FAQ
--------------------------------------------------------------

Why does it say "No data: scan the auction house"?
  There's no price for that item yet. Open the auction house and
  wait for the scan, or search for that item there.

Why doesn't the scan start when I open the auction house?
  The server only allows one full scan every 15 minutes. The
  button tells you how long is left.

Why is some income or expense not in the right category?
  The addon guesses the category from the window you have open
  (vendor, mail, auction house...). Anything else goes to "Other".

Is my data shared with anyone?
  No. Everything is saved in your WTF folder and only you read it.
