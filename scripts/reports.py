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


def count(n, noun, plural=None):
    return f"{n} {noun if n == 1 else plural or noun + 's'}"


def summarize(title, lines, failed):
    details = []
    if title == "Workstation":
        tools = sum(bool(re.match(r"^[\w-]+\s+/", line)) for line in lines)
        missing = sum(line.startswith("Optional tool missing:") for line in lines)
        if tools or missing:
            details.append(count(tools, "tool") + " found")
        if missing:
            details.append(f"{missing} optional missing")
        if "Portable links OK" in lines:
            details.append("links OK")
        errors = [line for line in lines if line.startswith("ERROR:")]
        if errors:
            details.append(count(len(errors), "error"))
    elif title == "Changes":
        if "Portable link changes:" in lines:
            details.append("links changed")
        extras = []
        for line in lines:
            match = re.match(r"(brew|cask) entries outside .brewfile \((\d+)\)", line)
            if match:
                n = int(match[2])
                extras.append(count(n, "formula", "formulae") if match[1] == "brew" else count(n, "cask"))
            elif line.startswith("Homebrew unavailable"):
                details.append("Homebrew skipped")
        if extras:
            details.append(", ".join(extras) + " outside .brewfile")
        if not failed and not details:
            return "No changes"
    elif title == "Private backups":
        for prefix, label in (("Unchanged ", "unchanged"), ("Keep modified ", "modified"),
                              ("Missing ", "missing"), ("Not backed up ", "without backup")):
            n = sum(line.startswith(prefix) for line in lines)
            if n:
                details.append(f"{count(n, 'file')} {label}")
    elif title == "Available updates":
        if failed:
            return "Check failed"
        packages = sum(bool(re.fullmatch(r"[\w][\w+@./-]*", line)) for line in lines)
        if packages:
            details.append(count(packages, "package"))
        for line in lines:
            go = re.fullmatch(r"Active Go: go(\S+)\. Stable release for \S+: go(\S+)", line)
            if go:
                details.append(f"Go {go[1]}" + (" current" if go[1] == go[2] else f" → {go[2]}"))
            elif " " in line and "All tools are up to date" not in line:
                if "see details" not in details:
                    details.append("see details")
        return " · ".join(details) or "No updates reported"
    return " · ".join(details) or (lines[0][:80] if lines else "Check failed" if failed else "OK")


def display(report, full, index=1):
    parts = re.split(r"(?m)^=== (.+?) ===\n", report)
    if full or len(parts) == 1:
        print(report, end="")
        return
    header = parts[0].strip().splitlines()
    print("  ·  ".join(reversed(header)))
    for title, body in zip(parts[1::2], parts[2::2]):
        label = {"Private backups": "Backups", "Available updates": "Updates"}.get(title, title)
        print(f"{label:13} {summarize(title, body.strip().splitlines(), title in header[-1] if header else False)}")
    number = f" {index}" if index > 1 else ""
    print(f"Details       dot report{number} --full")


def run(mode):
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
    if mode != "--quiet":
        display(report, mode == "--full")
    if mode == "--full":
        print(f"\n{body.splitlines()[0]}\nReport: {latest}")
    return int(bool(issues))


def comparable(path):
    lines = read(path).splitlines()
    if lines and lines[0].startswith("Generated "):
        lines.pop(0)
    return lines


def view(command, args, full):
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
        display(read(files[index - 1]), full, index)


command, *args = sys.argv[1:]
if command == "health" and args in ([], ["--quiet"], ["--full"]):
    sys.exit(run(args[0] if args else ""))
full = command == "report" and "--full" in args
if full:
    args.remove("--full")
if (command == "history" and not args) or (command == "report" and
        (not args or (args == ["--diff"] and not full) or
         (len(args) == 1 and re.fullmatch("[1-9][0-9]{0,8}", args[0])))):
    view(command, args, full)
else:
    print("Usage: dot health [--full|--quiet] | dot report [NUMBER] [--full] | dot report --diff | dot history", file=sys.stderr)
    sys.exit(2)
