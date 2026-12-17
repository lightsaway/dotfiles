"""Manage just one recognizable entry in the current user's crontab."""
import os
import subprocess
import sys

args = sys.argv[1:]
if args not in ([], ["--apply"], ["--remove"], ["--remove", "--apply"]):
    raise SystemExit("schedule [--remove] [--apply]")
marker = "# managed-by-dotfiles-health"
shell = os.environ.get("SHELL", "/bin/sh")
if not shell.startswith("/") or any(c not in "/-_.abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789" for c in shell):
    raise SystemExit("Expected a plain absolute shell path")
entry = f"""0 10 * * 1 {shell} -lc '"$HOME/.local/bin/dotfiles" health --quiet' {marker}"""
if "--apply" not in args:
    print("Remove" if "--remove" in args else "Install", entry)
    print("Preview only. Add --apply to change your crontab.")
    raise SystemExit()
env = dict(os.environ, LC_ALL="C")
old = subprocess.run(["crontab", "-l"], capture_output=True, text=True, env=env)
if old.returncode and not (old.returncode == 1 and "no crontab for" in old.stderr and not old.stdout):
    raise SystemExit(old.stderr or "Cannot read current crontab")
lines = [line for line in old.stdout.splitlines() if not line.endswith(marker)]
if "--remove" not in args:
    lines.append(entry)
new = "".join(line + "\n" for line in lines)
if new != old.stdout:
    subprocess.run(["crontab", "-"], input=new, text=True, check=True, env=env)
