# Changelog

## Unreleased
- MC Majordomo: new "Teleport" option. Warns when he teleports a player (with the name when the combat log gives it) and shows a "Next Teleport" interval bar, timed from 21 Kronos V pulls: first 16-21 s after the pull, the second of each pair 5-10 s later, the next pair 15-25 s after that. The 1.12 combat log has no line for his Teleport, so on 1.12 K5 takes the teleported player's first hit from the burning coals ("X suffers N points of fire damage."); a 1.12-only raid gets the warning and the bar too. Checked against a recorded 1.12 fight: all 10 Teleports found; once, two more players touched the coals inside the pair gap and were not counted. Fixed: the stop-casting / melee-out sounds for Magic Reflection and Damage Shield never played (the code read a "sound" option, the option is "sounds"). Shield timers unchanged.
- AQ40 Skeram: new "Teleport (blink) Alert" when Skeram teleports to another platform (vmangos and cmangos reset his threat on every teleport; one alert per teleport, also when his images teleport with him at a split) and new "Arcane Explosion Alert" when he begins to cast it. Both react to the real cast, no timer. The 1.12 combat log has no line for his Teleport, so on 1.12 the blink alert at each split comes from his "Summon Images" cast and every other blink from raid members who run K5 on 1.14; Arcane Explosion is seen on both clients.
- MC Shazzrah: the Blink bar and warning now restart on his real blink, on 1.12 and 1.14. Neither client prints a line for it, so K5 reads it from his Arcane Explosion: it stops hitting his tank and hits a new group. Replayed on 16 recorded Kronos V kills: 10 of 12 blinks found, no false one (missed: one into the same crowd, one while the tank was already out of range). The old trigger never fired. The repeating 25-second guess after a blink is gone. The bar now uses his real Kronos V times: first Blink 39 to 49 s after the pull, then 44 to 50 s (was 25 s for both); the early warning comes 3 s before the earliest possible Blink.
- MC Golemagg: new "Pyroblast bar", an interval bar of 5-7 s from the pull and from every real Pyroblast hit or resist, timed from 29 Kronos V pulls.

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
