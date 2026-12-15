#!/usr/bin/env python3
"""Fail if code uses a locale / Babble key that has no enUS entry (AceLocale and Babble raise
'Translation "x" does not exist' at runtime). Checks L["key"] against the file's own enUS block,
and Babble-Spell / Babble-Zone / Babble-Boss lookups through any local alias or inline AceLibrary call."""
import re, glob, sys

def babble(p):
    b = open(p, encoding='utf8', errors='ignore').read()
    i = b.find('"enUS"'); j = b.find('RegisterTranslations("', i + 10)
    return set(re.findall(r'\["([^"]+)"\]\s*=', b[i:j if j > 0 else None]))

T = {k: babble('Libs/Babble-%s-2.2/Babble-%s-2.2.lua' % (k, k)) for k in ('Boss', 'Spell', 'Zone')}

def code(s):
    s = re.sub(r'--\[\[.*?\]\]', '', s, flags=re.S)
    return '\n'.join(l for l in s.split('\n') if not l.lstrip().startswith('--'))

bad = 0
def err(f, msg):
    global bad
    print("%s: %s" % (f, msg)); bad += 1

for f in sorted(glob.glob('**/*.lua', recursive=True)):
    if f.startswith('Libs/'):
        continue
    s = code(open(f, encoding='utf8', errors='ignore').read())
    m = re.search(r'RegisterTranslations\("enUS".*?(?=RegisterTranslations\("|\Z)', s, re.S)
    if m:
        defs = set(re.findall(r'\["([^"]+)"\]\s*=', m.group(0))) | set(re.findall(r'^\s*(\w+)\s*=', m.group(0), re.M))
        for k in sorted(set(re.findall(r'\bL\["([^"]+)"\]', s)) - defs):
            err(f, 'locale key %r has no enUS entry' % k)
    alias = dict((v, k) for v, k in re.findall(r'(\w+)\s*=\s*AceLibrary\("Babble-(Boss|Spell|Zone)-2\.2"\)', s))
    for k, n in re.findall(r'AceLibrary\("Babble-(Boss|Spell|Zone)-2\.2"\)\["([^"]+)"\]', s):
        if n not in T[k]: err(f, 'Babble-%s has no entry for %r' % (k, n))
    for v, k in alias.items():
        for n in re.findall(r'\b' + v + r'\["([^"]+)"\]', s):
            if n not in T[k]: err(f, 'Babble-%s has no entry for %r' % (k, n))
sys.exit(1 if bad else 0)
