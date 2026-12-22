<p align="center"><img src="images/logo.png" width="160" alt="Pigeon Post logo"></p>

<h1 align="center">Pigeon Post</h1>

<p align="center"><b>Mail your gathered materials to your own characters, or split them between your crafters.</b><br>
Safe, with a preview, one click per letter.</p>

<p align="center">
<a href="https://www.curseforge.com/wow/addons/pigeon-post">CurseForge</a> ·
<a href="CHANGELOG.md">Changelog</a> ·
<a href="https://github.com/Darynus/PigeonPost/issues">Report a bug</a>
</p>

> **Made for WoW Forever** (client 1.60.1).

You farm herbs and ore on one character, but your alchemist, blacksmith or bank character needs them? Open a mailbox, pick a character, click, and the letter is on its way. No typing names, no dragging twelve stacks by hand, no risk of mailing a stranger.

![One click, one letter](images/pigeonpost-1-ablauf.png)

## New in 1.2

- **Collect from your mail**: pick *Collect* in the panel, tick what you want and click *Take*. Herbs, crates, recipes or anything else with a category come out of your Inbox one by one. Letters with COD and gold stay untouched.
- **New categories**: **Potions** (potions, elixirs, flasks, weapon oils and sharpening stones), **Scrolls**, **Crates** (Waylaid Crates, Sealed Crates, Sealed Writs and Craftsman's Writs, great for your bank character), **Recipes** (each recipe to the character with that profession) and **Elemental**.
- **More than 12 items**: a letter holds 12, so just keep right-clicking. The rest goes into the letters after it, one click per letter.
- **Move the panel** wherever it fits, for example when another addon sits next to your mailbox. Drag it on an empty spot, and drag the small button too. `/pigeon reset` puts both back.
- **Fixed**: Lesser Wizard Oil no longer goes out with Enchanting, and your enchanter keeps its rod.

## New in 1.1

- **Send gold to your alts**: type the amount into the Gold row. It goes with the next letter, for example with your materials and the deposit for the auction house, or on its own. Pigeon Post asks before it sends gold.
- **What's new** window after updates, and square minimaps work.
- **1.1.2**: the mailbox opens on your Inbox again when mail is waiting, and with One character a right-click in your bags still puts the item into the letter instead of using it. Collapse the panel to use or equip items as usual.

## Features

- **Panel next to the mailbox**: choose a recipient, choose what to send, see the next letter before it goes out.
- **Only your own characters**: Pigeon Post lists the characters you have logged in with. There is no text field for names.
- **Favorite recipient**: mark your bank character with a star. It is preselected on every character.
- **Categories**: Herbs, Mining, Cloth, Leather, Enchanting, Cooking, Green gear, Elemental, Potions, Scrolls, Crates and Recipes.
- **Single items**: right-click anything that is not soulbound in your bags to add it to the next letter. With One character and the panel open this works on the Inbox tab too, so you can read your mail and fill your letter at the same time. With an empty mailbox the Send Mail tab opens by itself.
- **Gold for your alts**: type an amount into the Gold row below the preview. It goes with the next letter after you confirm it, only to your own characters.
- **Collect from your mail**: pick *Collect* in the panel and take items out of your Inbox by category. Letters with COD and gold stay untouched.
- **Full stacks only** or **everything**, **Never send** list, **history**, **item check** and a **tooltip line** with the category.
- **Works in every game language**: items are recognized by the game's own item data, never by names.

![Looks like part of the game](images/pigeonpost-5-leiste.png)

![Your characters](images/pigeonpost-4-chars.png)

## Split between your crafters

Herbs to your alchemist, ore to your blacksmith, cloth to your tailor, everything else to your bank character. Open `/pigeon`, go to **Distribute** and choose where each category goes. Drag a single item onto the list for an item rule, for example potions for your main. At the mailbox, switch the panel from *One character* to *Distribute*: Pigeon Post plans all letters, and you send them one click at a time. Item rules come first, then the categories, then everything else. Items meant for the character you are playing stay in your bags.

![Distribute](images/pigeonpost-2-verteilen.png)
![Profiles](images/pigeonpost-3-profil.png)

## Install

- **CurseForge app**: search for *Pigeon Post* under World of Warcraft, Forever.
- **By hand**: download the zip from CurseForge and put the `PigeonPost` folder into `World of Warcraft\_forever_\Interface\AddOns`. Restart the game.

## Commands

| Command | What it does |
|---|---|
| `/pigeon` | open or close the Pigeon Post window |
| `/pigeon panel` | show or hide the panel at the mailbox |
| `/pigeon reset` | put the panel back next to the mail window |
| `/pigeon split` | switch between one character and Distribute |
| `/pigeon profile <name>` | choose a distribution profile |
| `/pigeon favorite <name>` | set or remove a favorite recipient |
| `/pigeon remove <name>` | remove a character from your list |
| `/pigeon log` | show the last letters in chat |
| `/pigeon check` | open the item check |
| `/pigeon news` | show what is new |
| `/pigeon help` | list all commands |

## Safety

- It **sends gold only when you type it into the Gold row and confirm it**, only to your own characters, and never COD. If there is money in the game's mail window, it stops.
- It only mails characters **from your own list**, on **your realm and faction**, with their **full first and last name**.
- **One click sends at most one letter.** Opening a mailbox never sends anything. With an empty mailbox Pigeon Post switches to the Send Mail tab, nothing more.
- **You only send what you saw**: every attachment is compared with the preview before the letter goes out.
- Soulbound items, quest items, bags and items on your *Never send* list are never touched.

## Support

Made by a gamer, for gamers. Pigeon Post is free and always will be.

Bug reports and ideas are welcome in the [issues](https://github.com/Darynus/PigeonPost/issues) or in the CurseForge comments.
