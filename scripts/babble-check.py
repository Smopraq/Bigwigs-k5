#!/usr/bin/env python3
"""Fail if a module uses a Babble-Boss name that has no enUS entry (runtime 'Translation does not exist')."""
import re, glob, sys
b = open('Libs/Babble-Boss-2.2/Babble-Boss-2.2.lua', encoding='utf8', errors='ignore').read()
en = b[b.index('RegisterTranslations("enUS"'):]
j = en.find('RegisterTranslations("', 20)
en = en[:j] if j > 0 else en
keys = set(re.findall(r'\["([^"]+)"\]\s*=\s*true', en))
bad = 0
for f in glob.glob('**/*.lua', recursive=True):
    if f.startswith('Libs/'):
        continue
    s = open(f, encoding='utf8', errors='ignore').read()
    names = re.findall(r'ModuleDeclaration\(\s*"([^"]+)"', s)
    names += re.findall(r'Babble-Boss-2\.2"\)\["([^"]+)"\]', s)
    names += re.findall(r'\bBB\["([^"]+)"\]', s)
    names += re.findall(r'^\s*Setup\(\s*"([^"]+)"', s, re.M)  # BWL Wyrmguards helper
    for n in names:
        if n not in keys:
            print("%s: Babble-Boss has no entry for %r" % (f, n)); bad += 1
sys.exit(1 if bad else 0)
