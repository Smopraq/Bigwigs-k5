# Changelog

## 3.1.1

### Raid target bar
- New: the raid target bar and its marking can also work when you are not in a group. This is off by default. Turn it on under Raid marks with "Also without a group".
- On 1.12, marking without a group works with SuperWoW. Everything else works without it.

## 3.1.0

### Raid icons
- The Mark button now has two states: Mark starts the marking, Active means it is running. Click Active to stop it. The button no longer disappears or gets stuck.
- If automatic marking is on for those mobs, a click on Active turns that option off too. Turn it on again under Raid marks.
- Razorgore: the mages, legionnaires and dragonspawn of every wave now get icons.
- Suppression Room: marking keeps going for all Death Talon Hatchers and Blackwing Taskmasters until you stop it or leave. Automatic marking marks them too.
- Ayamiss: "Place icon" is back and puts a raid icon on the larva. You must be raid leader or assistant.

### Boss alerts
- Suppression Room: the respawn bars for Death Talon Hatchers and Blackwing Taskmasters work again.
- C'Thun: "Dark Glare Group Warning" is back and shows which group the glare is hitting.
- Lucifron and Nefarian: the Mind Control bar stops when that player dies.

### Threat meter
- When you are dead, the threat meter keeps showing the group's threat until the fight ends.
- Closed the threat meter or the res panel with its X? One click on its option brings it back at once.

### Proxy patch (optional, 1.14.2 only)
- New version for jimsproxy 5.2.6-beta.1. It is now called "jimsproxypatch_BossSlots".
- Update jimsproxy in the launcher first, then run the new patch once. It replaces the old "Enemy Frames Proxy Patch".

### Small fixes
- The error message '"order" must be a non-zero number or nil' is gone.

## 3.0.9

### Boss timers
- Boss bars now restart when the boss really casts. One wrong message from another player can no longer throw them off.
- Many bars now show the earliest and the latest moment a spell can come.
- Better timers for Lucifron, Gehennas, Baron Geddon, Shazzrah, Ragnaros, Razorgore, Vaelastrasz, Broodlord, Flamegor, Chromaggus and Onyxia.
- Sulfuron: the Flame Spear bar now works.
- Tranquilizing Shot: you see the cooldown of every hunter near you, also when they don't use Big Wigs. Misses and resists are announced.
- Bars stop when you leave the zone, wipe or kill the boss. World buffs, the battleground queue, pull and custom timers and Fear Ward keep running.
- You no longer get bars from a fight in another zone.
- Alerts no longer miss a boss yell or game message that is written slightly differently.

### Alterac Valley
- The capture bars now work.
- New bars: the time until you are resurrected at a graveyard, and the time until a captured mine resets.

### Raid icons
- New: the Automarker puts raid icons on boss adds for you. You choose the icons, their order, how many mobs get one and for which bosses. You can also add your own list of trash mobs.
- New: the raid target bar shows which raid icons are in use. The number above an icon is how many players target that mob. Left-click to target the mob, right-click to put that icon on your target.
- New: a Mark button on the raid target bar, for the raid leader and assistants. The bar shows the boss with adds or the trash pack you are at, and Mark puts raid icons on those mobs. It also works in combat, and with automatic marking off.
- Big Wigs knows the trash packs from Molten Core to Naxxramas. Your own trash list counts too.
- New: mark the enemy under your mouse, always or only while you hold Ctrl, Alt or Shift.
- All of this is off by default. Turn it on under Raid marks. Setting icons only works for the raid leader and assistants.
- Optional, only for 1.14.2: with the proxy patch (a separate download, in the folder `proxy-patch`) a click on the raid target bar always targets the exact mob, and the Automarker also marks adds nobody targets. Raid marks shows whether the patch is active.

### Threat meter
- The panel now stays on screen while you are in a party or raid.
- Right-click the panel to open its options.
- New, for the raid leader and assistants: the unnoticed pull alert. It shows "Molten Giant is on Bob" when an elite or boss in a raid fights a raid member and neither the raid leader nor an assistant targets it. It is never sent to the raid. It is off by default: turn it on under Threat.
- A small signal icon on the panel shows how exact the numbers are: more bars is better.
- Druids: threat in Cat Form, in Bear Form and from Tranquility is now correct.
- Paladins: threat with Righteous Fury is now correct, also for your heals.
- Priests: threat of Shadow spells, wands and Mana Burn is now correct.
- Mages and warlocks: threat with the Netherwind and Plagueheart sets is now correct.
- 1.14.2: players without a threat meter now also show the right threat after you reload during a fight.

### Options window
- New look, and no more scrolling.
- New: hold Ctrl and scroll the mouse wheel over the window to make it bigger or smaller. Big Wigs remembers the size.
- A raid opens on a boss, with its other bosses in a list next to it.
- Bars & colors shows sample bars that change along with your settings. The new Oldskool skin gives you the look of the original BigWigs.
- "Raid tools" is split into Raid marks, Panels, Raid timers and Group checks. Threat options, colors and profiles each have their own place.
- The "Running now" switch is gone: boss alerts start by themselves. Double switches are gone too.
- Debugging and About are now only in chat: `/bw debug` and `/bw about`.
- Clearer names, larger menu text, dark red buttons for reset and delete, and grey for buttons you can't use. Your settings stay as they are.

### Proximity
- Set the distance yourself, from 10 to 30 yards: click the distance on the panel, or use the bar in the options.
- The lowest distance is 20 yards on Ragnaros and 11 on Sapphiron and Kel'Thuzad.
- Distances are measured more precisely.

### Version check
- Big Wigs shows your version when you log in and in the options window, and tells you in red when it is outdated.

### Fight logs
- The boss timer log saves one short summary per fight instead of every cast.
- The threat log (off by default) records every raid boss fight: who had aggro, who took it, threat resets, big jumps and Ragnaros's knockbacks.
- When a log is full, the oldest raid is removed first.
- The list of early and late boss timers is now a table with one line per bar per raid.

### Small fixes
- Switches that did nothing now work. If you had one off, it is really off now: Baron Geddon, Drakkisath, Captain Kromcrush, Mar'li, Thekal, Venoxis, Ayamiss, Qiraji Champion, Anubisath Sentinel, Patchwerk, Razuvious, the pull timer, Bombard Slime and World buffs.
- Removed four switches that never did anything, on Ayamiss, Heigan, C'Thun and Kel'Thuzad.
- The combat log range sliders show the right number.
- Firemaw's options no longer say Flamegor.

## 3.0.8

### Threat meter
- The bars show how close each player is to pulling aggro. When you get too close, your own bar turns red, flashes and grows.
- New warnings, off by default: a countdown before you pull aggro, failed taunts, and who has Blessing of Salvation.
- "Aggro on you!" only shows for bosses, "High threat" only for elites and bosses. Only you see them.
- The raid leader and assistants can set the master target with the "Set MT" button, in the menu of the target, or with `/bmt`.
- You can choose the look of KLH Threat Meter (KTM).
- The X hides the panel until the next fight.
- Threat after Onyxia's Knock Away is now correct.

### Blackwing Lair
- Vulnerability messages name the mob and show its raid icon, once per mob.
- Razorgore: the egg counter and phase 2 now work.
- Vaelastrasz: the bomb is whispered once, only to the player who has it.
- Suppression Room: rogues get one whisper per device.
- Chromaggus: vulnerability messages and breath bars fixed.
- Nefarian: drakonid counter fixed, and new bars for Lord Victor Nefarius in phase 1.

### Other new things
- New res panel: shows who is being resurrected and the cooldowns of Rebirth and Ankh. Works together with CT_RaidAssist and oRA2.
- Proximity: `/bwp` opens the panel, and you can choose 10, 11 or 30 yards. It opens by itself on Ragnaros.
- `/pull` starts a 10 second pull countdown.
- Pick your victory sound on the Sounds page.
- Make bars, messages and panels see-through: in config mode, hold Ctrl and use the mouse wheel over them.

### Small fixes
- All battleground bars stop when you leave the battleground.
- Boss bars no longer disappear when another boss or feature stops, and they come back when you reload during a fight.
- 1.14.2: alerts for Fire, Nature and other kinds of damage now work, and so do battleground power-ups and sending your heals.
- Drakkisath and Captain Kromcrush are now listed under the right dungeon.

## 3.0.7
- New: "Send my heals" (on by default). If you heal without a heal prediction addon, other players can now see your heals coming on their raid frames.
- 1.12.1 raid frames show healers from both game versions. Supported are Luna, NotGrid and pfUI on 1.12.1, and Luna, ZPerl, Grid2 and ElvUI on 1.14.2.
- 1.14.2: your raid frames now show heals from 1.12.1 healers too, also if you don't have Big Wigs but someone in your group does. Renew, Rejuvenation and Regrowth only show if you have Big Wigs yourself.
- The threat meter and the KTM threat reset have their own options page: Plugins > Threat.

## 3.0.6

### Threat meter
- Threat is now correct after a taunt, also for players who use KLH Threat Meter.
- Wrong numbers in big pulls are corrected faster.
- Players no longer show threat on a mob they did nothing to.
- New "MT" button: the raid leader and assistants can set the master target for the raid. `/bw` can do it too, and chat shows who changed it.
- The panel shows the master target first, then your target, then the target of your target. The name of the mob is at the top.
- New option "Show all mobs": every player's threat on every mob in the fight.

## 3.0.5

### New threat meter
- See everybody's threat on your target. 1.12.1 and 1.14.2 players see the same list, and it works together with KLH Threat Meter (KTM).
- Every mob has its own numbers. Players without a threat meter are shown with an estimate.
- You get a warning before you pull aggro and a message when a mob turns to another player.
- Your numbers are kept after a reload or a crash, and reset when the boss resets threat.
- Optional threat log.
- 1.14.2: the threat of mages is now correct.

### Molten Core
- Majordomo: new warning when he teleports a player, and a bar for the next Teleport.
- Majordomo and Shazzrah: the sounds for his shields and for Counterspell now play.
- Shazzrah: the Blink bar and warning now follow his real Blinks. It can miss one now and then.
- Shazzrah: the Deaden Magic alert now works on 1.12 too. It can miss one now and then.
- Golemagg: new Pyroblast bar.

### Other raids
- Skeram: new alerts for his teleports and Arcane Explosion. On 1.12 some teleports only show if someone in the raid has Big Wigs K5 on 1.14.
- Suppression Room: rogues get a message and a sound when a device needs disarming.

### Small fixes
- Raid leaders and assistants no longer get an error when they pull a boss.
- `/bw` and `/bigwigs` always open Big Wigs K5, also when another BigWigs is loaded.
- 1.14.2: spells that are fully absorbed are now noticed.

## 3.0.4
Not yet tested in game when this version came out.

- Suppression Room: the whisper to rogues is now off by default. Turn it on with "Whisper Rogues".
- 1.12.1: fixed an error in Dire Maul.

## 3.0.3
Most of this version was not yet tested in game when it came out.

- If you join a fight late or reload, your bars show the time that is really left.
- Portal, battleground, world buff, PvP and queue bars now also work outside raids.
- Suppression Room: rogues get a whisper when a device needs disarming, and there are 10 minute respawn bars for the Hatchers and Taskmasters you kill.
- Broodlord: a warning at every Knock Away, so damage dealers can hold back, and a message to kill the whelps.
- New trash timers: Ancient Core Hound, Gurubashi Berserker and Stoneskin Gargoyle.
- Fixed an error about Death Talon Overseer and missing texts when you change the look of the bars.
- For developers: automatic checks for missing names and texts, and a timer log tool that can list every cast.

## 3.0.2
Not yet tested in game when this version came out.

- Vaelastrasz: the player with the bomb now really gets the whisper, and also says it in /say.
- Razorgore: the egg counter no longer goes back to 0 during the fight, and the egg, orb and Mind Control bars stay.
- Chromaggus: the breath bars no longer disappear, and the bar for the second breath shows the right time.
- Death Talon Wyrmguard and Overseer: the kind of damage they are weak to is announced on screen.
- The README explains what K5 adds and why boss timers have to adjust.

## 3.0.1
- Better timers for Broodlord, Flamegor and Nefarian.
- New bars: Cleave (Broodlord and Vaelastrasz), Tail Sweep (Vaelastrasz), Fire Nova (Vaelastrasz and Flamegor) and Tail Lash (Nefarian). Not yet tested in game when this version came out.

## 3.0.0
- First public release.
