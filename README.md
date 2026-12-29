# Big Wigs K5

## Self-adjusting timers.

**Boss timers for Kronos V that adjust themselves, every fight.**

Big Wigs K5 is a boss mod for Kronos V on the 1.12.1 and 1.14.2 clients. Kronos V's boss AI behaves differently from original vanilla, so boss timers are wonky and unpredictable and fixed timers don't hold up. Its core feature is timers that actively adjust to the real fight: every bar re-syncs to the boss's actual casts, early or late timers are caught and logged, and the boss timers are tuned for Kronos.

## What K5 adds

Everything on top of BigWigs-Kronos:

- **Self-adjusting timers.** Bars re-sync to every real cast, TimerCheck flags early or late timers and sums them up per raid, TimerLog saves one summary per boss fight: casts, average, shortest and longest gap, and the outliers of every boss spell. Boss timers are tuned for Kronos, and now also from real combat logs.
- **Late joiners get the right time.** Join or reload mid-fight and the boss bars start at the time actually left, not at full length: engaged raid members tell you how long the fight has run.
- **Trash timers.** Ancient Core Hound (MC), Gurubashi Berserker (ZG) and Stoneskin Gargoyle (Naxx), plus Blackwing Lair Suppression Room Hatcher and Taskmaster 10 minute respawn bars and a whisper to your rogues when a Suppression Device is armed.
- **Bars outside raids.** Portal, battleground, world buff, PvP and queue-pop bars now show solo and in a party, not only in raids.
- **One folder, two clients.** 1.12.1 and 1.14.2 from a single `Bigwigs-k5` folder with two TOC files.
- **New options window.** A sleek standalone window (minimap click or `/bw`) replaces the dropdown menu, with config mode: all bars visible, scale per anchor and globally.
- **Better bars.** WeakAuras-style bars with smooth emphasize, warning sign, messages at the screen edge, Proximity panel with Frost Blast merged in.
- **Raid target bar.** Optional: the raid icons in use and how many raiders target each mob. Left-click targets it, right-click sets the mark. For the raid leader and assistants it shows the boss with adds or the trash pack you are at, with a Mark button that puts icons on those mobs. Can also mark enemies under your mouse.
- **PvP and world timers.** Battleground timers (WSG flags and power-ups, AV capture, AB end, queue pop), world buff timers and a PvP bars section.
- **timerlog.py.** An offline tool (in `tools/`) that turns your WoWCombatLog into per-boss cast and interval stats, so timers can be corrected from real fights. Just drop a log in a GitHub issue to submit data.

## Why timers must adjust

Real logs of Molten Core and Blackwing Lair on Kronos V show that boss timing is not one thing. It falls into three groups, with no slow drift: the spread within a single pull is about the same as across all nights.

| Group | Spread | Examples |
|---|---|---|
| **Strict** | within ~1 s | Majordomo Blast Wave (10.0 s), Sulfuron Inspire (10.0 s), Magmadar Lava Bomb (12.0 s) and Frenzy (15.0 s), Lucifron Doom (20.2 s), Ragnaros Wrath (25.0 s), Gehennas Rain of Fire (8.5 to 10 s) |
| **Loose** | a fixed minimum plus 2 to 5 s | Magmadar Panic 30.5 to 35 s, Shazzrah Counterspell 15 to 20 s, Garr Antimagic Pulse 15 to 19 s, Lucifron curse 20 to 23.5 s |
| **Wonky** | 8 to 20 s wide, even within one pull | Onyxia Flame Breath 11 to 19 s, Wing Buffet 17 to 28 s, Bellowing Roar 13 to 34 s; Geddon Living Bomb 11.5 to 23.5 s, Inferno 21.5 to 32.5 s, Ignite Mana 25.5 to 33 s |

A fixed number is often several seconds off on the wonky ones. That is why every bar re-syncs to the real cast, and why off-timers are flagged and logged.

## How it works

- **Every timer restarts from the real cast.** Each time the boss actually casts an ability, its bar starts over from that moment. A timer that drifts never piles up: it is back in line at the next cast. When your own client sees the cast, that cast governs the bar. When it does not, the bar follows the syncs of two or more raid members who saw it together; one stray sync never moves a bar.
- **Off-timers are caught automatically.** When a bar that counts down to a boss's next cast starts again during a fight, Big Wigs K5 compares the real time since the last cast with the length the bar expected. If it is 2 seconds (the default threshold) or more early or late, the new bar turns orange, so you see at a glance that this timer just ran off. A sound can play as well.
- **Window timers.** Abilities without a fixed timer get an interval bar: it runs to the earliest moment and then fades out over the window in which the cast can come. A cast anywhere inside that window counts as on time.
- **One summary line per bar per raid.** Boss, bar, expected time, how many casts were on time, early or late and the worst ones are saved (last 200 lines) and shown on the **Timer deviations** page of the options window. This is the record used to correct the default timers.
- **Quiet during play.** The deviation numbers stay out of your chat and screen. Turn on Debug mode on the Timer deviations page if you want to see them live.
- **Boss timer logger.** Every boss attempt records the time of each hostile cast and aura since the pull (the last 50 attempts), so timers can be checked and corrected from real fights. On 1.14.2 this uses the combat log with spell IDs, on 1.12.1 the combat text.

All of it is adjustable on the Timer deviations page: on or off, the threshold (0.5 to 15 seconds), only report late timers, sound and sound choice, recolor and the color.

## One addon, two clients

One addon folder that runs on two clients:

| Client | TOC file | Interface |
|---|---|---|
| 1.12.1 (vanilla) | `Bigwigs-k5.toc` | 11200 |
| 1.14.2 (Classic Era, via JimsProxy) | `Bigwigs-k5-Classic.toc` | 11402 |

Both TOC files load the same Lua files. The code is kept within Lua 5.0 limits so the 1.12.1 client can run it.

This is a port of [BigWigs-Kronos](https://github.com/madScripting/BigWigs-Kronos) by Relar.

## Install

1. Download `Bigwigs-k5.zip` from the [latest release](../../releases/latest).
2. Unzip it into `Interface\AddOns\` of your client, so you get `Interface\AddOns\Bigwigs-k5\`.
3. The folder name must stay `Bigwigs-k5` (textures and sounds are loaded from that path).

## Use

- `/bw` opens the options window.
- `/bw <command>` still works in chat.

Settings are saved under their own names (`BigWigsK5DB` and others), separate from the original BigWigs.

## Optional: exact targeting (1.14.2 only)

Click a raid icon and get that exact mob, even in combat and among mobs with the same name.

**Playing on 1.12.1? Skip this.** Clicking the raid target bar already works in combat there.

On 1.14.2, Big Wigs K5 works without it too. Exact targeting needs the [proxy patch](proxy-patch), a small Windows installer that adds a patched jimsproxy 5.2.6-beta.1 to your game. Enemy Frames uses the same patch, but you don't need Enemy Frames to use it.

| On 1.14.2 | With the patch | Without the patch |
|---|---|---|
| **Raid target bar** | A left-click targets the exact mob with that icon, in and out of combat. | In combat, a left-click targets the nearest mob with that name. Out of combat, it targets the exact mob only if a group member has it targeted. |
| **Mark boss adds and trash automatically** and the **Mark** button (the enemy selector) | Also marks mobs nobody targets, if they have a nameplate or show up in the combat log. | Marks mobs that you or a raid member target, or that are under your mouse. |

**Install**
1. You need jimsproxy 5.2.6-beta.1. If yours is older, update it in the launcher first.
2. Download [jimsproxypatch_BossSlots-5.2.6-beta.1.zip](../../raw/main/proxy-patch/jimsproxypatch_BossSlots-5.2.6-beta.1.zip) and unzip it. It is not part of `Bigwigs-k5.zip`.
3. Close the game, the launcher and the proxy.
4. Run `jimsproxypatch_BossSlots.exe` and click OK.
5. If you use the launcher, open its proxy list. "jimsproxypatch_BossSlots" is a new entry next to your other proxies, and it must be the selected one. The installer selects it for you.

**Update from an older patch:** do the same steps. The installer finds the older patch, also under its old name "Enemy Frames Proxy Patch", and asks to update it. Click OK once and the new patch replaces it.

**Check:** type `/bw` in the game and open Raid marks. It says "Exact targeting: active" in green. If it says "not active", select "jimsproxypatch_BossSlots" in the launcher and restart the game.

**Turn off:** select another proxy in the launcher.

**Remove:** close the game, the launcher and the proxy, run `jimsproxypatch_BossSlots.exe` again and click OK. Your original proxy is put back.

**After a jimsproxy update:** the launcher keeps the patched proxy, and it stays on 5.2.6-beta.1. If there is a newer patch, run it once to update. To play on the newer jimsproxy without a patch, select that one instead; exact targeting is then off.

jimsproxy is made by Jimothy and based on HermesProxy. This is an unofficial patched version. The license (GPL v3) and source changes are in the [proxy-patch](proxy-patch) folder.

## Threat panel

Plugins > Threat shows every group member's threat on your target and warns before you pull aggro.

- Big Wigs counts your own threat on both clients with the same rules and sends it to the group. Every panel shows the number that player sent, so the 1.12.1 and the 1.14.2 client show the same list.
- It speaks the language of KLH Threat Meter: KTM and KTMClassic users see your number, and you see theirs. If you run KTM yourself on 1.12.1, KTM keeps sending and Big Wigs only listens.
- A player without a threat meter is shown from the JimsProxy threat engine or from the combat text. One Big Wigs player per mob sends those numbers, so these rows are the same for everyone too.
- The top bar shows the mob name and a signal icon: 5 bars is synced (no estimates on the panel), 3 bars is mixed, 1 bar is estimated (estimates only).
- The panel stays on screen while you are in a party or raid. Right-click it to open its options.
- The threat log (off by default) saves every raid boss fight: who had aggro, who took it and when, every target switch, threat resets and big jumps. It is in `SavedVariables\Bigwigs-k5.lua` under `BigWigsK5ThreatLogDB`, after a reload or logout.
- Your number survives a reload, and after a game crash the group gives it back.
- It is light: at most one number per 2 seconds (1 second for tanks and for fast changes), nothing outside combat.

"Mob now on X" follows the mob's real target. The pre-pull warning measures against the server's pull line (110% melee, 130% ranged).

## Credits

### Port to 1.12.1 + 1.14.2
- **L** ([Smopraq](https://github.com/Smopraq)): Big Wigs K5, the two-client port of BigWigs-Kronos.

### BigWigs-Kronos (the base of this port)
Credits as written in the BigWigs-Kronos README and TOC:
- Original adjustments by [LYQ](https://github.com/MOUZU) and [Dorann](https://github.com/xorann/BigWigs).
- Adjustments for Elysium by **Hosq**.
- Adjustments for Kronos by **Vnm**, with special thanks to **Masil**.
- Adjustments for Kronos 3 and 4 by [Relar](https://github.com/madScripting) ([BigWigs-Kronos](https://github.com/madScripting/BigWigs-Kronos)).
- TOC author line: "Relar, Bethy & Others".

### KLH Threat Meter
- Rules and values of the threat count: KLH Threat Meter 17.35 by **Kenco**, edited by **Sulfuras**.

### Embedded libraries
Authors as written in each library's header:

| Library | Author |
|---|---|
| AceLibrary, AceAddon-2.0, AceConsole-2.0, AceDB-2.0, AceDebug-2.0, AceEvent-2.0, AceHook-2.1, AceLocale-2.2, AceModuleCore-2.0, AceOO-2.0 | The Ace Development Team ([wowace.com](http://www.wowace.com/)); Ace2 was inspired by Ace 1.x by Turan |
| Babble-Boss-2.2, Babble-Spell-2.2, Babble-Zone-2.2, Deformat-2.0, Dewdrop-2.0, Tablet-2.0, FuBarPlugin-2.0 | ckknight (Cameron Kenneth Knight) |
| CandyBar-2.0 | Ammo |
| CandyBar-2.1 | Ammo, improved by Dorann |
| Compost-2.0, Gratuity-2.0, PaintChips-2.0, SpecialEvents-Aura-2.0 | Tekkub Stoutwrithe |
| RosterLib-2.0 | Maia |
| SpellCache-1.0, SpellStatus-1.0 | Nightdew |
| Surface-1.0 | Haste/Otravi |

Thanks to everyone above. If your name is missing or wrong, please open an issue.
