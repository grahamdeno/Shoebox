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
5. **It stays on the phone.** No account, no cloud sync (decision of Nov 20, 2026 in SPEC 7b: sync waits for evidence), no ads, no tracking. AI runs on the phone. Only link previews, generic stock-picture words and forwarded mail (sealed to a key only the phone holds) pass through the relay.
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
| Nov 19, 2026 | The rest of the Nov 18 design evaluation (`GD-7` to `GD-34`) folded into 1.0.1, also with the gates waived: dated lines lead with the day, the opened post shows its date and closes on a pull down, Undo low by the box, faster flicks count, a card after time away, Keep at the bottom of the writing panel with a When line (also in Edit), Paste, an editable share title, no full-swipe delete in the Shoebox, Plum always (no light mode), Pictures on the Look screen, swipe back in Settings, one card per person for email, an eight-step type ramp and tokens written from the code, VoiceOver closes the Shoebox from its lid. Website: support answers and the home page at phone width. |
| Nov 20, 2026 | 1.2 planned after the Fable review of family sharing: Send a post (a picture of the post with a Shoebox-only code, free) and a partner feedback row; no shared family Shoebox and no device sync until the evidence in SPEC 7b. Approved by Graham. |
| Nov 20, 2026 | 1.1 email epic approved (SPEC 6a): guided setup, each child matched on their own, teams and levels, whole-school dates on by default, posts naming the child, kindergarten as a grade. |
| Nov 20, 2026 | 1.1 scope frozen (SPEC 6a): the email epic, the widget in Plum, and severity 3 and 4 fixes from the 1.0.1 phone check. Spanish and French moved later. Fable security check of the epic before building. |
| Nov 20, 2026 | 1.1 built with the gates waived (SPEC 6a): one card per person with guided setup, per-person matching with teams and levels, Whole school, the name on posts (store version 2), links that wait for a tap, and `Scripts/privacy_guard.py` on every PR and before every upload. 1.0.1 was never submitted; 1.1 carries it. Store text: `docs/appstore/1.1-text.md`. |
| Nov 20, 2026 | 1.1 (build 2051) submitted by Grok on Graham's authorization, with the subtitle "Dates and links, back on time"; approved by Apple the same day and released by Graham at about 4 PM ET. The 1.0 page's blank screenshot is gone with it. |
| Dec 11, 2026 | A cold Fable design review (DR-1 to DR-31) and its mockups approved by Graham for 1.2, all but the card edges behind the lid (SPEC 7c): the post without a photo, one panel order with countdowns, gesture hints and a press-and-hold menu, the count on the lid, quieter haptics, Undo for VoiceOver, Edit with It's on, Show me and Done, a two-screen first run, contrast and Dynamic Type fixes, widget actions, a new store line, shots and icon. |
| Dec 11, 2026 | 1.2 scope frozen by Graham: SPEC 7a (Send a post, the partner feedback row) and SPEC 7c (the design pass). New ideas go to the next version. Fable security review of Send a post and the widget actions before building. |
| Dec 24, 2026 | Two independent show stopper audits of 1.2 (Claude and Grok, judged by Fable). Graham approved six fixes: dated posts always return by the morning of the event, one line on every post saying when it returns and why, Go through your Shoebox first in the list with a count and a way back, the next post rises once, a clear button on Coming up, and a first run that leads with keeping and returning (SPEC 2.4, 2.6, 2.7, section 3 rule 5). |

Next, in order: the live store check of 1.1 (Grok), the relay settings (`docs/audit/05-release-checklist.md`), first-week ratings, reviews and crash checks, then launch marketing (`docs/marketing/pitch.md` and the launch plan doc; off hold now that 1.1 is live), then 1.2 (SPEC 7a: Send a post, the partner feedback row; SPEC 7c: the design pass), then (SPEC section 7): AI newsletter summaries with names masked, the richer planner, screenshots as saves, more Shortcuts, Plus extras, Spanish and French screens and reading.

## 5. How we work

The same rules are in `CLAUDE.md`.

- Graham picks the model for each step: Opus for feel, data safety and judgment; Sonnet for building and shipping. Name the next step's model at every handoff.
- Merge and ship only on Graham's go-ahead. One big release beats several small ones.
- Claude opens and merges pull requests itself, on branches, never on `main`.
- Graham presses Submit for Review. Agents stop before it.
- Crucial and irreversible steps (submit, publish, delete, deploy) go first in any handoff and stand out. Steps Claude can't do go to Grok as complete prompts, ending with a report.
- Writing: plain and compact. No em-dashes. No military metaphors in published text.
- Do the checks you can do yourself instead of handing them back.
