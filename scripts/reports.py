"""Collect workstation checks and keep private, comparable local reports."""
from datetime import datetime, timedelta, timezone
import difflib
import fcntl
import hashlib
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

os.umask(0o077)
state = Path.home() / ".local/state/dotfiles"
latest = state / "health.log"
history = state / "reports"
attention = state / "health.attention"
stamp = "%Y%m%dT%H%M%S.%fZ.log"


def has_legacy_report(files):
    return (latest.is_file() and not latest.is_symlink()
            and (not files or read(latest) != read(files[0])))


def atomic_write(path, text):
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf-8",
                                     delete=False) as tmp:
        tmp.write(text)
    os.replace(tmp.name, path)


def records():
    return sorted((p for p in history.glob("*.log")
                   if re.fullmatch(r"[0-9]{8}T[0-9]{6}\.[0-9]{6}Z\.log", p.name)
                   and not p.is_symlink() and p.is_file()), reverse=True)


def read(path):
    return path.read_text(encoding="utf-8", errors="replace")


def notify():
    message = "Workstation checks need attention. Run dot report."
    if sys.platform == "darwin":
        cmd = ["osascript", "-e", f'display notification "{message}" with title "Dotfiles"']
    elif sys.platform.startswith("linux"):
        cmd = ["notify-send", "Dotfiles", message]
    else:
        return
    try:
        subprocess.run(cmd, timeout=5, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired):
        pass  # Headless shells still have the report and startup warning.


def collect():
    checks = [
        ("Workstation", ["bash", "scripts/doctor.sh"]),
        ("Changes", [sys.executable, "scripts/drift.py"]),
        ("Private backups", [sys.executable, "scripts/private-backup.py", "check"]),
        ("Available updates", ["make", "outdated"]),
    ]
    sections = []
    issues = {}
    for title, cmd in checks:
        try:
            result = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                    text=True, errors="replace", timeout=180)
            body = result.stdout.rstrip()
            failed = result.returncode != 0
        except (OSError, subprocess.TimeoutExpired) as error:
            body, failed = str(error), True
        if failed:
            issues[title] = body
        sections.append(f"=== {title} ===\n{body}")
    summary = "Needs attention — " + ", ".join(issues) if issues else "Healthy"
    return summary + "\n\n" + "\n\n".join(sections) + "\n", issues


def run(quiet):
    history.mkdir(parents=True, mode=0o700, exist_ok=True)
    if history.is_symlink():
        raise SystemExit("Refusing a symlinked report directory")
    with (state / "health.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise SystemExit("A health check is already running.")
        body, issues = collect()
        now = datetime.now(timezone.utc)
        report = f"Generated {now:%Y-%m-%d %H:%M:%S UTC}\n{body}"
        if has_legacy_report(records()):
            previous = datetime.fromtimestamp(latest.stat().st_mtime, timezone.utc)
            atomic_write(history / previous.strftime(stamp), read(latest))
        atomic_write(history / now.strftime(stamp), report)
        atomic_write(latest, report)
        cutoff = (now - timedelta(days=30)).strftime(stamp)
        for path in records():
            if path.name < cutoff:
                path.unlink()
        if issues:
            digest = hashlib.sha256(repr(issues).encode()).hexdigest()
            if not attention.exists() or read(attention) != digest:
                atomic_write(attention, digest)
                notify()
        else:
            attention.unlink(missing_ok=True)
    if not quiet:
        print(report, end="")
        print(f"\n{body.splitlines()[0]}\nReport: {latest}")
    return int(bool(issues))


def comparable(path):
    lines = read(path).splitlines()
    if lines and lines[0].startswith("Generated "):
        lines.pop(0)
    return lines


def view(command, args):
    files = records()
    if has_legacy_report(files):
        files.insert(0, latest)
    if not files:
        print("No reports yet. Run dot health.")
        return
    if command == "history":
        for index, path in enumerate(files, 1):
            if path == latest:
                print(f"{index:3}  Previous report  (legacy)")
            else:
                with path.open(encoding="utf-8", errors="replace") as report:
                    first = report.readline()
                    summary = report.readline().strip() if first.startswith("Generated ") else "Legacy report"
                when = datetime.strptime(path.name, stamp).replace(tzinfo=timezone.utc).astimezone()
                print(f"{index:3}  {when:%Y-%m-%d %H:%M:%S %Z}  {summary}")
    elif args == ["--diff"]:
        if len(files) < 2:
            print("Two reports are needed. Run dot health again.")
            return
        new, old = files[:2]
        diff = difflib.unified_diff(comparable(old), comparable(new), old.name, new.name, lineterm="")
        print("\n".join(diff) or "No changes since the previous report.")
    else:
        index = int(args[0]) if args else 1
        if index > len(files):
            raise SystemExit("No such report. Run dot history.")
        print(read(files[index - 1]), end="")


command, *args = sys.argv[1:]
if command == "health" and args in ([], ["--quiet"]):
    sys.exit(run(bool(args)))
if (command == "history" and not args) or (command == "report" and
        (not args or args == ["--diff"] or (len(args) == 1 and re.fullmatch("[1-9][0-9]{0,8}", args[0])))):
    view(command, args)
else:
    print("Usage: dot health [--quiet] | dot report [NUMBER|--diff] | dot history", file=sys.stderr)
    sys.exit(2)
