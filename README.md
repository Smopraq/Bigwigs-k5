# Big Wigs K5

Boss mods with timer bars for the vanilla 1.12.1 server **KronosV** (Twinstar).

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
