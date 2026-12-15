# Changelog

## Unreleased
- BWL Suppression Room: new alert when a Suppression Device is armed (Suppression Aura hits 4 or more players within 3 s). One whisper to every rogue, no raid message ("There is a trap that needs disarming!"), sent by one client only, once per arming. The module enables when you (or, on entering combat, anyone in your raid) target a Blackwing Taskmaster, Death Talon Hatcher or Broodlord Lashlayer (the room's mobs per the cmangos BWL data; devices re-arm after 30-120 s while Broodlord lives). Untested in game.
- BWL Suppression Room: 10 minute respawn bars for each Death Talon Hatcher and Blackwing Taskmaster you kill (cleared when Broodlord Lashlayer dies). Respawn time from CMaNGOS classic-db (600 s), not yet seen in game. Bars now survive leaving combat for modules that set persistBars.
- New trash timers: Ancient Core Hound (MC) random debuff 12-15s then 14-24s; Gurubashi Berserker (ZG) Thunderclap 5s and Intimidating Roar 15s then 25s; Stoneskin Gargoyle (Naxx) Stoneskin 6s. Bars re-sync to every real cast. Untested in game.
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
