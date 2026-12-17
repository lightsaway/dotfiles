#!/usr/bin/env bash
# Exercise the Mac profile on any host using a private preference database.
set -euo pipefail
cd -P "$(dirname "${BASH_SOURCE[0]}")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_STATE_HOME="$tmp/state" DB="$tmp/db"
mkdir "$DB"
cat > "$tmp/defaults" <<'STUB'
#!/bin/sh
file="$DB/$2.$3"
case "$1" in
  read) cat "$file" ;;
  write) echo "$5" > "$file" ;;
  delete) rm "$file" ;;
  *) exit 1 ;;
esac
STUB
printf '#!/bin/sh\necho Darwin\n' > "$tmp/uname"
chmod +x "$tmp/defaults" "$tmp/uname"
export PATH="$tmp:$PATH"
[[ $(command -v defaults) == "$tmp/defaults" ]]
echo genie > "$DB/com.apple.dock.mineffect"
echo 1 > "$DB/com.apple.dock.launchanim"
cp -R "$DB" "$tmp/before"
bash mac/performance.sh apply >/dev/null
bash mac/performance.sh apply >/dev/null
grep -qx scale "$DB/com.apple.dock.mineffect"
grep -qx false "$DB/com.apple.dock.launchanim"
bash mac/performance.sh restore >/dev/null
diff -r "$tmp/before" "$DB"
echo 'Mock macOS preference rollback passed'
