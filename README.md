# Big Wigs K5

## Self-adjusting timers.

**Boss timers for Kronos V that adjust themselves, every fight.**

Big Wigs K5 is a boss mod for Kronos V on the 1.12.1 and 1.14.2 clients. Kronos V's boss AI behaves differently from original vanilla, so boss timers are wonky and unpredictable and fixed timers don't hold up. Its core feature is timers that actively adjust to the real fight: every bar re-syncs to the boss's actual casts, early or late timers are caught and logged, and the boss timers are tuned for Kronos.

## What K5 adds

Everything on top of BigWigs-Kronos:

- **Self-adjusting timers.** Bars re-sync to every real cast, TimerCheck flags and logs early or late timers, TimerLog records every cast per attempt. Boss timers are tuned for Kronos, and now also from real combat logs.
- **Late joiners get the right time.** Join or reload mid-fight and the boss bars start at the time actually left, not at full length: engaged raid members tell you how long the fight has run.
- **Trash timers.** Ancient Core Hound (MC), Gurubashi Berserker (ZG) and Stoneskin Gargoyle (Naxx), plus Blackwing Lair Suppression Room Hatcher and Taskmaster 10 minute respawn bars and a whisper to your rogues when a Suppression Device is armed.
- **Bars outside raids.** Portal, battleground, world buff, PvP and queue-pop bars now show solo and in a party, not only in raids.
- **One folder, two clients.** 1.12.1 and 1.14.2 from a single `Bigwigs-k5` folder with two TOC files.
- **New options window.** A sleek standalone window (minimap click or `/bw`) replaces the dropdown menu, with config mode: all bars visible, scale per anchor and globally.
- **Better bars.** WeakAuras-style bars with smooth emphasize, warning sign, messages at the screen edge, Proximity panel with Frost Blast merged in.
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

- **Every timer restarts from the real cast.** Each time the boss actually casts an ability, its bar starts over from that moment. A timer that drifts never piles up: it is back in line at the next cast.
- **Off-timers are caught automatically.** When a bar starts again during a fight, Big Wigs K5 compares the real time since the last cast with the length the bar expected. If it is 2 seconds (the default threshold) or more early or late, the new bar turns orange, so you see at a glance that this timer just ran off. A sound can play as well.
- **Window timers.** Abilities without a fixed timer get an interval bar: it runs to the earliest moment and then fades out over the window in which the cast can come. A cast anywhere inside that window counts as on time.
- **Every deviation is logged.** Boss, bar, expected time, real time and the difference are saved (last 200) and shown on the **Timer deviations** page of the options window. This is the record used to correct the default timers.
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

## Threat panel

Raid tools > Threat meter shows every group member's threat on your target and warns before you pull aggro. Per player it uses, in this order: the number from their own KLH Threat Meter (KLHTM, works on both clients), the 1.14 threat engine, and last a labelled estimate from combat text. Your own number is read live: from your own KLH Threat Meter on 1.12, from the engine on 1.14. The panel names the sources in use. "Mob now on X" follows the mob's real target; the pre-pull warning measures against the server's pull line (110% melee, 130% ranged).

On 1.14.2 the engine needs `ThreatEngine=true` in `HermesProxy.config` of JimsProxy. Without it, K5 relies on KLHTM numbers and the estimate. Numbers between KLHTM updates are a trend only.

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
