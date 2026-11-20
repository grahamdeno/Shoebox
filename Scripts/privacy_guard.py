#!/usr/bin/env python3
"""Shoebox's privacy guard (SPEC 6a R1). Runs on every pull request and in the TestFlight workflow before signing.

Shoebox promises that the people cards (children's names, grades, schools, teams) and the name on a post never leave
the phone, never reach the widget, notifications, Siri, Spotlight or logs, and that the store never syncs. This reads
the app's Swift source and fails if any rule is broken. Comments are ignored.

  python3 Scripts/privacy_guard.py              check the repo
  python3 Scripts/privacy_guard.py --self-test  plant one breaking line per rule and one look-alike; all must behave
"""
import re
import sys
import tempfile
from pathlib import Path

SOURCE_DIRS = ["App/Shoebox", "Shared", "Share", "Widget"]

# Only these files may talk to the network.
NETWORK_FILES = {"Shared/Relay.swift", "App/Shoebox/Services/Inbox.swift", "App/Shoebox/Services/StockPhoto.swift"}
NETWORK = re.compile(r"\b(URLSession|NWConnection|URLRequest\s*\(|CFNetwork|WebSocket)")

# People data, by name: the cards, the old 1.0.1 text, the name on a post.
PEOPLE = re.compile(r"\b(SchoolPerson|MailPerson|People\.|forWhom|forPeople|mailFor|privateWords)\b")
# Places people data must never be named.
NO_PEOPLE_FILES = {
    "Shared/Relay.swift",
    "App/Shoebox/Services/WidgetFeed.swift",
    "Shared/WidgetSnapshot.swift",
    "App/Shoebox/Services/Notifier.swift",
    "App/Shoebox/Services/ShoeboxIntents.swift",
    "App/Shoebox/Services/Diagnostics.swift",
}
NO_PEOPLE_DIRS = ("Widget/", "Share/")

LOGGING = re.compile(r"(?<![A-Za-z0-9_.])(print|debugPrint|NSLog|os_log|dump)\s*\(|\bLogger\s*\(")
SPOTLIGHT = re.compile(r"\b(CoreSpotlight|CSSearchableItem|NSUserActivity|IndexedEntity)\b")
CLOUDKIT = re.compile(r"cloudKitDatabase\s*:(?!\s*\.none\b)")
# The backup file holds posts, never the cards.
BACKUP_FILE = "App/Shoebox/Services/Backups.swift"
BACKUP_CARDS = re.compile(r"\b(SchoolPerson|MailPerson|People\.|mailFor|wholeSchool)\b")


def strip_comments(text: str) -> str:
    """Removes // and /* */ comments, keeping strings intact enough for these rules."""
    text = re.sub(r"/\*.*?\*/", lambda m: "\n" * m.group(0).count("\n"), text, flags=re.S)
    out = []
    for line in text.split("\n"):
        in_string = False
        cut = len(line)
        i = 0
        while i < len(line) - 1:
            c = line[i]
            if c == '"' and (i == 0 or line[i - 1] != "\\"):
                in_string = not in_string
            elif not in_string and c == "/" and line[i + 1] == "/":
                cut = i
                break
            i += 1
        out.append(line[:cut])
    return "\n".join(out)


def check(root: Path) -> list[str]:
    problems = []
    for d in SOURCE_DIRS:
        base = root / d
        if not base.exists():
            continue
        for path in sorted(base.rglob("*.swift")):
            rel = path.relative_to(root).as_posix()
            code = strip_comments(path.read_text(encoding="utf-8", errors="replace"))
            for n, line in enumerate(code.split("\n"), 1):
                def fail(rule):
                    problems.append(f"{rel}:{n}: {rule}: {line.strip()[:120]}")
                if NETWORK.search(line) and rel not in NETWORK_FILES:
                    fail("network call outside Relay.swift, Inbox.swift and StockPhoto.swift")
                if PEOPLE.search(line) and (rel in NO_PEOPLE_FILES or rel.startswith(NO_PEOPLE_DIRS)):
                    fail("people data named where it must never go")
                if LOGGING.search(line):
                    fail("logging (print, NSLog, os_log, Logger, dump)")
                if SPOTLIGHT.search(line):
                    fail("Spotlight or user activity indexing")
                if CLOUDKIT.search(line):
                    fail("a CloudKit database other than .none")
                if rel == BACKUP_FILE and BACKUP_CARDS.search(line):
                    fail("people cards in the backup file")
    return problems


def self_test() -> int:
    cases = [
        # (file, line, should fail)
        ("App/Shoebox/Today/TodayView.swift", 'let (d, _) = try await URLSession.shared.data(from: u)', True),
        ("App/Shoebox/Services/Inbox.swift", 'let (d, _) = try await URLSession.shared.data(from: u)', False),
        ("App/Shoebox/Services/WidgetFeed.swift", 'let who = save.forWhom', True),
        ("App/Shoebox/Today/PostCard.swift", 'Text(save.forWhom)', False),
        ("Widget/ShoeboxWidget.swift", 'let p = People.load()', True),
        ("Widget/ShoeboxWidget.swift", 'let peopleCount = 2', False),
        ("Share/ShareViewController.swift", 'let t = Prefs.mailFor', True),
        ("App/Shoebox/Services/Notifier.swift", 'content.body = s.forWhom + s.title', True),
        ("App/Shoebox/Services/Notifier.swift", '// never put forWhom here', False),
        ("App/Shoebox/Services/StockPhoto.swift", 'print(phrase)', True),
        ("App/Shoebox/Services/StockPhoto.swift", 'let fingerprint(x) = blueprint(y)', False),
        ("App/Shoebox/Services/Inbox.swift", 'let log = Logger(subsystem: "x", category: "y")', True),
        ("App/Shoebox/ShoeboxApp.swift", 'NSLog("%@", name)', True),
        ("App/Shoebox/ShoeboxApp.swift", 'import CoreSpotlight', True),
        ("App/Shoebox/ShoeboxApp.swift", 'let a = NSUserActivity(activityType: "x")', True),
        ("App/Shoebox/ShoeboxApp.swift", 'let activity = "NSUser"', False),
        ("Shared/Store.swift", 'ModelConfiguration(url: u, cloudKitDatabase: .automatic)', True),
        ("Shared/Store.swift", 'ModelConfiguration(url: u, cloudKitDatabase: .none)', False),
        ("App/Shoebox/Services/Backups.swift", 'var people: [SchoolPerson]', True),
        ("App/Shoebox/Services/Backups.swift", 'var forWhom: String?', False),
    ]
    failures = 0
    for file, line, should_fail in cases:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            path = root / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(line + "\n", encoding="utf-8")
            caught = bool(check(root))
            if caught != should_fail:
                failures += 1
                print(f"SELF-TEST FAILED: {file}: {line!r} should {'fail' if should_fail else 'pass'}")
    if failures:
        return 1
    print(f"Privacy guard self-test: {len(cases)} cases, all as expected.")
    return 0


def main() -> int:
    if "--self-test" in sys.argv:
        return self_test()
    root = Path(__file__).resolve().parent.parent
    problems = check(root)
    if problems:
        print("Privacy guard failed (SPEC 6a R1):")
        for p in problems:
            print("  " + p)
        return 1
    print("Privacy guard passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
