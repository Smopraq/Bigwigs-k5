# Tools

Not part of the addon. Leave this folder out of the addon zip.

## timerlog.py

Reads your combat logs on your own PC and shows how boss timers really behave:
time from pull to first cast, and the intervals between casts (count, average,
min, max, spread). Use it to tune Big Wigs K5's default timers.

Reads both log types and detects them on its own:

- 1.12.1 text log (`/combatlog`, `Logs\WoWCombatLog.txt`)
- 1.14.2 advanced combat log (`SPELL_CAST_START`, `SPELL_CAST_SUCCESS`, ... with spell IDs)

Needs Python 3.7 or newer, nothing else.

```
python timerlog.py WoWCombatLog.txt
python timerlog.py "F:\logs"                 # every .txt/.log in a folder
python timerlog.py WoWCombatLog.txt --only onyxia --pulls
python timerlog.py WoWCombatLog.txt --csv casts.csv
```

| Option | What it does |
| --- | --- |
| `--raw` | Prints only a raw, column-aligned table: `Type` (ability number, legend printed below) \| `Obs` (pull number) \| `Time` (seconds since pull), one row per cast. |
| `--raw-csv FILE` | The same raw table as CSV (type, obs, time, plus ability and encounter names). |
| `--csv FILE` | Also writes every cast as a row (pull, boss, ability, time since pull, interval). |
| `--pulls` | Prints each pull with its cast times, and whether it was a kill. |
| `--only NAME` | Only that boss (part of the name is enough). |
| `--gap SEC` | Seconds of no boss activity that end a pull. Default 30. |
| `--merge SEC` | Hits of one ability within this window count as one cast. Default 2.5. |
| `--boss NAME` | Adds a boss the built-in vanilla raid list misses. |
| `--all-npcs` | 1.14 logs: count every creature, trash included. |
| `--no-debuffs` | 1.12 logs: skip "afflicted by" lines, which have no caster in 1.12. |

Notes:

- A pull starts at the first line that names a boss (or at `ENCOUNTER_START` in 1.14 logs) and ends when every boss in it dies, at `ENCOUNTER_END`, or after `--gap` seconds without a boss line. Trash and raid events never keep a pull open, so a full clear splits into one pull per boss.
- The same pull found in several files (copied or split logs) is counted once.
- 1.12 abilities show by name, 1.14 abilities by name and spell ID.
- 1.12 debuffs have no caster in the log, so they appear as `(debuff): Name`, unless the boss's own cast of that name is already logged.

## Send logs

Your combat logs tune the timers for everyone. No tools, no forms:

1. Find `WoWCombatLog.txt` in your `Logs` folder (turn on logging with `/combatlog` before the pull).
2. Open a [new log issue](https://github.com/Smopraq/Bigwigs-k5/issues/new?template=timer-data.md) and drag the file in. Too big? Zip it first.

That's it. Logs contain player names, so only send what you're fine sharing.
