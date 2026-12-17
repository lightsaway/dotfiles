"""Catch slow warm starts without reading local plugins, credentials or history."""
import os
from pathlib import Path
import shutil
import statistics
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
budget = float(os.environ.get("STARTUP_LIMIT_MS", 350))
with tempfile.TemporaryDirectory() as tmp:
    home = Path(tmp)
    # Copy just the managed loaders, excluding the ignored local Oh My Zsh clone.
    dot = home / ".dotfiles"
    shutil.copytree(root / "shell", dot / "shell")
    for name in (".profile", ".bashrc", ".zshrc"):
        shutil.copy(root / name, home)
    for name, flag in (("bash", "--norc"), ("zsh", "-f")):
        shell = shutil.which(name)
        if not shell:
            raise SystemExit(f"Install {name} for startup tests")
        env = dict(HOME=tmp, SHELL=shell, PATH="/usr/bin:/bin", TERM="dumb",
                   HOMEBREW_PREFIX="/nonexistent", LC_ALL="C")
        cmd = [shell, flag, "-ic", f'source "$HOME/.{name}rc" && alias gs']
        samples = []
        for _ in range(8):
            start = time.monotonic()
            result = subprocess.run(cmd, cwd=tmp, env=env, capture_output=True,
                                    stdin=subprocess.DEVNULL, timeout=10)
            if result.returncode:
                raise SystemExit(result.stderr.decode())
            samples.append(1000 * (time.monotonic() - start))
        median = statistics.median(samples[2:])
        print(f"{name} isolated warm startup {median:.1f} ms (limit {budget:g} ms)")
        if median > budget:
            raise SystemExit(f"{name} exceeded its startup budget")
