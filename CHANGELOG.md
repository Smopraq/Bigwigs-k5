# Changelog

## Unreleased
- Automarker (Raid marks): choose the order of the raid icons, which of the 8 are used and how many mobs are marked at most. This also counts for "Mark enemies under the mouse". Boss adds can be switched off per boss, and trash mobs you put on a list (your target, or a typed name) are marked too. If you change nothing, it works as before.
- Raid target bar: enemies under the mouse can be marked only while you hold Ctrl, Alt or Shift.
- New, 1.14.2 only: optional exact targeting. With the proxy patch (folder `proxy-patch`, a separate download) a click on the raid target bar targets the exact mob, and boss adds nobody targets get marked too. Raid marks in the options window shows whether it is active. 1.12.1 players don't need it.
- Options window: "Raid tools" is split into Raid marks, Panels, Raid timers and Group checks. World buffs and Bombard Slime moved to Raid timers. The Plugins pages now stand above the bosses, and the menu text is larger.
- Options window: all timer bar colors are on one page, the threat options are grouped into Panel, Warnings and Log, and choosing a profile is on the Profiles page with export and import.
- Options window: the General page no longer shows the same switch twice, and Config mode is only the button at the top. Debugging and About are still there in chat: `/bw debug` and `/bw about`.
- Options window: Global scale and the Oldskool skin are at the top of Bars & colors, Glow color is on the Emphasize page, and the tooltip switches are under Minimap icon.
- Options window: the help line at the bottom and the client line under the title are gone, so the menu and the pages show one more row.
- Options window: the switches on the boss pages are written the same way everywhere, without typing errors and shorthand such as "BigIcon" and "MC".
- Options window: "Running now" stands under the alerts of a boss, not above them, and the version number has no text behind it until it was compared with another player.
- Options window: every page fits without scrolling. The settings stand in two columns, and long switch names are short; the full explanation is in the tooltip. Only the log on Timer deviations scrolls when it is long.
- Options window: buttons that reset, delete or switch off are dark red, buttons that can't do anything are greyed out, and empty title rows are gone.
- Options window: clearer names. "Disabled" on the warning sign and the proximity panel is now a "Show" switch, and "Transparency" is "Opacity". Your settings stay as they are.
- Switches that did nothing now work: Ayamiss (Sacrifice), Qiraji Champion (Intimidating Shout), Anubisath Sentinel (Abilities), Captain Kromcrush (Retaliation, Adds, Fear), Baron Geddon (big icon), Patchwerk (Hateful Strike), Razuvious (Unbalancing Strike), Drakkisath (big icon), Mar'li (Poison Bolt Volley), Thekal (Force Punch, Tigers), Venoxis (Dead adds), Pull timer, Bombard Slime messages and World buff bars. If you had one of these off, it is really off now.
- Removed switches that had nothing behind them: Ayamiss "Place icon", Heigan "Engage Alert", C'Thun "Dark Glare Group Warning", and Kel'Thuzad's second Detonate icon switch.
- Combat log range: the sliders show the range that is set. They always showed 195.
- Firemaw: his options no longer name Flamegor, and the two "Taunt big icon alert" switches have their own names.
- Options window: shows the version number next to the title, and whether it is outdated. Players with Big Wigs K5 tell each other their version in the guild and in the group; a newer one is remembered until you update.
- The version number is also printed in chat when the addon loads. When it is outdated, chat and the options window say so in red: "Update now!"
- Proximity: set the distance yourself, from 10 to 30 yards. Click the distance on the panel and type it, or use the Distance bar on the options page (Panels). `/bwp` still opens and closes the panel.
- Proximity: during Ragnaros (20 yards), Sapphiron and Kel'Thuzad (11) the distance cannot be lower than that. A higher one is kept, and your own distance comes back after the fight.
- Proximity: more distances can be measured. 1.12.1 with SuperWoW measures every yard, 1.14.2 also 18, 23 and 28. Any other distance is checked at the next one up.
- New raid target bar (Raid marks, off by default): the raid icons that are on mobs, with the number of raid or party members targeting each. Left-click targets that mob, right-click puts that icon on your target. Raid leader and assistants can show all 8 icons to set marks; everybody else sees only the icons in use.
- Raid target bar: "Mark enemies under the mouse" (off by default) gives an unmarked enemy under your mouse the next free icon. Raid leader and assistants only.
- Boss timer log: saves one summary per fight instead of every cast: boss, date, attempt, length, kill or wipe, and for every boss spell the number of casts, the time of the first cast, the average, shortest and longest gap and the outliers with their time in the fight. Fights already saved are turned into summaries once. Whole raids are kept; when it is full, the oldest raid goes first.
- Threat log (Plugins > Threat > Record threat log, off by default): records every raid boss fight, with boss, date and attempt. A line is written when the boss switches target, someone takes aggro, threat is reset or a number jumps, with the top 5 and your own threat. Each fight ends with a summary. Whole raids are kept; when it is full, the oldest raid goes first. No trash, no dungeons.
- Threat log on Ragnaros: his target is read on every frame after his "By fire be purged" yell, and saved next to the players his knockback hit.
- Synced boss bars: the real cast governs the bar. When your own client sees the cast, the bar restarts from it and no earlier sync can block that. When it does not, the syncs of two or more raid members that arrive together move the bar. One stray sync, or syncs that come sooner than the shortest real gap in the logs, never move it.
- Ragnaros: the first knockback bar starts from his first melee hit, whoever has him targeted. After he comes back up, the bar goes on from the time that was left when he submerged.
- Baron Geddon: Ignite Mana, Inferno and Living Bomb bars restart on the cast and run from the earliest to the latest moment seen in the logs. The first and the next Ignite Mana times are no longer swapped.
- Shazzrah: the Counterspell bar restarts on every cast on 1.14.2, not only when he interrupts somebody; Counterspell and Curse have a from-to window.
- Lucifron and Gehennas: the Curse bars restart on the cast and have a from-to window; Lucifron's first Curse and Doom come at the right time.
- Vaelastrasz and Broodlord: Cleave, Tail Sweep, Blast Wave and Knock Away bars restart on the cast; Cleave, Blast Wave and Knock Away have a from-to window.
- Flamegor: the first and the next Frenzy come at the right time; the Fire Nova bar runs the 2 seconds from a Frenzy to its Fire Nova and stops when the Frenzy is removed.
- Razorgore: in phase 2 the Fireball Volley, Conflagration and War Stomp bars start again after every cast.
- Chromaggus: the vulnerability bar has a from-to window of 17 to 25 seconds.
- Onyxia: the Knock Away bar starts only from a real Knock Away and no longer repeats by itself.
- Timer deviations: only bars that count down to a boss's next cast are judged, and the log keeps one summary line per bar per raid instead of every flag.
- Bars stop when the thing they track is gone: boss, debuff, battleground, resurrection, crowd control, Tranq and portal bars stop when you leave their zone. World buffs, the queue pop, pull and custom timers and the Fear Ward cooldown keep running.
- Boss modules only run in their own zone, so a fight you left no longer restarts its bars or its log from outside. Ignite, crowd control, Tranq, tank cooldown and portal bars only start for raid members in your zone.
- Bars with a time range ("Fear" between 20 and 30 seconds) now stop with the other boss bars on a wipe or a kill.
- Tranquilizing Shot: the 20 second cooldown bars show for every hunter near you, on every Frenzy boss, also when that hunter does not run Big Wigs. A resisted or missed shot is announced and starts the bar too.
- Every bar and alert that listens to a yell, emote, system or combat text now reads the words that carry the meaning ("under attack" + the tower name) instead of an exact copy of the text. Capitals, punctuation and extra spaces no longer stop a trigger.
- Sulfuron: the Flame Spear bar works (its trigger never read the text).
- Threat meter: a bear with Feral Instinct counts 1.45 times its damage, not 1.495. The talent adds to the Bear Form bonus.
- Threat meter: a druid's form is read from the rage or energy bar, so Cat Form is right for a druid without Aquatic Form.
- Threat meter: Righteous Fury now also raises the threat of a paladin's own heals.
- Threat meter: talents and set bonuses use the values of the game's spell data: Improved Tranquility 50% per rank, Shadow Affinity 8/16/25%, Improved Righteous Fury 16/33/50%, Netherwind takes 20 from a Fireball, a critical Immolate with Plagueheart is lowered twice.
- Threat meter: Silent Resolve no longer lowers Fire, Frost and Nature wand shots; Shadow Affinity no longer lowers wand shots and Mana Burn.
- Threat meter, 1.14.2: after a reload in the middle of a fight, a player without a threat meter now gets the server's number on the main list too, when you are the only Big Wigs player.

## 3.0.8
- Threat meter: each bar is the player's share of pulling aggro (110% melee, 130% ranged, picked from each player's own last attack, not from distance). Above the tank means you pull aggro: your bar turns red, flashes and grows while the pull warning is on.
- Threat meter: "Aggro on you!" for bosses only, "High threat: N%" for elites and bosses only, never sent as a raid warning; the percent no longer goes far above 100% while the holder keeps aggro. New aggro countdown, failed taunt and Salvation checks.
- Threat meter: "Set MT" button (raid leader and assistants), "Set master target" in the target menu, and `/bmt`. KTM look as a second skin. The X now hides the panel until the next fight only.
- Threat meter: Onyxia's Knock Away takes 25% threat, as on the server.
- New res panel: res casts and Rebirth/Ankh cooldowns, shared with CT_RaidAssist and oRA2 users.
- Transparency: Ctrl + mouse wheel over an anchor in config mode sets that section's opacity.
- Proximity: `/bwp` opens the frame by hand, `/bwp <yards>` at 10, 11 or 30 yards; click the distance on the frame to change it. Opens on Ragnaros.
- `/pull` starts the 10 second pull countdown.
- New "Victory sound" choice on the Sounds page (default lekkerwinnen.mp3).
- BWL: vulnerability callouts name the mob and carry its raid icon, once per mob; Chromaggus vulnerabilities and breath bars fixed; Razorgore egg counter reaches 30 and phase 2; Vaelastrasz bomb whispers go out once per bomb, only to the bombed player; Suppression Room rogue whispers once per device; Nefarian drakonid counter fixed and phase 1 Lord Victor bars.
- 1.14.2: triggers that matched spell ids now match spell names (the client hands addons spell id 0): Razorgore, res panel, battleground power-ups, heal sender.
- 1.14.2: combat lines with a school word ("Fire damage") now match their triggers.
- Battlegrounds: all bars and timers stop when you leave a battleground.
- Bars: a module that ends no longer removes other modules' bars; a module set up during combat engages.
- Options: Drakkisath and Captain Kromcrush are listed under Upper Blackrock Spire and Dire Maul.

## 3.0.7
- Options window: new Plugins > Threat page with the whole threat meter and the KTM threat reset. They were on Raid tools before. Your saved settings stay as they are.
- New "Send my heals" option on Raid tools (on by default; priests, paladins, shamans and druids only): a healer without a heal prediction addon now sends their heals, so other players' raid frames show them. 1.12.1 frames (Luna, NotGrid, pfUI) see healers on both clients; 1.14.2 frames (Luna, ZPerl, Grid2, ElvUI) see 1.14.2 healers. It stays silent while another addon already sends your heals. The first cast of each spell rank only measures its size.
- 1.14.2: heals of 1.12.1 healers now reach 1.14.2 raid frames. Every 1.14.2 Big Wigs puts them into its own LibHealComm-4.0 under the healer's name, and one Big Wigs player in the group passes them on to frame users without Big Wigs, under that player's name.
- 1.14.2: Renew, Rejuvenation and Regrowth of 1.12.1 healers are predicted too, with the tick size measured from the combat log. Only Big Wigs players see these; they cannot be passed on to players without Big Wigs.

## 3.0.6
- Threat meter: a KLH Threat Meter user who taunts now gets the right number on every mob. The total that player sends was divided wrongly after a taunt, up to a full minute long.
- Threat meter: in pulls with many mobs the list of a mob is sent again after 1 second when a number on the panels is far off, instead of after up to 5 seconds.
- Threat meter: the number of a player without Big Wigs no longer shows on a mob that player did nothing to.
- Threat meter: your client now counts the taunt of another tank who takes a mob from you.
- Threat meter: on 1.12.1 without SuperWoW your own taunt uses the threat on the mob you target when more mobs share its name.
- Threat meter: the master target now works as in KLH Threat Meter. Set or clear it with the new "MT" button in the panel title or `/bw` (raid leader or assistant only). A chat line tells who changed it. A dead world boss is cleared as master target, and boss phase yells set it on every client.
- Threat meter: the panel shows the master target while one is set, else your target, else your target's target (useful for healers). The title is the name of the mob.
- Threat meter: new "Show all mobs" option (off by default): one row per player and mob, with raid icon and percent of that mob's top threat.
- Threat meter: a master target set by any raid member is followed, as in KLH Threat Meter. A raid threat reset is still taken from the raid leader and assistants only.

## 3.0.5
- New threat meter (Raid tools > Threat meter): panel with every group member's threat on your target, the same list on 1.12.1 and 1.14.2. Big Wigs counts your own threat (rules, talents, gear and boss effects of KLH Threat Meter 17.35, kept per mob) and sends it to the group in KTM's own format, so KTM and KTMClassic users are included. Every mob has its own numbers, also when several mobs share a name: the 1.14.2 client and a 1.12.1 client with SuperWoW read the mob's own id, and tell a plain 1.12.1 client which of the mobs it is looking at. A total from KLH Threat Meter is split over the mobs that player really fought. Players without a threat meter are counted from the combat log with the same rules (stance, forms, usual threat talents), by one Big Wigs player per mob. Numbers survive a reload, a crash and a late join. "Mob now on X" follows the mob's target; the pre-pull warning uses the 110% melee / 130% ranged pull line. Threat clears with every KTM reset (Kel'Thuzad Chains, phase 2), also without KTM installed. Optional threat log.
- 1.14.2: a Big Wigs player's number is no longer replaced by the JimsProxy threat engine, which does not know the threat talents of mages (a fire mage showed 1.43 times too much).
- 1.14.2: fully absorbed spells now produce the same combat line as on 1.12.1.
- Fixed a Lua error at the pull of 26 bosses for raid leaders and officers without KLH Threat Meter (always on 1.14.2): the boss modules called KTM directly. Big Wigs now sends the raid target and the threat reset itself, so KTM users still get them.
- MC Majordomo: new "Teleport" option. Warns when he teleports a player (with the name when the combat log gives it) and shows a "Next Teleport" interval bar, timed from 21 Kronos V pulls: first 16-21 s after the pull, the second of each pair 5-10 s later, the next pair 15-25 s after that. The 1.12 combat log has no line for his Teleport, so on 1.12 K5 takes the teleported player's first hit from the burning coals ("X suffers N points of fire damage."); a 1.12-only raid gets the warning and the bar too. Checked against a recorded 1.12 fight: all 10 Teleports found; once, two more players touched the coals inside the pair gap and were not counted. Fixed: the stop-casting / melee-out sounds for Magic Reflection and Damage Shield never played (the code read a "sound" option, the option is "sounds"). Shield timers unchanged.
- AQ40 Skeram: new "Teleport (blink) Alert" when Skeram teleports to another platform (vmangos and cmangos reset his threat on every teleport; one alert per teleport, also when his images teleport with him at a split) and new "Arcane Explosion Alert" when he begins to cast it. Both react to the real cast, no timer. The 1.12 combat log has no line for his Teleport, so on 1.12 the blink alert at each split comes from his "Summon Images" cast and every other blink from raid members who run K5 on 1.14; Arcane Explosion is seen on both clients.
- MC Shazzrah: the Blink bar and warning now restart on his real blink, on 1.12 and 1.14. Neither client prints a line for it, so K5 reads it from his Arcane Explosion: it stops hitting his tank and hits a new group. Replayed on 16 recorded Kronos V kills: 10 of 12 blinks found, no false one (missed: one into the same crowd, one while the tank was already out of range). The old trigger never fired. The repeating 25-second guess after a blink is gone. The bar now uses his real Kronos V times: first Blink 39 to 49 s after the pull, then 44 to 50 s (was 25 s for both); the early warning comes 3 s before the earliest possible Blink.
- MC Shazzrah: the Deaden Magic alert now works on 1.12 too. The 1.12 client prints no line when a hostile mob gains a buff, so the alert never fired there. K5 now sees it in the damage: Deaden Magic halves every spell that hits him, and two players' spells hitting for half raise the alert. A Purge or Dispel Magic on him, or spells hitting for full again, ends it. Replayed on 17 recorded Kronos V kills as a 1.12 client: 33 of 40 Deaden Magics that stayed up longer than 3 s found, typically about 1 s after the cast, no false alert. On the recorded 1.12 kill it gives 9 alerts for 11 dispels; the old code gave none. On 1.14 the alert still comes from the real buff line.
- MC Shazzrah: fixed the Counterspell sounds, which never played (the code read a "sound" option, the option is "sounds").
- MC Golemagg: new "Pyroblast bar", an interval bar of 5-7 s from the pull and from every real Pyroblast hit or resist, timed from 29 Kronos V pulls.
- BWL Suppression Room: new "Rogue disarm alert" option (on by default). Rogues get an on-screen message and sound when a Suppression Device is armed. It now counts as armed when the Suppression Aura hits 3 players (was 4). "Whisper Rogues" stays a separate option and is still off by default.
- `/bw` and `/bigwigs` now always go to Big Wigs K5 on both clients, also when another BigWigs is loaded next to it.

## 3.0.4
- BWL Suppression Room: the rogue whisper for an armed Suppression Device is now off by default. Turn it on with the "Whisper Rogues" option. Untested in game.
- 1.12.1: fixed the AceConsole console error in Dire Maul (spaces are stripped from zone keys in the boss options). Untested in game.

## 3.0.3
- Late joiners and reloaders get shortened timers: when you engage a fight that is already running, every OnEngage bar, interval bar and delayed message is shortened by the time already elapsed. Engaged raid members answer a late client with the fight's elapsed time (fallback after 1.5 s if nobody answers). Real-cast bars are unchanged. Untested in game.
- Non-raid bars now show outside raids: portal bars, battleground, world buff, PvP and queue-pop timers work solo and in a party. The core always enables its non-boss modules and no longer switches off when you leave a group. Boss modules still enable by zone and mob. Untested in game.
- Fixed the "Babble-Boss-2.2: Translation Death Talon Overseer does not exist" error, and missing Bars locale keys for the `/bw scale` and grow-direction messages.
- New CI checks (lua50, babble, locale) catch missing Babble-Boss and locale keys before they reach the game.
- BWL Suppression Room: new alert when a Suppression Device is armed (Suppression Aura hits 4 or more players within 3 s). One whisper to every rogue, no raid message ("There is a trap that needs disarming!"), sent by one client only, once per arming. The module enables when you (or, on entering combat, anyone in your raid) target a Blackwing Taskmaster, Death Talon Hatcher or Broodlord Lashlayer (the room's mobs per the cmangos BWL data; devices re-arm after 30-120 s while Broodlord lives). Untested in game.
- BWL Suppression Room: 10 minute respawn bars for each Death Talon Hatcher and Blackwing Taskmaster you kill (cleared when Broodlord Lashlayer dies). Respawn time from CMaNGOS classic-db (600 s), not yet seen in game. Bars now survive leaving combat for modules that set persistBars.
- New trash timers: Ancient Core Hound (MC) random debuff 12-15s then 14-24s; Gurubashi Berserker (ZG) Thunderclap 5s and Intimidating Roar 15s then 25s; Stoneskin Gargoyle (Naxx) Stoneskin 6s. Bars re-sync to every real cast. Untested in game.
- Broodlord Lashlayer: short warning at every Knock Away (it drops the main tank's threat by 25%, so DPS holds back briefly), with a 4 s bar. Corrupted Whelps in combat during the fight announce "Kill welps" (throttled to once per 10 s). Both have options. Untested in game.
- tools/timerlog.py: new `--raw` (aligned Type | Obs | Time table, one row per cast, with an ability legend) and `--raw-csv FILE` for the raw cast times.

## 3.0.2
- Vaelastrasz: Burning Adrenaline whispers now reach the player. The Whisper option no longer depends on the global Raid Warning whisper switch (off by default) or on the sender being leader/assist, and only one client whispers (no duplicates). Untested in game.
- Vaelastrasz: the player who gets Burning Adrenaline now announces it themselves in /say (new "Say Bomb" option, on by default); the existing Whisper option still whispers the bomb (untested in game).
- Razorgore: the "Eggs destroyed" count no longer resets to 0 (and the counter bar no longer restarts) when the module is rebooted mid-phase-1, e.g. after a false wipe detection while the raid briefly drops combat. The count is kept for 5 minutes and cleared on a fresh pull or phase 2. Phase 1 no longer treats a brief raid-wide drop out of combat as a wipe (needs 60 s of calm, or your own death), so the MC and orb bars are no longer cleared mid-fight. Untested in game.
- Razorgore: re-taking the orb no longer removes the Destroy Egg bar or restarts the Orb control bar; control only counts as lost after about 6 s without the boss being controlled (untested in game).
- Chromaggus: after the first real breath cast, the second breath bar is re-synced to exactly 30 s later (tonight's BWL log: breaths alternate every 30.0 s, each repeats every 60 s; the 58 s + 2 s cast value was already right). Previously the second-breath bar vanished at the first cast. Untested in game.
- Chromaggus: the next-breath countdown no longer disappears when a breath cast is missed. It keeps predicting the next two cycles until a real cast re-syncs it, and the leftover "First/Second Breath" bars are now removed on the first real cast. Untested in game.
- BWL Wyrmguard and Death Talon Overseer vulnerability: now announces the vulnerable school on screen (and again when it changes), reads the 1.14.2 combat log directly so resisted/absorbed damage counts, and swaps the bar on change. Untested in game.
- README: new "What K5 adds" overview and a "Why timers must adjust" section with spread data from real Molten Core and BWL logs.

## 3.0.1
- BWL timers retuned from two full real runs: Broodlord first Blast Wave 14 s, first Knock Away 15 s, Knock Away repeat 18 s; Flamegor first Frenzy 3 s; Nefarian Shadow Flame 14 s.
- New BWL bars (values from real log data, untested in game): Broodlord Cleave, Vaelastrasz Cleave / Tail Sweep / Fire Nova, Flamegor Fire Nova, Nefarian Tail Lash. Each has its own option toggle.

## 3.0.0
- Initial public release.
