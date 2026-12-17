setup() {
  cd "$BATS_TEST_DIRNAME/.."
  export HOME="$BATS_TEST_TMPDIR/Music home"
  export PATH="$BATS_TEST_TMPDIR:$PATH"
  cat > "$BATS_TEST_TMPDIR/lipo" <<'STUB'
#!/bin/sh
case "$2" in
  *Native*) echo 'arm64 x86_64' ;;
  *Broken*) exit 1 ;;
  *) echo x86_64 ;;
esac
STUB
  chmod +x "$BATS_TEST_TMPDIR/lipo"
  python3 - <<'PY'
import gzip, plistlib, sqlite3
from pathlib import Path
home = Path.home()
root = home / "Library/Audio/Plug-Ins/VST3/Test"
db = home / "Library/Application Support/Ableton/Live Database/Live-plugins-1.db"
db.parent.mkdir(parents=True)
conn = sqlite3.connect(db)
conn.executescript("CREATE TABLE plugin_modules(module_id, path); CREATE TABLE plugins(module_id, dev_identifier);")
for i, name in enumerate(["Native.vst3", "Gullfoss.vst3", "Legacy.vst"]):
    path = root / name
    (path / "Contents/MacOS").mkdir(parents=True)
    (path / "Contents/Info.plist").write_bytes(plistlib.dumps({"CFBundleExecutable": name, "CFBundleVersion": "1.0"}))
    conn.execute("INSERT INTO plugin_modules VALUES (?,?)", (i, str(path)))
conn.execute("INSERT INTO plugins VALUES (1,'device:vst3:audiofx:ffffffff-0000-0002-0000-000300000004')")
conn.execute("INSERT INTO plugins VALUES (2,'device:vst:instr:4294967295?n=Legacy')")
conn.commit()
sets = home / "Project folder"
(sets/"Backup").mkdir(parents=True)
vst = '<VstPluginInfo><UniqueId Value="-1"/></VstPluginInfo>'
vst3 = '<Vst3PluginInfo><Uid>' + ''.join(f'<Fields.{i} Value="{v}"/>' for i,v in enumerate([-1,2,3,4])) + '</Uid></Vst3PluginInfo>'
data = gzip.compress(f'<Ableton>{vst}{vst}{vst3}</Ableton>'.encode())
(sets/"test.als").write_bytes(data)
(sets/"copy.als").write_bytes(data)
(sets/"Backup/old.als").write_bytes(b'invalid')
(sets/"other.als").write_text('<Ableton><VstPluginInfo><UniqueId Value="8"/></VstPluginInfo></Ableton>')
PY
}

@test "vst-audit separates native binaries and handles unknown vendors" {
  run python3 scripts/vst_audit.py --root "$HOME/Library/Audio/Plug-Ins/VST3"
  [ "$status" -eq 0 ]
  [[ "$output" == *"2 Intel only"*"1 Universal"*"Gullfoss.vst3"*"Legacy.vst"*"Check vendor"* ]]
  [[ "$output" != *"Native.vst3"* ]]
}

@test "vst-projects counts each set once by VST2 and VST3 IDs" {
  run make vst-projects VST_ROOT="$HOME/Library/Audio/Plug-Ins/VST3" PROJECTS="$HOME/Project folder"
  [ "$status" -eq 0 ]
  [[ "$output" == *"Distinct sets: 2"*"Sets with Intel-only VSTs: 1"*"Sets with unmatched IDs: 1"* ]]
  [[ "$output" == *"1  Gullfoss.vst3"*"1  Legacy.vst"* ]]
}

@test "an incomplete VST scan warns and exits nonzero" {
  mv "$HOME/Library/Audio/Plug-Ins/VST3/Test/Legacy.vst" "$HOME/Library/Audio/Plug-Ins/VST3/Test/Broken.vst"
  run python3 scripts/vst_audit.py --root "$HOME/Library/Audio/Plug-Ins/VST3"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Skipped:"*"Broken.vst"* ]]
}

@test "vst-projects reports unreadable sets and does not create a missing database" {
  root="$HOME/Library/Audio/Plug-Ins/VST3"
  echo invalid > "$HOME/Project folder/broken.als"
  run make vst-projects VST_ROOT="$root" PROJECTS="$HOME/Project folder" DETAILS=1
  [ "$status" -ne 0 ]
  [[ "$output" == *"broken.als"* && "$output" == *"soundtheory.com"* ]]
  run python3 scripts/vst_audit.py --root "$root" --projects "$HOME/Project folder" --database "$HOME/missing.db"
  [ "$status" -ne 0 ]
  [ ! -e "$HOME/missing.db" ]
}
