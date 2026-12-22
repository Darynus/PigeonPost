# Pigeon Post changelog

## 1.3.0 (2026-12-22)

- **Collect by item**: under *Collect*, pick *By item* to see everything in your mail as a list, also items without a category. Type how many you want of each, for example 40 of your 300 eggs, or click *All*. Then click *Take*.
- Mail only gives whole stacks. Pigeon Post picks the stacks that add up to your amount, and if that is not possible, it takes the next possible amount above it. The list shows what you get before you click. Items from your oldest letters come first.
- The amounts count down while Pigeon Post takes the items. If you stop, what is still missing stays in the list. Closing the mailbox clears it.
- *By category* works as before. Pigeon Post remembers which one you used.
- **Recipes**: with *One character*, all recipes in your bags go to the recipient you picked, for example your bank character. Before, only the ones for its professions went. To send each recipe to the right crafter, use *Distribute* with *Character with that profession*.

## 1.2.0 (2026-12-22)

- **Collect from your mail**: pick *Collect* at the top of the panel, tick the categories and click *Take*. Pigeon Post takes the matching items out of your Inbox one by one, a second click stops it. Letters with COD are never touched, gold stays in your mail, and it stops when your bags are full. The preview shows what is in your mail, right-click an item to leave it there. Collect is just for this visit at the mailbox.
- **More than 12 items**: a letter holds 12 items. Keep right-clicking items in your bags, and Pigeon Post puts the rest into the letters after it. Still one click per letter.
- **New category Recipes**: recipes, patterns, plans and formulas. With *One character* only the ones for the recipient's professions go, so your raid drops reach the right crafter. Under *Distribute*, set Recipes to *Character with that profession* and each recipe goes to the character with the highest skill in it. Log in once with each character so Pigeon Post learns its professions.
- **Move the panel**: drag it on an empty spot, for example when another addon sits next to your mailbox. The small button to expand it can be dragged on its own. Both stay where you put them, measured from the mail window. *Reset panel position* in the options or `/pigeon reset` puts them back.
- **New category Consumables** (*Potions* in the panel): potions, elixirs, flasks, weapon oils and sharpening stones, for example to keep your main stocked. Food, drinks and bandages stay in your bags.
- **New category Scrolls**: scrolls anyone can use, like Scroll of Intellect, and the scrolls only a Mage can decipher.
- **New category Crates**: Waylaid Crates, Sealed Crates, Sealed Writs and Craftsman's Writs, so they don't pile up in your bags. Great for your bank character.
- **New category Elemental**: Elemental Earth, Fire, Water and Air, essences and cores.
- **Fixed**: Lesser Wizard Oil and Lesser Mana Oil went out with Enchanting, because the game lists them as enchanting materials. They are Consumables now. Enchanting rods stay in your bags too, so your enchanter keeps its rod.
- The new categories are off for every recipient until you tick them.

## 1.1.2 (2026-11-24)

- **Read your mail first**: the mailbox opens on your Inbox again when mail is waiting. Only with an empty mailbox the Send Mail tab opens by itself, as before 1.1.1.
- **Right-click adds to the letter on the Inbox tab too**: with One character and the panel open, a right-click on an item in your bags puts it into the next letter instead of using it, while your Inbox stays open. It shows up in the preview right away, a right-click there puts it back.
- Collapse the panel or pick Distribute, and a right-click in your bags works as the game does it, for example to use or equip an item.
- Picking One character or expanding the panel no longer switches the tab.

## 1.1.1 (2026-11-20)

- **With One character the Send Mail tab opens right away**: when you open a mailbox, even with mail in your Inbox, when you pick One character and when you expand the panel. A right-click in your bags now puts the item into the letter instead of using it.
- Letters waiting in your Inbox are shown below the big button, so you don't miss them. Click the Inbox tab to read them, Pigeon Post won't switch back by itself.
- Distribute and a collapsed panel work as before: with Distribute the Send Mail tab only opens by itself when the mailbox is empty, a collapsed panel leaves the mail window alone.
- Fixed: `/pigeon panel` needed two tries when the panel was not opened automatically.

## 1.1.0 (2026-11-13)

- **Send gold to your alts**: type the amount into the new Gold row below the preview. It goes with the next letter, for example with your materials and the deposit for the auction house, or on its own. Pigeon Post asks before it sends, with the amount and the name, and only to your own characters. Never COD.
- **What's new** window once after each update. `/pigeon news` shows it again.
- Square minimaps: the minimap button follows the square edge.

## 1.0.0 (2026-11-06)

- **Add single items**: on the Send Mail tab, right-click any item in your bags. It goes first in the next letter, with a colored border in the preview, and your ticked categories fill up the rest. Great for that one potion or piece of gear for your alt. Right-click it in the preview to put it back.
- The panel shows you the way: on the Inbox tab, "Add single items" takes you to the Send Mail tab, and so does a click on an empty slot. With an empty mailbox the Send Mail tab opens by itself.
- Items you attached yourself no longer stop the letter. If a letter fails, they stay attached, Pigeon Post only takes back what it put in itself. With Distribute they stay out of the plan, the panel tells you.
- *Never send* still wins: an item from that list stops the letter, even if you attached it yourself.
- **Fix**: minimap button collectors like MinimapButtonButton now pick up the Pigeon Post button.
- More fish and gems are recognized (Deviate Fish, Whimsyfin, Oily Blackmouth, Stonescale Eel, Torbernite, Fel Crystal and others). All item lists were checked against the game data for WoW Forever.

## 0.6.0-beta (2026-10-16)

- **The window now looks like a real WoW window**: portrait frame with the pigeon, title bar, inset panel and tabs along the bottom, like the game's own windows.
- **The mailbox panel is a game window too**: portrait with the pigeon and a title bar, right next to the mail window. The X folds it away, as the « button did before.
- **Material icons**: Send These and the Distribute page show a small example for every category, like copper ore for Mining or peacebloom for Herbs.
- The game's own red buttons, checkboxes and radio buttons, in the window and in the mailbox panel. Headings in gold.
- List rows light up like entries in the quest log, the selected one in gold.
- Fields, lists and letter slots use the game's own tooltip border, the name field is the game's input box.

## 0.5.0-beta (2026-10-14)

- **Simpler panel**: the Test, Attach and Send modes are gone. The panel shows the next letter, and one click attaches exactly these items and sends it. Before your very first letter Pigeon Post asks once. `/pigeon test` was removed.
- Full stacks only is now a single checkbox in the panel, so the panel is much shorter.
- Hover the recipient or profile field to read its full description.
- New: **Distribute**. Set up profiles (for example "Bank" and "Crafters") that split your items between several characters: herbs to your alchemist, ore to your blacksmith, cloth to your tailor, everything else to your bank character. Item rules send a single item to a single character. At the mailbox, switch the panel to Distribute and Pigeon Post plans all letters. Still one click per letter.
- New category **Cooking**: meat, fish, eggs and spices. Off by default. In existing Distribute profiles it stays in your bags until you choose a target.
- **Never send**: drag an item from your bags onto the box in the window to add it, just like item rules.
- Fixed: closing the mailbox while the panel was collapsed could leave a letter half packed.
- Fixed: the game fires the mailbox event several times. Items you took out of a letter no longer come back by themselves.
- If the server confirms a letter late, the history now says sent instead of unclear.
- Only mail errors end up in the history, not unrelated error messages.
- Hint when only partial stacks are left and Full stacks only is selected.
- The panel moves next to an opened letter instead of covering it.
- The recipient list scrolls with the mouse wheel when you have many characters.
- Characters that have not logged in for two weeks are marked in the recipient list.
- Safer: if the game cannot tell whether gold is in the mail window, nothing is sent. In WoW Forever the last name is always required.
- Subject stays within the 64 characters the game allows. Copper shows as c.
- If a character unlearns a profession, the list updates.
- Shorter hint below an empty preview, it no longer gets cut off.

## 0.4.0-beta

- New name: **Pigeon Post** (was AltPost during the closed beta). Command is now `/pigeon` (or `/pigeonpost`).
- First release on CurseForge.

## 0.3.1-beta

- Fixed: the preview could show items from your last mailbox visit, for example an item you sold in between. The panel now refreshes every time it appears.
- New safety check: if your bags changed since the preview was drawn, Pigeon Post attaches nothing, refreshes the preview and asks you to click again. You only ever send what you saw.
- The info line below the preview is no longer cut off.
- Panel and window backgrounds are fully opaque, nothing from the game world shines through.

## 0.3.0-beta

- WoW Forever names: Pigeon Post now remembers first **and** last name and mails the full name. A first name alone is not unique in Forever and could reach someone else. Characters without a known last name get no mail until you log in with them once more.
- The window shows the exact mail address for every character.
- Right-click an item in the preview to take it out of this letter. Shift + right-click puts it on the Never send list.
- If the server rejects a letter, its message is shown and kept in the history.
- Fixed: the Options button overlapped the subtitle. New drop-down arrow.

## 0.2.0-beta

- English interface in every game language. Items are recognized by item data, not by names.
- New Pigeon Post window (`/pigeon`): Characters, Settings, Never send, History, Item check, Help.
- Favorite recipient: preselected on every character.
- Remove characters from the list.
- Edit the rules for each recipient in the window.
- Modes renamed to Test, Attach and Send, with a short explanation in the panel.
- Minimap button, addon compartment entry and a page under Options > AddOns.
- Closing the mailbox while a letter is being packed now cancels it cleanly.
- Professions are read after login, when the game has them ready.

## 0.1.0

- First version for the WoW Forever beta.
