# Shoebox: the plan

The brief for every step in this repo. `docs/SPEC.md` holds the detailed design and behavior, with the agreed screens in `docs/design/screens/`. Where the two disagree, SPEC.md wins and this file gets fixed.

## 1. What Shoebox is

**Keep it. It comes back to you.**

Shoebox keeps what you'd otherwise lose and brings it back on the day it matters, a few at a time. No account, no subscription, and it stays on your phone.

You keep something from anywhere (the share sheet, + New, Siri and Shortcuts, or an email forwarded with Shoebox Plus), with a few words about why. Shoebox reads the date it is about and the reason, and brings it back on Today: one full-screen post at a time, at most the daily limit (10 by default).

For: busy parents and working adults, about 28 to 50. School email, links, flyers, notes.

## 2. The rules

These decide every design and engineering question. If a feature breaks one, the feature changes.

1. **The date and your reason decide when it comes back.** Dated posts (events, deadlines) come back before the day; past events move to Kept on their own. Undated posts come back when the reason says, or tomorrow.
2. **One post at a time.** Today is one full-screen feed, one post per screen, like Scales.
3. **Every move is instant, with Undo.** Flick up for Next. Pull down to Put away (archived, never deleted). Swipe left shows Delete, which needs a tap. Undo for 5 seconds. Nothing asks to confirm.
4. **It ends.** Today stops at the daily limit; new and soon-dated posts always join.
5. **It stays on the phone.** No account, no cloud sync, no ads, no tracking. AI runs on the phone. Only link previews, generic stock-picture words and forwarded mail (sealed to a key only the phone holds) pass through the relay.
6. **Shoebox prepares; you decide.** It never books, pays, sends or deletes on its own.

## 3. Architecture

**Targets** (`project.yml`, XcodeGen; iOS 26; iPhone only)
- `Shoebox`: the SwiftUI app (Today, the Shoebox, Settings, onboarding), plus App Intents for Siri and Shortcuts and the `shoebox://` links (`today`, `new`, `box`).
- `ShoeboxShare`: the share extension.
- `ShoeboxWidget`: the Today widget (Home Screen and Lock Screen). It reads a small snapshot the app writes to the App Group and never opens the store.
- `ShoeboxCore`: a Swift package with the rules (dates, the planner, email calendars, backups), tested on Linux and Mac.
- Tests: `ShoeboxTests` (unit) and `ShoeboxUITests` (the UX audit journeys, `docs/audit/08-ux-audit.md`).

**Storage:** SwiftData in the App Group `group.com.grahamdeno.shoebox`, shared by the app and the share extension. Every record has a UUID, timestamps and a soft-delete marker. Backups: a daily copy to Files and iCloud Drive, restorable in Settings.

**Notifications:** local only. One a day at the chosen time, with Next and Put away on it.

**AI:** Apple Intelligence on the phone writes email summaries, photo suggestions and stock-picture words. Dates and reasons are read by plain rules. Without Apple Intelligence, everything still works on rules.

**Relay:** `relay/app`, the Cloudflare Worker `shoebox-app-relay` at `https://api.inmyshoebox.com`: link previews, stock pictures, and sealed email in for Shoebox Plus (7-day retention). Deploy steps: `relay/app/README.md`. Design: `docs/design/identity-and-sealed-mail.md`.

**Website:** `web/`, served by Cloudflare Pages at `inmyshoebox.com` (`/privacy`, `/terms`, `/support`).

**Identifiers:** Team `7MHDTK68M2`; bundle `com.grahamdeno.shoebox`, `.share`, `.widget`; in-app purchase `com.grahamdeno.shoebox.plus`; support `support@inmyshoebox.com`.

## 4. Where it stands

| Date | What |
|---|---|
| Nov 15, 2026 | 1.0 (build 1691) and Shoebox Plus ($9.99 once, Family Sharing on) submitted to App Review. This repo started fresh, private; earlier history is in `grahamdeno/shoebox-archive`. |
| Nov 16, 2026 | Apple approved 1.0 and Shoebox Plus. Graham released 1.0 (build 1691, built from `grahamdeno/shoebox-archive`) at 10:22 PM ET; status Ready for Distribution. Price Free; Shoebox Plus approved at $9.99 once, Family Sharing on. Phased release off. Apple ID 6827411421. |
| Nov 19, 2026 | 1.0.1 "First day" built (items A to F, `docs/appstore/1.0.1-text.md`): no email offer in first run, Email and Restore purchases in Settings from day one, a welcome post on an empty Today, new saves on Today the day they are kept, "7 in your Shoebox", Settings on the end screen, new App Store pictures. Graham waived the usual stage gates for this release (no users yet). |

Next, in order: launch-day website and tangomike.app updates (each on Graham's ship go), the relay settings after approval (`docs/audit/05-release-checklist.md`), first-week ratings, reviews and crash checks (days 1, 3 and 7), then launch marketing (`docs/marketing/pitch.md` and the launch plan doc), then 1.1 (SPEC section 7): AI newsletter summaries with names masked, the richer planner, screenshots as saves, more Shortcuts, Plus extras, Spanish and French screens and reading.

## 5. How we work

The same rules are in `CLAUDE.md`.

- Graham picks the model for each step: Opus for feel, data safety and judgment; Sonnet for building and shipping. Name the next step's model at every handoff.
- Merge and ship only on Graham's go-ahead. One big release beats several small ones.
- Claude opens and merges pull requests itself, on branches, never on `main`.
- Graham presses Submit for Review. Agents stop before it.
- Crucial and irreversible steps (submit, publish, delete, deploy) go first in any handoff and stand out. Steps Claude can't do go to Grok as complete prompts, ending with a report.
- Writing: plain and compact. No em-dashes. No military metaphors in published text.
- Do the checks you can do yourself instead of handing them back.
