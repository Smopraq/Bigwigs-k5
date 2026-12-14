#!/bin/sh
# Real Lua 5.0 syntax check: builds Lua 5.0 (lua/lua mirror, tag v5.0) and
# loadfile()s every .lua file. Fails on any error. Usage: scripts/lua50-check.sh [dir]
set -eu
ROOT=$(cd "${1:-$(dirname "$0")/..}" && pwd)
W=${LUA50_DIR:-${TMPDIR:-/tmp}/lua50}
if [ ! -x "$W/lua" ]; then
  rm -rf "$W"; mkdir -p "$W"
  git clone -q --depth 1 --branch v5.0 https://github.com/lua/lua.git "$W/src"
  (cd "$W/src" && gcc -O1 -w -o "$W/lua" $(ls *.c | grep -v -e ltests -e linit) -lm)
fi
cat > "$W/check.lua" <<'LUA'
local bad = 0
for f in io.lines() do
  local fn, err = loadfile(f)
  if not fn then print("FAIL " .. err); bad = bad + 1 end
end
if bad > 0 then print(bad .. " file(s) failed Lua 5.0 parse"); os.exit(1) end
LUA
# self-test: Lua 5.0 must reject '#t' and accept getn
T=$(mktemp -d); printf 'local t={}\nx=#t\n' > "$T/neg.lua"
if echo "$T/neg.lua" | "$W/lua" "$W/check.lua" >/dev/null; then
  echo "SELF-TEST FAILED: '#t' was accepted; checker is not real Lua 5.0"; exit 1
fi
rm -rf "$T"; echo "self-test ok (#t rejected)"
cd "$ROOT"
find . -name '*.lua' -not -path './.git/*' | sort > "$W/files.txt"
echo "checking $(wc -l < "$W/files.txt") files"
"$W/lua" "$W/check.lua" < "$W/files.txt"
echo "Lua 5.0 check passed"
