# App Store release-readiness checklist

**Graham presses Submit for Review. Agents stop at an uploaded build with everything below filled in.**

**Released November 16, 2026, 10:22 PM ET: 1.0 (build 1691), Free, with Shoebox Plus approved. Items still open below were not confirmed at release; the live store check confirms the listing.**

## Before external TestFlight

- [x] Privacy policy at `https://inmyshoebox.com/privacy`, set in App Store Connect
- [ ] Policy updated for 7-day retention, children's details, preview cache, EU and California rights
- [ ] Policy linked from Settings › Privacy
- [x] Terms published at `https://inmyshoebox.com/terms` (checked November 15)
- [x] Support URL live (`https://inmyshoebox.com/support`); widgets, notification buttons, Shortcuts and "Is Plus a subscription?" added November 15
- [x] `support@inmyshoebox.com` reaches Graham's Gmail under Support/Shoebox (tested November 2)
- [ ] Beta App Description and What to Test written
- [ ] Beta App Review contact and demo notes (same as review notes below)
- [ ] Relay split (written in `relay/app`, PR beta/batch-1) and deployed (steps in `relay/app/README.md`); `/stock` and `/me/delete` answer correctly
- [x] Workers plan decided: Graham chose to stay on Workers Free for now and upgrade later (November 15). Was: **Unknown on November 15 (Grok had no billing access) while Friends and Family already has a public link.** Check now

## Metadata

- [x] Name "Shoebox: Your Own Feed" on the record; subtitle "Keep it. Come back to it."
- [ ] Description that promises only built features: share sheet, Keep something, forwarding email (Plus), dates read from what you keep, one post at a time, daily notification, backups. No Siri, Watch, Lock Screen, widgets or flyer reading until built
- [x] "Best on iPhones with Apple Intelligence" in the description
- [ ] Keywords (100 chars): new set in `docs/appstore/1.0-text.md` (November 15)
- [x] Category: Productivity; secondary Lifestyle
- [x] Age rating questionnaire: no objectionable content; 4+
- [x] Copyright line; seller name
- [x] Version 1.0 on the existing record (`com.grahamdeno.shoebox`); `MARKETING_VERSION` 1.0.0. The 1.0 vs 1.0.0 difference did not stop a build attaching
- [x] Availability: US, Canada, Mexico, UK, Australia, New Zealand; no EU; future countries off (set November 2)
- [x] Price set to Free in Pricing
- [x] Small Business Program submitted (November 2); approval email pending
- [x] Paid Apps Agreement active (W-9 and bank account), confirmed November 15
- [x] In-app purchase "Shoebox Plus" (non-consumable) created, priced, with review screenshot. Approved with 1.0 (checked November 16). **Decided Nov 15: $9.99, Family Sharing on.** Product ID `com.grahamdeno.shoebox.plus` is permanent; Grok creates it only after Graham's yes

- [ ] Description, promotional text and review notes replaced with the November 15 text (widgets, notification buttons, Shortcuts, "No subscription")

## Privacy nutrition label

Collected, all **linked to the user? No account, but the address identifies them: answer Linked**, **not used for tracking**, purpose **App Functionality**:
- [ ] Contact Info › Email Address (the sender address inside forwarded mail)
- [ ] Contact Info › Name (first name in the forwarding address)
- [ ] User Content › Emails or Text Messages (forwarded mail, until collected, up to 7 days)
- [ ] User Content › Other User Content (attachments, link URLs sent for previews)

Not collected: usage data, diagnostics, identifiers, location, contacts, health, financial. Match `PrivacyInfo.xcprivacy` to this list (P-2).

- [ ] Required-reason APIs declared: UserDefaults CA92.1, 1C8F.1 in the app and the share extension (P-3)
- [ ] `ITSAppUsesNonExemptEncryption` NO (set, `project.yml:45`)

## Screenshots (6.9-inch)

- [ ] Screenshot 6 (stone-settings, shows "Each day: All") removed; 1 to 5 stay. A widget screenshot is optional


- [ ] Today with a photo post and the reason line
- [ ] Today with a dated school post ("Saturday, Nov 14 · 5:00 PM")
- [ ] The Shoebox with Coming up
- [ ] Share sheet keeping a link with a reason
- [ ] The opened post
- [ ] Dark mode (Plum Night)
- [ ] Demo data free of work jargon and black (SampleData fixes), generated from the `[screens]` run

## Relay

- **Leave `ALLOW_SANDBOX` unset.** Unset means sandbox purchases are allowed, and App Review runs in the sandbox. Setting it to "0" would lock the reviewer out of Plus (`relay/app/worker.js`, `purchase.js`).
- [ ] After approval: set `REQUESTS_TO` to Graham's Shoebox address first (website beta and Android requests fall back to `PLUS_OWNER_ADDRESS`), then remove `PLUS_OWNER_ADDRESS` once Graham has bought or restored Plus (Grok, asking first)

## Review notes and demo path

- [ ] No login. Explain: "Shoebox has no accounts. Everything stays on the phone except link previews, generic stock-picture words and forwarded email."
- [ ] Demo path: 1. finish the four welcome screens; 2. tap + New, paste any link, add a reason, Keep; 3. pull the post down to put it away, flick up for next; 4. to test email, open Settings › Email, enter a first name, Get address (Plus is unlocked for review with a promo code or sandbox), forward any email to it, reopen Shoebox.
- [ ] Say that AI runs on the device; on a device without Apple Intelligence, posts use plain rules.
- [ ] Say how to delete: Settings › Delete everything removes posts and the email address on the server.
- [ ] Mention notifications are local, one a day, at a time the user picks.

## Build

- [ ] Built with a pinned, released Xcode (Q-1)
- [ ] Tests passed on the same commit (Q-1)
- [ ] Entitlements in the IPA: App Group and iCloud Documents (Q-6)
- [ ] No crash in a 24-hour TestFlight window; MetricKit reports clean (Q-2)
- [ ] Tested on a device without Apple Intelligence and on one with it
- [ ] Tested at the largest Dynamic Type size and with VoiceOver (after X-1 to X-4)
