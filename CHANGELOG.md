# Changelog

## 3.0.9

### Boss timers
- Boss bars now follow the real cast. If you see the boss cast something, your bar restarts at that moment. If you are too far away to see it, the bar only moves when at least two raid members saw the cast at about the same time. One wrong message from someone else can no longer throw off your bar.
- Many bars now show the earliest and the latest moment a spell can come, because bosses don't cast on an exact clock.
- Ragnaros: the first knockback bar starts at his first melee hit. When he comes back up, the bar continues with the time that was left when he went under.
- Baron Geddon: the Ignite Mana, Inferno and Living Bomb bars restart at every cast and show the earliest and latest moment. The times for the first and the later Ignite Mana were swapped; that is fixed.
- Shazzrah: on 1.14.2 the Counterspell bar restarts at every Counterspell, not only when it interrupts someone. The Counterspell and Curse bars show the earliest and latest moment.
- Lucifron and Gehennas: the Curse bars restart at every cast and show the earliest and latest moment. Lucifron's first Curse and first Doom now come at the right time.
- Sulfuron: the Flame Spear bar works now. It never showed up before.
- Razorgore: in phase 2 the Fireball Volley, Conflagration and War Stomp bars start again after every cast.
- Vaelastrasz and Broodlord: the Cleave, Tail Sweep, Blast Wave and Knock Away bars restart at every cast. Vaelastrasz's Cleave and Broodlord's Blast Wave and Knock Away show the earliest and latest moment.
- Flamegor: the Frenzy bars come at the right time. The Fire Nova bar now counts the 2 seconds from a Frenzy to the Fire Nova, and stops when the Frenzy is removed.
- Chromaggus: the vulnerability bar shows that the next change comes after 17 to 25 seconds.
- Onyxia: the Knock Away bar only starts after a real Knock Away and no longer repeats by itself.
- Tranquilizing Shot: you now see the 20 second cooldown of every hunter near you, on every boss with a Frenzy, even if that hunter doesn't use Big Wigs. A shot that misses or is resisted is announced and starts the cooldown bar too.
- Bars disappear when you no longer need them. Boss, debuff, battleground, resurrection, crowd control, Tranquilizing Shot and portal bars stop when you leave the zone. World buffs, the battleground queue, pull and custom timers and the Fear Ward cooldown keep running.
- A fight you have left no longer brings its bars back while you are somewhere else. Ignite, crowd control, Tranquilizing Shot, tank cooldown and portal bars only start for raid members in your own zone.
- Bars that show an earliest and latest moment now also stop after a wipe or a kill.
- Bars and alerts no longer miss a boss yell or game message because of a capital letter, a comma or an extra space. This also fixes the capture bars in Alterac Valley, which never started.

### Raid icons
- New: Big Wigs can put raid icons on boss adds for you (the Automarker, on the Raid marks page, off by default). You need to be raid leader or assistant. You choose the order of the icons, which of the 8 are used and how many mobs get one. You can switch it off for single bosses, and add your own list of trash mobs, by target or by name.
- New: the raid target bar (Raid marks page, off by default). It shows which raid icons are in use and how many players target each of those mobs. Left-click an icon to target that mob, right-click to put that icon on your target. The raid leader and assistants can show all 8 icons to set marks; everybody else only sees the ones in use.
- The raid target bar can also mark the enemy under your mouse with the next free icon, always or only while you hold Ctrl, Alt or Shift. This is off by default and only for the raid leader and assistants. It uses the icons you chose for the Automarker.
- Optional, only for 1.14.2: with the proxy patch (a separate download, in the folder `proxy-patch`), clicking the raid target bar always targets the exact mob, and boss adds that nobody targets get an icon too. Without the patch, a click during a fight on 1.14.2 targets the nearest mob with that name. The Raid marks page shows whether the patch is active. On 1.12.1 you don't need it.

### Options window
- The window has a new look and you no longer have to scroll. Long pages have tabs, and lists show all their choices at once.
- Open a raid and you go straight to a boss, with the other bosses of that raid in a list next to it.
- The Bars & colors page shows sample bars that change along with your settings. The Oldskool skin (the look of the original BigWigs) and the Global scale are on that page too. All timer bar colors are together on one page.
- "Raid tools" is now split into Raid marks, Panels, Raid timers and Group checks. World buffs and Bombard Slime are under Raid timers. The Plugins pages are above the bosses, and the menu text is larger.
- The threat options are grouped into Panel and Warnings. You choose your profile on the Profiles page, together with export and import.
- The "Running now" switch is gone from the boss pages, because boss alerts start by themselves. The General page no longer shows the same switch twice, and Config mode is now only the button at the top. Debugging and About are still there in chat: `/bw debug` and `/bw about`.
- Clearer names: "Disabled" on the warning sign and the proximity panel is now a "Show" switch, "Transparency" is called "Opacity", and the victory sounds have readable names. Your settings stay as they are.
- Buttons that reset, delete or switch something off are dark red. Buttons you can't use right now are grey. Empty title rows are gone.

### Outdated version warning
- Big Wigs now tells you when your version is outdated, in red, in chat and in the options window. It learns this from other Big Wigs K5 players in your guild and group, and remembers it until you update.
- Your version number is shown in chat when you log in and at the top of the options window.

### Proximity
- You can now set the distance yourself, from 10 to 30 yards. Click the distance on the panel and type a number, or use the Distance bar in the options (Panels). `/bwp` still opens and closes the panel.
- On Ragnaros the distance can't go below 20 yards, and on Sapphiron and Kel'Thuzad not below 11. If yours is higher it stays, and your own distance comes back after the fight.
- More distances can be measured: every yard on 1.12.1 with SuperWoW, and also 18, 23 and 28 yards on 1.14.2. If your game can't measure the distance you picked, the next higher one is used.

### Threat meter
- Druids who never learned Aquatic Form now get the right threat in Cat Form.
- Druids with Feral Instinct no longer show a little too much threat in Bear Form.
- Paladins: Righteous Fury now also counts for the threat of your own heals.
- Priests: Silent Resolve no longer lowers the threat of Fire, Frost and Nature wands. Shadow Affinity no longer lowers the threat of wands and Mana Burn.
- These talents and set bonuses now use the game's own numbers: Improved Tranquility, Shadow Affinity, Improved Righteous Fury, the mage set Netherwind (Fireball) and the warlock set Plagueheart (critical Immolates).
- 1.14.2: if you are the only one with Big Wigs and reload during a fight, the main list now also shows the server's number for players without a threat meter.

### Switches that now work
- These switches did nothing before. If you had one of them off, it is really off now:
  - Molten Core and Blackrock Spire: Baron Geddon (big icon), Drakkisath (big icon)
  - Dire Maul: Captain Kromcrush (Retaliation, Adds, Fear)
  - Zul'Gurub: Mar'li (Poison Bolt Volley), Thekal (Force Punch, Tigers), Venoxis (Dead adds)
  - Ahn'Qiraj: Ayamiss (Sacrifice), Qiraji Champion (Intimidating Shout), Anubisath Sentinel (Abilities)
  - Naxxramas: Patchwerk (Hateful Strike), Razuvious (Unbalancing Strike)
  - Other: Pull timer, Bombard Slime messages, World buff bars
- Switches that had nothing behind them are gone: Ayamiss "Place icon", Heigan "Engage Alert", C'Thun "Dark Glare Group Warning" and the second Detonate icon switch of Kel'Thuzad.

### Fight logs
- The boss timer log now saves one short summary per fight: boss, date, attempt, length, kill or wipe, and for every boss spell how often it came, when it first came and how much time was between casts. Fights you already saved are turned into summaries.
- The threat log (Plugins > Threat > Record threat log, off by default) now records every raid boss fight. It notes when the boss switches target, someone takes aggro, threat is reset or somebody's threat jumps, with the top 5 and your own threat. Each fight ends with a summary. Trash and dungeons are not recorded.
- On Ragnaros the threat log also notes who he turns to before a knockback, and who gets hit by it.
- Both logs keep whole raids. When a log is full, the oldest raid is removed first.
- The list of early and late timers (Timer deviations) only looks at bars for a boss's next cast. It is now a table with one line per bar per raid.

### Small fixes
- The combat log range sliders show the range you have set. They always showed 195.
- Firemaw's options no longer say Flamegor, and the two switches that were both called "Taunt big icon alert" have their own names.

## 3.0.8

### Threat meter
- The bars now show how close each player is to pulling aggro: at 110% of the tank's threat in melee, at 130% at range. If your bar is above the tank's, you pull aggro. Your bar turns red, flashes and grows when you get too close, as long as the pull warning is on. Melee or ranged is decided by each player's last attack.
- New warnings, each off until you switch it on: a countdown when you are about to pull aggro, a message when a taunt fails, and a check of who has Blessing of Salvation.
- "Aggro on you!" only shows for bosses, and "High threat" only for elites and bosses. Both are only for you and never go out as a raid warning. The percentage no longer goes far above 100% while someone else still has aggro.
- The raid leader and assistants can set the master target with the "Set MT" button, in the menu of your target, or with `/bmt`.
- You can choose the look of KLH Threat Meter (KTM) as a second skin.
- The X on the panel now only hides it until the next fight.
- Onyxia's Knock Away now lowers threat by 25%, as on the server.

### Blackwing Lair
- Vulnerability messages name the mob and show its raid icon, once per mob.
- Razorgore: the egg counter now reaches 30, and phase 2 is noticed.
- Vaelastrasz: each bomb is whispered once, and only to the player who has it.
- Suppression Room: rogues get one whisper per device.
- Chromaggus: the vulnerability messages and breath bars are fixed.
- Nefarian: the drakonid counter is fixed, and phase 1 has bars for Lord Victor Nefarius.

### Other new things
- New res panel: shows who is being resurrected and the cooldowns of Rebirth and Ankh. It works together with CT_RaidAssist and oRA2.
- Proximity: `/bwp` opens the panel. `/bwp` with a number sets the distance to 10, 11 or 30 yards, and so does a click on the distance. The panel opens by itself on Ragnaros.
- `/pull` starts a 10 second pull countdown.
- Pick your victory sound on the Sounds page.
- Make parts of the addon see-through: in config mode, hold Ctrl and use the mouse wheel over an anchor.

### Small fixes
- All battleground bars and timers stop when you leave the battleground.
- When one boss or feature stops, it no longer removes the bars of the others. Boss bars also start if Big Wigs only notices the boss when you are already in combat, for example after a reload.
- 1.14.2: several things that missed spells now see them: Razorgore, the res panel, battleground power-ups and sending your heals.
- 1.14.2: alerts that depend on the kind of damage, such as Fire or Nature, now work.
- Drakkisath is now listed under Upper Blackrock Spire and Captain Kromcrush under Dire Maul.

## 3.0.7

### Healing
- New: "Send my heals" (Raid tools, on by default, for priests, paladins, shamans and druids). If you heal without a heal prediction addon, Big Wigs now sends your heals, so other players see them coming on their raid frames. It stays silent if another addon already does this. The first cast of each spell rank is only used to learn how much it heals.
- Raid frames on 1.12.1 (Luna, NotGrid, pfUI) show healers from both game versions. Raid frames on 1.14.2 (Luna, ZPerl, Grid2, ElvUI) show 1.14.2 healers this way.
- 1.14.2: your raid frames now also show the heals of 1.12.1 healers. One Big Wigs player in the group passes them on to players without Big Wigs, who see them under that player's name.
- 1.14.2: Renew, Rejuvenation and Regrowth from 1.12.1 healers are shown too, but only to Big Wigs players.

### Options
- The threat meter has its own page: Plugins > Threat. The KTM threat reset is there too. Your settings stay as they are.

## 3.0.6

### Threat meter: right numbers
- A player who uses KLH Threat Meter and taunts now shows the right threat on every mob. It could be wrong for up to a minute.
- In big pulls, numbers that are far off are corrected after 1 second instead of up to 5.
- Players without Big Wigs no longer show threat on a mob they did nothing to.
- When another tank taunts a mob off you, your own Big Wigs now counts that taunt.
- 1.12.1 without SuperWoW: when several mobs have the same name, your taunt now uses the threat of the mob you are targeting.

### Threat meter: master target
- The master target now works like in KLH Threat Meter. The raid leader or an assistant sets or clears it with the new "MT" button or with `/bw`, and chat shows who changed it. It is cleared when a world boss dies, and set for everybody when a boss yells at a new phase.
- A master target set by any raid member is followed, like in KLH Threat Meter. A threat reset for the raid is still only accepted from the raid leader and assistants.
- The panel shows the master target if there is one, otherwise your target, otherwise the target of your target (handy for healers). The name of the mob is at the top.
- New option "Show all mobs" (off by default): one row per player and mob, with the raid icon and the percentage of the highest threat on that mob.

## 3.0.5

### New threat meter
- See everybody's threat on your target (Raid tools > Threat meter). 1.12.1 and 1.14.2 players see the same list, and it works together with KLH Threat Meter (KTM) and KTMClassic.
- Every mob has its own numbers, even when several mobs have the same name. On 1.12.1 without SuperWoW the game can't tell those mobs apart, so other Big Wigs players in the group help out.
- Players without a threat meter are on the list too, with an estimate from the combat log.
- You get a warning before you pull aggro (110% in melee, 130% at range) and a message when a mob turns to another player.
- Your numbers survive a reload or a crash, and you get them when you join late. Threat is cleared when a boss resets it, for example at Kel'Thuzad's Chains or phase 2, also without KTM.
- You can record a threat log if you want.
- 1.14.2: the numbers of Big Wigs players are no longer replaced by those of JimsProxy, which doesn't know the threat talents of mages. A fire mage showed 1.43 times too much.

### Molten Core
- Majordomo: new "Teleport" option that warns when he teleports a player and shows when the next Teleport can come. On 1.12 the game doesn't report the Teleport itself, so Big Wigs notices it when the player gets burned by the coals. The first one comes 16 to 21 seconds after the pull. The times are from 21 recorded pulls.
- Majordomo: the "stop casting" and "melee out" sounds for his shields now play. They never did before.
- Shazzrah: the Blink bar and warning now follow his real Blinks, on both game versions. The first comes 39 to 49 seconds after the pull, the next ones after 44 to 50 seconds, and the warning comes 3 seconds before the earliest moment. The game doesn't report his Blink, so Big Wigs works it out from who he hits. In recorded fights it found 10 of 12 Blinks, without a false alarm.
- Shazzrah: the Deaden Magic alert now works on 1.12 too. Big Wigs notices that spells suddenly do half damage on him, usually about a second after the cast. It can miss one: in recorded fights it found 33 of the 40 that stayed up longer than 3 seconds, without a false alarm.
- Shazzrah: the Counterspell sounds now play. They never did before.
- Golemagg: new Pyroblast bar. The first one comes 5 to 7 seconds after the pull, and each next one 5 to 7 seconds after the last.

### Other raids
- Skeram: new alerts when he teleports to another platform and when he starts to cast Arcane Explosion. On 1.12 you see the teleport when he splits; for his other teleports someone in the raid needs Big Wigs K5 on 1.14.
- Suppression Room: new "Rogue disarm alert" (on by default). Rogues get a message and a sound when a Suppression Device is armed. Big Wigs now notices this when 3 players are hit instead of 4. "Whisper Rogues" is still a separate option and off by default.

### Small fixes
- Raid leaders and assistants without KLH Threat Meter no longer get an error at the pull of 26 bosses. KTM users still get the master target and the threat reset.
- `/bw` and `/bigwigs` always open Big Wigs K5, also when another BigWigs is loaded.
- 1.14.2: spells that are fully absorbed are now noticed, as on 1.12.1.

## 3.0.4
These fixes were not yet tested in game when this version came out.

- Suppression Room: the whisper to rogues is now off by default. Turn it on with "Whisper Rogues".
- 1.12.1: fixed an error in Dire Maul.

## 3.0.3
Apart from the error fixes, the changes in this version were not yet tested in game when it came out.

### New
- If you join a fight late or reload, your bars now start with the time that is really left. Raid members who are already fighting tell your Big Wigs how long the fight has been going.
- Bars that have nothing to do with raids now also work solo and in a party: portals, battlegrounds, world buffs, PvP and the battleground queue.
- Suppression Room: when a Suppression Device is armed, every rogue gets one whisper that it needs disarming.
- Suppression Room: 10 minute respawn bars for every Death Talon Hatcher and Blackwing Taskmaster you kill. They are cleared when Broodlord dies.
- Broodlord: a short warning and a 4 second bar at every Knock Away, because the tank loses 25% threat and damage dealers should hold back for a moment. There is also a "Kill welps" message when Corrupted Whelps join the fight, at most once every 10 seconds. You can switch both off.
- New trash timers: Ancient Core Hound (Molten Core), Gurubashi Berserker (Zul'Gurub) and Stoneskin Gargoyle (Naxxramas). They restart at every real cast.

### Small fixes
- Fixed an error about Death Talon Overseer, and missing texts when you change the bar scale or grow direction.
- For developers: automatic checks now find missing boss names and texts before a release, and the timer log tool can list every single cast.

## 3.0.2
The changes to the addon in this version were not yet tested in game when it came out.

### Blackwing Lair
- Vaelastrasz: the player with Burning Adrenaline now really gets the whisper, and only one. It no longer matters whether the sender is raid leader or assistant, or has raid warning whispers on.
- Vaelastrasz: the player with the bomb also says so in /say (new "Say Bomb" option, on by default).
- Razorgore: the egg counter no longer goes back to 0 when the raid briefly drops out of combat, and the Mind Control and orb bars stay. Taking the orb again no longer removes the egg bar or restarts the orb bar.
- Chromaggus: after his first breath, the bar for the second one is set to exactly 30 seconds later. It used to disappear. The breath bars also keep counting when a breath is missed.
- Death Talon Wyrmguard and Overseer: the damage type they are weak to is now announced on screen, also when it changes. On 1.14.2 resisted and absorbed damage counts too.

### Other
- The README now explains what K5 adds and why boss timers have to adjust, with examples from real raids.

## 3.0.1
- Better timers in Blackwing Lair, taken from two full raids: Broodlord (Blast Wave, Knock Away), Flamegor (first Frenzy) and Nefarian (Shadow Flame).
- New bars in Blackwing Lair, each with its own switch: Broodlord Cleave, Vaelastrasz Cleave, Tail Sweep and Fire Nova, Flamegor Fire Nova and Nefarian Tail Lash. They were not yet tested in game when this version came out.

## 3.0.0
- First public release.
