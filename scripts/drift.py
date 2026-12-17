"""Compare explicit Homebrew installs and declared packages without syncing."""
from pathlib import Path
import os
import re
import shutil
import subprocess
import sys

root = Path(__file__).resolve().parents[1]
result = subprocess.run(["bash", "scripts/link.sh", "--check"], cwd=root,
                        text=True, capture_output=True)
links = (result.stdout + result.stderr).strip()
print("Portable link changes:\n" + links if links else "Portable links match.")
drift = bool(links or result.returncode)
if shutil.which("brew"):
    env = dict(os.environ, HOMEBREW_NO_AUTO_UPDATE="1", HOMEBREW_NO_ANALYTICS="1")
    definitions = (root / ".brewfile").read_text()
    local = root / ".brewfile.local"
    if local.exists() or local.is_symlink():
        for number, line in enumerate(local.read_text().splitlines(), 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if not re.fullmatch(r'(brew|cask)\s+"[A-Za-z0-9_+@./-]+"', line):
                sys.exit(f"Invalid entry in .brewfile.local:{number}")
            definitions += "\n" + line
    for kind, command in (("brew", ["list", "--formula", "--installed-on-request"]),
                          ("cask", ["list", "--cask"])):
        declared = set(re.findall(r'^' + kind + r'\s+"([^"]+)"', definitions, re.M))
        declared = {name.rsplit("/", 1)[-1] for name in declared}
        installed = set(subprocess.check_output(["brew", *command], text=True, env=env).splitlines())
        extra = sorted(installed - declared)
        if extra:
            drift = True
            print(f"{kind} entries outside .brewfile ({len(extra)}):", ", ".join(extra))
        else:
            print(f"No additional {kind} entries.")
else:
    print("Homebrew unavailable. Skipped package comparison.")
sys.exit(int(drift))
