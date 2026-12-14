#!/usr/bin/env python3
"""timerlog.py - boss ability timers from WoW combat logs, for tuning Big Wigs K5.

Reads 1.12.1 text combat logs and 1.14.2 advanced (CSV) combat logs; the format
is detected per line, so mixed folders work. For every boss and ability it reports
the time from pull to first cast and the intervals between casts.

Usage:
  python timerlog.py <log file or folder> [more ...] [options]

Options:
  --csv FILE      also write every cast (one row each) to FILE
  --gap SEC       seconds without boss activity that end a pull (default 30); a pull
                  also ends when its bosses die or at ENCOUNTER_END (1.14)
  --merge SEC     events of one ability closer than this count as one cast (default 2.5)
  --boss NAME     add a boss name (repeatable); the built-in list covers vanilla raids
  --only NAME     report only this boss (repeatable, case-insensitive substring)
  --all-npcs      1.14 logs: treat every creature as a boss (noisy: includes trash)
  --no-debuffs    1.12 logs: skip "X is afflicted by Y" lines (no source in 1.12 text)
  --raw           print only a raw table: Type (ability number, legend below) | Obs (pull) | Time (s since pull)
  --raw-csv FILE  same raw table as CSV (type,obs,time,ability,encounter)
  --pulls         also print every pull with its cast times
Standard library only. Python 3.7+.
"""
import argparse, csv, io, os, re, statistics, sys
from datetime import datetime

BOSSES = """Lucifron|Magmadar|Gehennas|Garr|Shazzrah|Baron Geddon|Golemagg the Incinerator|
Sulfuron Harbinger|Majordomo Executus|Ragnaros|Onyxia|Razorgore the Untamed|Vaelastrasz the Corrupt|
Broodlord Lashlayer|Firemaw|Ebonroc|Flamegor|Chromaggus|Nefarian|Lord Victor Nefarius|
High Priestess Jeklik|High Priest Venoxis|High Priestess Mar'li|High Priest Thekal|High Priestess Arlokk|
Hakkar|Bloodlord Mandokir|Jin'do the Hexxer|Gahz'ranka|Gri'lek|Hazza'rah|Renataki|Wushoolay|
Kurinnaxx|General Rajaxx|Moam|Buru the Gorger|Ayamiss the Hunter|Ossirian the Unscarred|
The Prophet Skeram|Battleguard Sartura|Fankriss the Unyielding|Princess Huhuran|Viscidus|Princess Yauj|
Lord Kri|Vem|Emperor Vek'lor|Emperor Vek'nilash|Ouro|C'Thun|Eye of C'Thun|
Anub'Rekhan|Grand Widow Faerlina|Maexxna|Noth the Plaguebringer|Heigan the Unclean|Loatheb|
Instructor Razuvious|Gothik the Harvester|Thane Korth'azz|Lady Blaumeux|Highlord Mograine|Sir Zeliek|
Patchwerk|Grobbulus|Gluth|Thaddius|Stalagg|Feugen|Sapphiron|Kel'Thuzad|
Azuregos|Lord Kazzak|Emeriss|Lethon|Taerar|Ysondre"""

# "12/8 21:04:11.123  text"  or  "12/8/2026 21:04:11.123  text"
TS = re.compile(r"^(\d{1,2})/(\d{1,2})(?:/(\d{2,4}))? (\d{1,2}):(\d{2}):(\d{2})(?:\.(\d{1,3}))?\s+(.*)$")

# 1.12 text lines: (regex, kind). Groups: src, ability
T112 = [
    (re.compile(r"^(.+?) begins to (?:cast|perform) (.+?)\.$"), "start"),
    (re.compile(r"^(.+?) (?:casts|performs) (.+?)(?: on .+)?\.$"), "cast"),
    (re.compile(r"^(.+?) gains (?!\d)(.+?)(?: \(\d+\))?\.$"), "gain"),
    (re.compile(r"^(.+?)'s (.+?) (?:hits|crits|was |is |missed|misses|fails|failed|causes|drains|heals)"), "hit"),
    (re.compile(r"^.+? (?:resists|absorbs|parries|dodges|blocks|reflects|immune to) (.+?)'s (.+?)\.$"), "hit"),
]
AFFLICT = re.compile(r"^(?:.+? is|You are) afflicted by (.+?)(?: \(\d+\))?\.$")
DEATH112 = [re.compile(r"^(.+?) dies\.$"), re.compile(r"^(.+?) is slain by .+?\.$"),
            re.compile(r"^You have slain (.+?)!$")]

CLEU_CASTS = {"SPELL_CAST_START": "start", "SPELL_CAST_SUCCESS": "cast", "SPELL_SUMMON": "cast",
              "SPELL_AURA_APPLIED": "aura", "SPELL_DAMAGE": "hit", "SPELL_MISSED": "hit",
              "SPELL_PERIODIC_DAMAGE": None, "SPELL_INSTAKILL": "hit", "SPELL_ENERGIZE": None}


class Pull:
    def __init__(self, n, t0, src):
        self.n, self.t0, self.last, self.src = n, t0, t0, src
        self.bosses, self.dead, self.casts = set(), set(), []  # casts: (t, boss, ability, kind)


def parse_args():
    p = argparse.ArgumentParser(description="Boss ability timers from WoW combat logs (1.12 + 1.14).")
    p.add_argument("paths", nargs="+")
    p.add_argument("--csv")
    p.add_argument("--gap", type=float, default=30.0)
    p.add_argument("--merge", type=float, default=2.5)
    p.add_argument("--boss", action="append", default=[])
    p.add_argument("--only", action="append", default=[])
    p.add_argument("--all-npcs", action="store_true")
    p.add_argument("--no-debuffs", action="store_true")
    p.add_argument("--pulls", action="store_true")
    p.add_argument("--raw", action="store_true")
    p.add_argument("--raw-csv", dest="raw_csv")
    return p.parse_args()


def files(paths):
    for p in paths:
        if os.path.isdir(p):
            for f in sorted(os.listdir(p)):
                if f.lower().endswith((".txt", ".log")):
                    yield os.path.join(p, f)
        else:
            yield p


def events(path, bosses, a):
    """Yield (t_seconds, kind, src, ability, involved_bosses, dead_boss)."""
    year = 2000
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            m = TS.match(line.rstrip("\r\n"))
            if not m:
                continue
            mo, d, y, hh, mi, ss, ms, body = m.groups()
            yy = int(y) + (2000 if y and len(y) == 2 else 0) if y else year
            try:
                t = datetime(yy, int(mo), int(d), int(hh), int(mi), int(ss)).timestamp() + int((ms or "0").ljust(3, "0")) / 1000
            except ValueError:
                continue
            if re.match(r"^[A-Z_]+,", body):  # 1.14 advanced combat log
                yield from cleu(t, body, bosses, a)
            else:
                yield from text112(t, body, bosses, a)


def cleu(t, body, bosses, a):
    try:
        f = next(csv.reader(io.StringIO(body)))
    except (StopIteration, csv.Error):
        return
    ev = f[0]
    if ev in ("ENCOUNTER_START", "ENCOUNTER_END"):
        # exact pull start/end when the client logs them: (t, marker, encounter name, ...)
        yield t, ev, f[2] if len(f) > 2 else "", None, set(), None
        return
    if ev in ("COMBAT_LOG_VERSION", "ZONE_CHANGE", "MAP_CHANGE") or len(f) < 9:
        return
    sg, sn, dg, dn = f[1], f[2], f[5], f[6]
    isboss = lambda g, n: n in bosses or (a.all_npcs and g.startswith(("Creature-", "Vehicle-")))
    inv = {n for g, n in ((sg, sn), (dg, dn)) if isboss(g, n)}
    if ev == "UNIT_DIED" and dn in inv:
        yield t, None, None, None, inv, dn
        return
    kind = CLEU_CASTS.get(ev)
    ability = None
    if kind and sn in inv and len(f) >= 11:
        ability = "%s [%s]" % (f[10], f[9])
    yield t, kind if ability else None, sn if ability else None, ability, inv, None


def text112(t, body, bosses, a):
    inv = {b for b in bosses if b in body}
    if not inv:
        return
    for rx in DEATH112:
        m = rx.match(body)
        if m and m.group(1) in bosses:
            yield t, None, None, None, inv, m.group(1)
            return
    for rx, kind in T112:
        m = rx.match(body)
        if m and m.group(1) in bosses:
            yield t, kind, m.group(1), m.group(2), inv, None
            return
    yield t, None, None, None, inv, None


def build_pulls(args, bosses):
    """Split events into per-boss pulls.

    A pull starts at the first event that involves a boss and ends when every boss in
    it has died, when ENCOUNTER_END is logged, or after --gap seconds without any
    boss event. Events that involve no boss (trash, buffs, the rest of the raid) never
    keep a pull alive. Bosses that died stay dead for the file (6 h), so their
    leftover events (auras, pets) cannot start or stretch a pull. Pulls copied into
    several files (same start, same boss) are counted once.
    """
    pulls, seen = [], set()
    for path in files(args.paths):
        cur, dead_at, enc = None, {}, False
        def close():
            nonlocal cur
            if cur is not None:
                key = (round(cur.t0, 1), frozenset(cur.bosses))
                if key in seen or not cur.bosses:
                    pulls.remove(cur)
                else:
                    seen.add(key)
            cur = None
        for t, kind, src, ab, inv, dead in events(path, bosses, args):
            if kind == "ENCOUNTER_START":
                close()
                cur = Pull(len(pulls) + 1, t, os.path.basename(path))
                pulls.append(cur)
                enc = True
                continue
            if kind == "ENCOUNTER_END":
                if cur is not None:
                    cur.last = max(cur.last, t)
                close()
                enc = False
                continue
            for b in [b for b, td in dead_at.items() if t - td > 6 * 3600]:
                del dead_at[b]
            live = {b for b in inv if b not in dead_at}
            if not live and not dead:
                continue
            if cur is not None and not enc and (t - cur.last > args.gap or t < cur.last - 60):
                close()
            if cur is None:
                cur = Pull(len(pulls) + 1, t, os.path.basename(path))
                pulls.append(cur)
            cur.last = max(cur.last, t)
            cur.bosses |= live
            if dead:
                cur.dead.add(dead)
                dead_at[dead] = t
            if ab and src not in dead_at:
                cur.casts.append((t, src, ab, kind))
            if not enc and cur.bosses and cur.bosses <= cur.dead:
                close()
        close()
        # 1.12 debuffs (sourceless) are added in a second pass so they never start a pull
        if not args.no_debuffs:
            add_debuffs(path, pulls, args)
    for i, p in enumerate(pulls, 1):
        p.n = i
    return pulls


def add_debuffs(path, pulls, a):
    mine = [p for p in pulls if p.src == os.path.basename(path)]
    if not mine:
        return
    with open(path, encoding="utf-8", errors="replace") as fh:
        for line in fh:
            m = TS.match(line.rstrip("\r\n"))
            if not m or re.match(r"^[A-Z_]+,", m.group(8)):
                continue
            d = AFFLICT.match(m.group(8))
            if not d:
                continue
            mo, dd, y, hh, mi, ss, ms = m.groups()[:7]
            yy = int(y) + (2000 if y and len(y) == 2 else 0) if y else 2000
            t = datetime(yy, int(mo), int(dd), int(hh), int(mi), int(ss)).timestamp() + int((ms or "0").ljust(3, "0")) / 1000
            for p in mine:
                if p.t0 <= t <= p.last + a.merge * 2:
                    p.casts.append((t, "(debuff)", d.group(1), "aura"))
                    break


def merge(casts, win):
    """Collapse hits/start/success of one ability within `win` seconds into one cast (first time)."""
    out, last = [], {}
    for t, src, ab, kind in sorted(casts):
        k = (src, ab)
        if k in last and t - last[k] < win:
            continue
        last[k] = t
        out.append((t, src, ab, kind))
    return out


def fmt(xs):
    if not xs:
        return "-"
    return "%.1f" % (sum(xs) / len(xs))


def raw_out(a, pulls, rows, stats):
    """Raw cast table: one row per cast, Type = ability number, Obs = pull, Time = s since pull."""
    ids = {k: i for i, k in enumerate(sorted(stats), 1)}
    data = [(ids[(r[2], r[3], r[4])], r[1], float(r[6])) for r in rows]
    data.sort()
    def nm(k):
        return "%s: %s" % (k[1], k[2]) if k[1] != k[0] else k[2]
    if a.raw_csv:
        with open(a.raw_csv, "w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(["type", "obs", "time", "ability", "encounter"])
            for (t, o, tm), r in zip(data, sorted(rows, key=lambda r: (ids[(r[2], r[3], r[4])], r[1], float(r[6])))):
                w.writerow([t, o, "%g" % tm, r[4], r[2]])
        print("Raw CSV written: %s (%d casts)" % (a.raw_csv, len(data)))
    if a.raw:
        tw = max(4, len(str(len(ids))))
        ow = max(3, len(str(max(o for _, o, _ in data))))
        mw = max(4, max(len("%g" % tm) for _, _, tm in data))
        line = "+-%s-+-%s-+-%s-+" % ("-" * tw, "-" * ow, "-" * mw)
        print(line)
        print("| %-*s | %-*s | %-*s |" % (tw, "Type", ow, "Obs", mw, "Time"))
        print(line)
        for t, o, tm in data:
            print("| %*d | %*d | %*s |" % (tw, t, ow, o, mw, "%g" % tm))
        print(line)
        print("\nLegend (Type = ability, Obs = pull number, Time = seconds since pull)")
        for k, i in ids.items():
            print("  %*d  %s  [%s]" % (tw, i, nm(k), k[0]))
    return 0


def main():
    a = parse_args()
    bosses = {b.strip() for b in BOSSES.replace("\n", "").split("|")} | set(a.boss)
    pulls = build_pulls(a, bosses)
    for p in pulls:
        own = {ab for _, src, ab, _ in p.casts if src != "(debuff)"}
        # drop sourceless 1.12 debuffs that only repeat a boss ability already logged
        p.casts = merge([c for c in p.casts if c[1] != "(debuff)" or c[2] not in own], a.merge)
        p.label = " + ".join(sorted(p.bosses))
    want = lambda p: not a.only or any(o.lower() in p.label.lower() for o in a.only)
    pulls = [p for p in pulls if p.casts and want(p)]
    if not pulls:
        print("No boss pulls found. Check the file, or add a name with --boss.")
        return 1

    rows, stats = [], {}
    for p in pulls:
        prev = {}
        for t, src, ab, kind in p.casts:
            since = t - p.t0
            k = (p.label, src, ab)
            iv = since - prev[k] if k in prev else None
            prev[k] = since
            s = stats.setdefault(k, {"first": [], "iv": [], "n": 0, "pulls": set()})
            s["n"] += 1
            if p.n not in s["pulls"]:
                s["pulls"].add(p.n)
                s["first"].append(since)
            if iv is not None:
                s["iv"].append(iv)
            rows.append([p.src, p.n, p.label, src, ab, kind, "%.3f" % since, "" if iv is None else "%.3f" % iv])

    if a.raw or a.raw_csv:
        return raw_out(a, pulls, rows, stats)
    print("%d pull(s)\n" % len(pulls))
    if a.pulls:
        for p in pulls:
            res = "kill" if p.dead else "wipe/reset"
            print("Pull %d  %s  %s  %ds  %s" % (p.n, p.label, datetime.fromtimestamp(p.t0).strftime("%m/%d %H:%M:%S"),
                                              p.last - p.t0, res))
            for t, src, ab, kind in p.casts:
                print("   %7.1f  %-22s %s (%s)" % (t - p.t0, src[:22], ab, kind))
            print()

    cur = None
    hdr = "  %-34s %5s %5s | %-17s | %-29s" % ("ability", "casts", "pulls", "first avg/min/max", "interval n avg min max spread")
    for k in sorted(stats):
        label, src, ab = k
        if label != cur:
            cur = label
            np_ = len([p for p in pulls if p.label == label])
            print("== %s  (%d pull(s))" % (label, np_))
            print(hdr)
        s = stats[k]
        f, iv = s["first"], s["iv"]
        name = ab if src in label.split(" + ") and len(label.split(" + ")) == 1 else "%s: %s" % (src, ab)
        fs = "%s/%.1f/%.1f" % (fmt(f), min(f), max(f))
        ivs = ("%3d %6s %6.1f %6.1f %6.1f" % (len(iv), fmt(iv), min(iv), max(iv), max(iv) - min(iv))) if iv else "  0"
        print("  %-34s %5d %5d | %-17s | %s" % (name[:34], s["n"], len(s["pulls"]), fs, ivs))
    if a.csv:
        with open(a.csv, "w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(["file", "pull", "encounter", "source", "ability", "kind", "t_since_pull", "interval"])
            w.writerows(rows)
        print("\nCSV written: %s (%d casts)" % (a.csv, len(rows)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
