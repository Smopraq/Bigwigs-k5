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
| `--csv FILE` | Also writes every cast as a row (pull, boss, ability, time since pull, interval). |
| `--pulls` | Prints each pull with its cast times, and whether it was a kill. |
| `--only NAME` | Only that boss (part of the name is enough). |
| `--gap SEC` | Seconds of no boss activity that end a pull. Default 30. |
| `--merge SEC` | Hits of one ability within this window count as one cast. Default 2.5. |
| `--boss NAME` | Adds a boss the built-in vanilla raid list misses. |
| `--all-npcs` | 1.14 logs: count every creature, trash included. |
| `--no-debuffs` | 1.12 logs: skip "afflicted by" lines, which have no caster in 1.12. |

Notes:

- A pull starts at the first line that names a boss and ends after `--gap` seconds of quiet.
- 1.12 abilities show by name, 1.14 abilities by name and spell ID.
- 1.12 debuffs have no caster in the log, so they appear as `(debuff): Name`, unless the boss's own cast of that name is already logged.

## Submit your timer data

Your logs help tune the timers for everyone. Sharing takes two minutes:

1. Run the tool with a CSV file:
   ```
   python timerlog.py WoWCombatLog.txt --csv casts.csv
   ```
2. Open a [Timer data issue](https://github.com/Smopraq/Bigwigs-k5/issues/new?template=timer-data.md).
3. Drag `casts.csv` into it, and paste the table the tool printed if you like.
4. Fill in your client (1.12.1 or 1.14.2), raid and boss, the date, and whether it was a kill or a wipe.

Please don't post personal info. Raw combat logs contain player names, so share the CSV, not the log itself.

Thanks for helping!
