# Big Wigs K5

**Boss timers built for KronosV (Twinstar), that keep themselves in line with the server.**

Big Wigs K5 shows timer bars for boss abilities, with the timers adjusted for Kronos by the BigWigs-Kronos authors (see Credits).

## Timers that adjust themselves

This is why Big Wigs K5 exists. Boss timers on Kronos don't always match the classic values, so the addon actively adjusts its timers during every fight: it re-syncs each bar to the boss's real casts, catches timers that run early or late, and logs every deviation so the timers keep getting more accurate.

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
