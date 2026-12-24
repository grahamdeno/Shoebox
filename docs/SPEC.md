# Shoebox: design spec

Written October 30, 2026, and kept current. This is the detailed behavior of Shoebox (1.0 submitted November 15, 2026). `docs/PLAN.md` has the why, the architecture and the phases; where the two disagree, this file wins and PLAN.md gets fixed.

**Keep it. It comes back to you.**

App Store name: **Shoebox: Your Own Feed**, subtitle "Keep it. Come back to it." It ships as **version 1.0** on the existing App Store record (`com.grahamdeno.shoebox`); no new record. One app. There is no Shoebox Me (decided October 30 and confirmed again the same day).

## 1. What it is, in one breath

Shoebox is your own feed, made of the things you meant to come back to. They live scattered across email, notes, texts and open tabs. You keep something once, with your reason. Each morning what's due comes out of the box. You flick it up (it comes back when your reason says, or tomorrow), pull it down to put it away (done, kept and searchable), or tap it to open it. You use it once a day as an idle scroll, and the goal is a clear feed, not a finished list.

What matters most: things come to you and get handled or put away. Seamless, easy choices, clear actions and results. Each step makes sense without explanation.

## 2. The screens

Updated October 31, 2026 for the stack (PR #11 and #12). The moves are copied from Scales. Current pictures come from the CI screenshot run (`[screens]`, then the `ci-screens` branch); the files in `docs/design/screens/` show the earlier bar design and are history.

### 2.1 Today

Full screen, one post per screen. No list, no second sort screen, no tab bar.

- **A post:** the photo fills the whole screen, graded (section 5.3). The words sit low on one Liquid Glass panel: your reason in Sunflower, the headline (30 pt bold, 34 pt with no photo), a short snippet, a "Comes back ..." line for dated posts, and the byline ("You, 2 weeks ago, from Safari").
- **No photo:** a stock picture is found for it (section 4.1). Until then, or when none is found, Plum lit warm from the top corner with a Sunflower glow.
- **Dated posts:** the day leads, in Bone, 17 pt semibold: "Thu, Nov 12 · 5:00 PM". Under it, when it shows: "Back Nov 7, then every day.", "Here every day until you put it away." inside the 5 days, or "Today." (design evaluation GD-8, Nov 2026).
- **After time away** (3 days or more, when anything came back or an event passed): one card first, on Plum, before the day's posts. "While you were away", then "22 came back. 3 events passed; they're in Put away." Two words: **Go through them** (the card goes) and, when more came back than the daily limit, **Put the rest off a week** (the limit stays, and so does anything dated within 5 days; the rest waits a week; Undo). Shown once per return (GD-15).
- **Top left:** "+ New" opens Keep something. On the day's end screen it sits low on the right instead, just above the box, under the right thumb.
- **Your Shoebox** across the bottom (section 2.2).

**The moves (Scales'):**

| Move | What happens |
|---|---|
| Flick up past 100 pt | Next. The post comes back when your reason says, or tomorrow. The box rattles lightly. |
| Pull down past 160 pt | Put away: done, kept and searchable. The lid tips open as you cross; let go and it drops in with a heavy knock and a strong rattle. |
| Swipe left (clearly sideways) | The post slides aside and a Brick **Delete** shows beside it. Tap Delete: the post slides off, Undo for 5 seconds, still in backups. Never deletes on a swipe alone; a tap on the post or a swipe back closes it. |
| Quick tap (under 0.35 s) | Opens the post full screen. |

The post follows the finger 1:1 for 40 pt, then at half speed, and springs back if you let go short. A tick at each threshold. Every move has Undo for 5 seconds.

### 2.2 Your Shoebox (the bottom box)

Agreed November 4, 2026 (mock: the "Shoebox box: six glass directions" canvas, board "2 · Working: flick up, pull down"; copies in `docs/design/glass/`). Not a band across the bottom: the post runs to the bottom edge, Plum glass rises into it from below, and the lid is the one solid object on the screen.

- **The glass.** The lower 150 pt of the screen, ending just above the lid and clear of the post's panel, blurs the post and tints it Plum (lighter Plum `#6A4F73` in dark): clear at the top, nearly solid at the bottom edge, so the post's panel sits partly in its glow. No edge, no outline.
- **The lid.** Sunflower, 44 pt tall, 12 pt in from each screen edge, 8 pt corners, resting canted 2° up to the right on a hinge at its left end, like the logo. A lighter top face (the upper 56%) over a deeper lip (`#D4A21E`) and a 1 pt highlight along the top. One smooth shape: no side flaps or end pieces. It casts a soft plum-shade shadow down onto the glass. No glow at rest. The faces and highlight are separate smooth shapes, so a tilted lid never shows stair-step lines.
- Bare: what is in the box at the right, just under the lid, as "7 in your Shoebox" ("Nothing in your Shoebox" when empty; VoiceOver reads the same; 1.0.1, November 19), and "Let go to put it away" in Sunflower at the left while a post is pulled down past the threshold.
- Pulling a post down leans the lid 1.5° further open once it has moved 40 pt. Past the threshold it tips 5° further and glows Sunflower, and the words appear. Let go and the post drops in, shrinking toward the lid.
- After a flick up, the next post rises out of the lid.
- Flicking a post up or dropping one in makes the lid and glass shake, with a rustling haptic: quick knocks that spread out and fade over a low rumble (light for a flick, strong for a drop).
- Pull the lid up, or tap it, and the Shoebox (2.4) rises from under it at the pace of your thumb (not on release); the lid lifts with it. Let go and it settles open or closed by where it is and how fast you were going.
- Retired: the full-width Sunflower band, the Plum slab, the hinge post, the side flaps.

### 2.3 The opened post

- The photo fills the screen, darker than on Today (a little over all of it, more behind the words), and stays still while the words scroll over it.
- **Close** sits top left and **Edit** top right, both words on Liquid Glass. Pulling down from the top of the words also closes it, as in Photos (GD-10).
- A dated post shows its day under the headline (GD-9).
- Your reason, the link, then the full text, each on glass.
- A glass strip along the bottom: **Next** (same as flick up) and **Put away** (same as pull down). A put away post has one word instead: **Bring back**.

#### Edit

- Opens on the same surface as Keep something (section 2.5): the post itself, with **Close** at the top and one glass panel holding the title (large), your notes, the why, the date, **When**, and a bottom row with **Delete** at the left and **Keep** at the right.
- **When** brings a post you already have back on a day you choose (Tomorrow, This weekend, Next week, Pick a day), using the return sheet. It waits in the Shoebox until that morning; its date, if it has one, is kept. Let my words decide puts it back where it was (GD-7).
- It saves on its own a moment after you stop typing and again when you leave. **Keep** saves, taps a haptic and the line under the title says "Saved".
- A Date line holds the date it is about: Add a date, or the date with Add a time and Clear date. With a date, it says it comes back 5 days before and stays until put away. New words that name a date are read, unless you cleared one yourself.
- **Delete** is the last word, bottom left of the panel, in thumb reach. One tap closes the post and shows Undo for 5 seconds. A delete is soft: the post is hidden from every list and stays in backups.

### 2.4 Shoebox (the library)

- **Opens under the lid.** The sheet is Plum glass over the blurred Today post. The open lid sits along its top edge, lying level (no cant) along its top edge, where a grab handle would be; pull it down to close the Shoebox, or tap Today.
- "Today" on the left and "Settings" on the right, then a large "Shoebox" title.
- **Search is at the bottom**, under the thumb: a glass field, no outline, "Search everything", filtering as you type.
- The list is everything you are not done with, in two calm sections with one row shape (a date, or a small picture when the post has one; the words, up to two lines and never cut off with "…"; one quiet line of where it came from). When you wrote a reason, the reason leads and the title moves to the quiet line.
  - **Coming up:** posts dated in the next two months, soonest first, with the date block at the left. A day within the next 7 days has its number in Sunflower. Posts dated later sit in Everything else until they are within two months.
  - **Everything else:** newest first, with the post's picture as a small tile. A post without a picture has no tile: never an empty or colored square.
- The first row, **Go through your Shoebox** ("One post at a time. Looking changes nothing."), closes the Shoebox and brings out everything in it one post at a time, soonest first, as a walk of its own (Dec 24, 2026). The top reads "Shoebox, 3 of 12", with **‹ Today** at the left to leave. A flick up reads Next there and only shows the next post: no dates change and there is nothing to undo. Done, Delete, Edit and a new date work as on Today.
- One word at the top right, **Put away (41)**, shows only what you are done with, newest first. The title becomes "Put away" and the word becomes **Shoebox**. It does not show when nothing is put away.
- **Put away is by topic**, like Scales' Insights (rules on the phone, `Tidy.topics` in ShoeboxCore; nothing kept is changed). Each topic is one row, closed until tapped: its count large on the left, its name, and its newest post in one quiet line. The topics are School, Sports, Food, Travel, Home & money, Shopping, Work, Apps, Watch, Reading, and Something else last; the largest first, newest first inside. An email is read for its topic by its words too, so a newsletter goes where its news is. Anything the rules can't place is Something else. The same title shows once. No folds. Searching shows a plain list. Rows look as in the Shoebox.
- **Just put away** sits above the topics: everything you put away today and the two days before, newest first, always open. Each row's quiet line says when ("Put away today", "Put away yesterday", "Put away Wednesday"). Only your own put-aways count (pulling down, or Put away on an opened post); past events that move to Kept on their own don't. Undo takes a post out of it again, and Back on Today removes it. The topics follow under a small "By topic" title. When nothing is that recent, the section and the title don't show. The times live in the App Group's settings (`PutAwayLog`), not in the store, so nothing migrates; posts put away before this existed have no time and don't show.
- **Repeats are not made.** Mail that would make a post with the same title and the same opening words as an email post from the last two weeks makes nothing.
- **Titles that say nothing are shown as something** in every list and on posts: a bare link, "Id1120837655", the site's name or "A photo" become the post's first sentence, then (in lists) your reason, then a plain name ("Instagram reel", "An app on the App Store", "Link from example.org"). A link whose kept title is one of these takes the page's title when its preview arrives.
- Search covers the headline, reason, snippet, full text and link, and always looks everywhere. Put away posts that match appear under their own "Put away" heading.
- Tap a post to open it. Everything else (Next, Put away, Bring back, Edit, Delete) is on the opened post, so each is learned once.
- The count on the box at the bottom of Today is the posts in this list.

### 2.5 Writing on the post: Keep something, the share sheet, and Edit

Every screen where you write is the post you are making. What you see while you write is what comes back. Agreed November 2, 2026 (mock: the "Shoebox Keep screen" canvas); it replaces the Scales-style form.

- **The ground is the post.** Its photo, full-bleed and graded as on Today, or Plum lit warm with Sunflower. The same in light and dark, as posts are.
- **Top:** **Cancel** (**Close** in Edit) at the left, a word on Liquid Glass as on the opened post.
- **One Liquid Glass panel** holds everything, in this order:
  1. The words, large. One field: "Paste a link or write a note". No screen title; the placeholder says it.
  2. **Why**, one line, shown once there are words. Your why is Sunflower.
  3. **When**, the return line, on its own line: "When  Back Saturday ›".
  4. A bottom row: **Photo or file** at the left (with **Paste** beside it while nothing is written, no paste prompt), and **Keep** at the right, a Sunflower word in thumb reach with the keyboard up. Keep is quiet until there is something to keep (GD-12, GD-13).
- **The return line** says when it comes back and changes as you type: "Back tomorrow", "Back Saturday", "Back Nov 9 · 5 days before". Tap it for one small screen of choices as words: Tomorrow, This weekend, Next week, Pick a day; for a dated save also its date, Add a time and Clear. It replaces "Start showing it on" and the paragraph about the why.
- **Photo or file** opens the standard menu: Photo Library, Take Photo (the system camera), Choose File. A photo becomes the ground and Photo or file becomes **Remove photo**. A file shows as one line in the panel with **Remove**.
- **The panel rides the keyboard.** With the keyboard down it sits at the bottom in thumb reach. One swipe down closes the screen.
- **Read on the phone.** After a photo, the phone suggests the words and the why: Vision reads the text in it, Apple Intelligence writes a short title, the details and the why (refused if it holds a number or day word the photo does not), and the date reader finds the date in those words. Suggestions show lighter under one line, "Read from the photo. Tap to change." Typing makes them yours and solid. Keep keeps what is shown; nothing is kept on its own. Nothing leaves the phone for this. Without Apple Intelligence the first line is the title and the next lines the details; a photo with no readable text stays "A photo". A suggested why is used only when most of its words are in the photo, and "not stated" claims, half-read first words and anything that reads like an instruction are dropped. Files and links are read after they are kept, as before (the page's title and picture, a file's text, dates in the words).
- **The share sheet** is the same surface: the page's picture is the ground, the page's title is the words once read and can be changed before keeping (GD-27), and your own words go under it ("Add a note").
- Several links pasted together become several saves. A link that's already kept isn't kept twice.

### 2.6 Today's clear

At the top: the app logo, **Shoebox** and "Keep it. It comes back to you.", with a quiet **Settings** at the top right (1.0.1). Then "That's N for today." or "That's all for today." When posts remain in the Shoebox, one row: **Go through your Shoebox**. It brings out the ones not seen today, each once, in the same walk (section 2.4); when they are done the screen returns. When nothing remains it says when the next one comes back. With nothing kept yet, Today shows one welcome post on the same full-screen card as any post: "Flick up for later. Pull down when it's done." and "Or tap Later and Done below. This one is only for practice." It teaches the moves by doing them once and is gone after either move, with Undo for 5 seconds. A tap or a swipe left does nothing on it. It is a setting, not a save: never in the Shoebox, search, the count, backups, the widget or the notification, and never shown on an install that has kept anything (built in 1.0.1). No "Keep something" row (+ New is low on the right).

### 2.7 First run

**Current (approved by Graham, Dec 24, 2026; replaces the walk-through below and 7c item 8's second screen).** Two screens. (1) The logo, "Keep it. It comes back to you.", one line on how it works, an example post with a reason and its return line ("Back Saturday: you said weekend."), Start, and "No account. Your posts stay on your phone." (2) "Save from anywhere.": share from any app, say why and name a day, it comes back on Today; then **Keep something now** or **Go to Today**. Email and Plus are never offered here; they are in Settings.

Earlier design, kept for reference:

One idea per screen, one clear choice. The words sit along the bottom on the ground, a quiet word on the left and the action on the right, with no bar behind them.

1. **Welcome.** The app logo, "Keep it. It comes back to you.", one line on how it works. If Shoebox 1's saves were found, it says so in a Pistachio tint. Start.
2. **Save from anywhere.** Three numbered steps for the share sheet. Skip, Next. (The email address is never offered here; it comes with Shoebox Plus, in Settings.)
3. **When should they come out?** A time wheel and one line about the daily notification. Not now, Turn on.
4. **Three moves. That's the whole app.** Swipe up: Next, it comes back when your why says, or tomorrow. Pull down: Put it away, done, kept, and search finds it. Tap it: Open it, Edit is there too. Then one quiet line: "Tap the lid: everything you kept, and search." (1.0.1)

Settings › How Shoebox works shows the moves again, and the lid line.

### 2.8 Settings

Reached from Today and the Box. Laid out like Scales' Settings: a few short groups, each under a small quiet title. The sheet is the same glass as the Shoebox (2.4) over the blurred Today post; the groups are glass cards (a faint Bone fill in dark, a faint Plum Ink fill in light, a 1 pt highlight along the top), no outline. No lid here: the lid appears only where the box is. Each row shows its answer on the right. At most one quiet line under a group. A row opens one small screen: a title, its question, the choices as words.

- **Your day:** Each day (How many: 5, 10 or All, default 10; Remind me: the time or Off), Look (Colors: Plum, the default, or Stone; then Find a picture when a post has none: On or Off; the share sheet follows). Shoebox is Plum, always: there is no light mode (GD-17, GD-21).
- Each screen goes back with "‹ Settings" or a swipe in from the left edge (GD-18).
- **Email** (from the first day, section 9): Your Shoebox address, answered **Shoebox Plus** before buying, **Set up** once bought, **On** with an address. The line under it says the same plainly. The screen has the address and Copy, or a first name and Get address, or, before buying, what Plus does (a newsletter becomes one post per date, sealed so only your phone can read it, bought once and shared with family), the Buy row with the price, "One payment. No subscription." and that email posts read best with Apple Intelligence. Then "Who it's about": one card per person (first name, grade as words, teams and activities), **Add someone** and **Remove**. Each card is one line of the same text the newsletter rules read ("Sam, 4th grade: soccer, band"), so 1.0's answer carries over as it was (GD-34).
- **Back up:** Backups, answered **Automatic**, with one line saying when and where the last copy went. The screen says there is nothing to do (a copy once a day, the last 7 kept), then Back up now (Save a file) and Restore from a backup (Choose a file; only adds, takes any Shoebox 1 or 2 file).
- **Help and about:** How Shoebox works (each move as a small looping picture, then how your reason sets when a post comes back), Send feedback (mail to support), Support (inmyshoebox.com/support), Privacy (three short lines and the policy), Restore purchases (always), Version.
- A quiet word below: **Delete everything** (one question, a copy saved first; it also asks the relay to delete your email address and waiting mail, `POST /me/delete`).
- At the end, the logo and "Your posts stay on your phone."

### 2.9 The notification

One a day, at the time you chose, naming the first post and how many more. Tapping it opens Today. Touch and hold for **Next** and **Put away**, which act on the post it names without opening the app (same rules as the moves on Today; no Undo there, and Put away is never a delete).

### 2.10 Widgets

- One widget, **Today**: small and medium on the Home Screen; rectangular, inline and circular on the Lock Screen.
- It shows what Today shows: how many are left today and the first post (its date line in Sunflower, its words in Bone, your reason on the medium size), over its photo with a plum scrim, or Plum lit warm with Sunflower. The Sunflower lid sits along the bottom.
- The medium size has **Keep something** (opens + New). Any other tap opens Today.
- The app writes a small snapshot to the App Group whenever Today changes, the app opens or closes, or a notification button acts: today, then the next 6 days as the notification would name them. The widget never opens the store.
- The post's words are marked private: a locked phone that hides private data shows them redacted.
- Delete everything removes the snapshot.

## 3. The rules

1. **Today is a daily pick.**
   - Everything coming back always comes out: posts put away until now, and dated steps.
   - Anything new since the morning (kept, shared or emailed today) always joins Today, and so does anything dated within 5 days. The daily limit never holds these back.
   - All of a newsletter's dates show on Today when they arrive, then follow the dated-post rules (rule 5).
   - The rest of the pile follows, up to the daily limit (default 10; All is a setting).
   - Posts you passed before go first, then the oldest never seen.
   - Bringing something back from the Box puts it first.
2. **Flick up = Next.** If your reason names a time, it comes back then; otherwise it's gone until tomorrow. A post you keep passing keeps coming back.
3. **Pull down = Put away.** Done, kept, and found by search in the Shoebox. **Swipe left, then tap Delete** for something you never wanted (Put away stays the usual way out).
4. **Every action is instant, with Undo for 5 seconds.** No confirm dialogs, except Delete everything.
5. **Dated posts** show once when they arrive, then come back on their own 5 days before at 8 AM and every morning after, the day itself included, until put away. Later inside those days means tomorrow, never past the day (restored Dec 24, 2026; 1.2 had cut it to two mornings, and a post put off the day before missed its day). Every save is read for the date it is about (section 4.2). The nearest event comes first. Once the day has gone by, the post moves to Kept on its own (never deleted) and stays searchable.
   A weekday or "weekend" in the note is when the post comes back, never an event. The post's own words give it a date, or else a date written out in the note ("by Jan 5"). No choice sends a dated post past its day (Edit › When stops at the day itself; choosing a later day in + New drops the date).
   **Every post says when it comes back, and why** (Dec 24, 2026): one line, from one set of rules (`ReturnWords` in ShoeboxCore), the same on the post, in + New and in How Shoebox works. "Back Saturday: you said weekend." "Back tomorrow, because you chose Later." "Back Nov 7, 5 days before." "Here every day until it's Done: it's tomorrow."
6. **A new save** shows on Today the day it is kept (rule 1), and the return line says "On Today now". If your reason names a time, or you pick a day on the return line, it waits until then instead, as the return line said (decided November 19, 1.0.1). After you flick it up, it comes back when your reason says, or tomorrow.
7. **Never delete on its own.** Shoebox never removes a save without you saying so.

### 3.1 Reasons to times (plain rules, on the phone)

| Words in your reason | Comes back |
|---|---|
| weekend | Saturday 9 AM |
| tonight, dinner, evening | today 6 PM, or tomorrow 6 PM if that's past |
| tomorrow | tomorrow 8 AM |
| a weekday ("Monday") | that day 8 AM |
| before a weekday ("before Monday") | the evening before, 6 PM |
| nothing that names a time | tomorrow |

Next: the Core package's richer planner (`Core/Sources/ShoeboxCore/Planner`, rules R1 to R20, plus Foundation Models on device) takes over from these plain rules.

## 4. Getting things in

| Way | How |
|---|---|
| Share sheet | Safari or any app: Share, then Shoebox (section 2.5). Reads the page while you type. Pages, links, text and up to 10 photos. |
| + New | Link, note or photo, with a reason (section 2.5). |
| Email | Forward to your Shoebox address. Your words above the forward are the reason. An ordinary email is one post: a short title and two to five sentences written on the phone from what matters (Apple Intelligence, greedy, and refused if it holds a number or day word the email does not; then the first few useful lines, quoted replies included). Codes, amounts, deadlines and each leg of a trip are kept; card numbers are not. A PDF attachment is read and kept on the post; an email that is only a link, or that points to its newsletter page without the dates in it, reads the page (a link written twice counts once, and a link's address never counts as words). An email with four or more dated lines (a newsletter, a season schedule) becomes one post per date that matters (each shown once when it arrives, then back 5 days before and every day after until put away): lines naming your grade or your words, and school-wide days; other grades and other activities are left out; with no "Who it's about" only school-wide days. Each date post reads as a short title (up to six words) and one line that starts with the day: "Saturday, Nov 14 · 5:00 PM · Cafeteria · Potluck." Where it came from is in the byline ("from Roosevelt newsletter"). Its picture names its own subject (trumpet, lacrosse) or there is none, and no stock picture is used twice. A date already made into a post (same day, a matching name) is not made again when the newsletter comes back next week: new details replace the words quietly, and a new time shows it once more with "Changed: 6:30 PM to 7:00 PM", even if it was put away. A post about a date leads with that day ("Thursday, Nov 12 · ...") when its words do not. Titles are in sentence case and never carry a time. A label the email never used ("Location:", "Trip leg:") is taken out. Posts say "you" for the person the mail is for, read from the first name in their Shoebox address; a mail with no known name just keeps the email's own words. Lines of a newsletter that the mail program wrapped mid-sentence are joined back. A date range reads "Wednesday, Nov 25 to Friday, Nov 27". The email itself is not kept. Ads, sign-in codes and account notices are skipped unless you wrote a note. Subjects lose `[tags]` and `Fwd:`/`Re:`. The same email twice is kept once. Mail waits on the relay up to 7 days. Forwarding needs Shoebox Plus. |
| Shoebox 1 | On first run, the newest Shoebox 1 backup (`shoebox-backup-*.json` in Files or iCloud Drive, Shoebox › Backups) is brought in. Importing twice adds nothing. The email address and its key come over too. |
| Backups | Settings › Bring in a backup takes any Shoebox 1 or 2 file. |

### 4.1 Pictures for posts without one

- The phone does the thinking. Apple Intelligence turns the post into two to four generic words ("school gym string lights"), asks the relay for about six candidates, and picks the best by their captions. Without Apple Intelligence, a short list of plain keyword rules writes the words and the server's first candidate is used.
- Only those generic words leave the phone: never names, your text or your reason. A guard drops any word that looks like a name from the post. Posts about health, money or legal matters are never looked up.
- The relay's `/stock?q=&n=` endpoint asks Pixabay (key kept as a Worker secret) and returns candidates, cached 24 hours. Nothing about the post is logged.
- The picture is copied to the phone when it is chosen (Pixabay does not allow keeping links). The credit ("Photo by … on Pixabay", linked) shows under the words on the opened post.
- A real picture from the page replaces a stock one. A miss is retried tomorrow. Settings > Pictures turns it off.

### 4.2 Dates in the words

- Read on the phone with plain rules (`Shared/DateReader.swift`): written dates ("October 30", "Nov 7, 2026"), "10/30", and weekdays within two weeks. A time of day is taken from the same sentence ("4:00 to 6:00" is 4 PM) or the one after.
- Only dates still ahead of the day the post was kept count. A year-less date more than a week back means next year. Link digits are ignored. For web pages only the title, description and your note are read.
- The event is the earliest date that isn't a deadline ("forms due Nov 3"); deadlines are kept as other dates. Your reason still wins when it names a time.
- Done at capture, when a page's text arrives, and once for saves kept before this was added.

**Link previews.** The relay reads the page and returns its title, description, best picture and readable text. The picture is shrunk to 1200 px and kept on the phone. Your own words are never replaced.

## 5. Look

### 5.1 Colors

Shoebox is Plum, always (GD-17, Nov 2026): the app and the share sheet draw only the Dark column. The Light column stays for the website and the widget, which follow the phone.

| Job | Light | Dark |
|---|---|---|
| Ground | Pistachio `#F6F3E8` | Plum `#3B2240` |
| Sheet | `#FBF9F1` | `#442B4B` |
| Card (Settings groups) | `#E8ECDA` | `#4A3352` |
| Text | Plum Ink `#2A1E2E` | Bone `#F1E9D8` |
| Quiet (dates, sources, labels) | `#6A6070` | `#BBA7BE` |
| Hairlines | `#DEDAC9`; fields `#CFCBB6` | `#54405A`; fields `#5E4965` |
| Your reason (chip) | Pistachio tint `#E3EBD7` | Pistachio `#B9C9A3` at 28%, text `#E3EBD7` |
| Your reason (on a photo) | Sunflower | Sunflower |
| Action word (Keep, Next) | Plum Ink | Sunflower `#F9C93A` |
| System controls (date pickers, links) | Plum `#3B2240` | Sunflower |
| Bottom box | Plum `#3B2240` glass, text Bone | lighter Plum `#6A4F73` glass, text Bone (no bright band on a dark screen; the lid is the bright mark) |
| Lid | Sunflower `#F9C93A` with a `#D4A21E` lip | same |
| Logo | tile Bone, box Plum, cards `#A798AD` | tile Plum, box lighter Plum `#6A4F73`, cards `#B7A6BA` |
| Delete (swipe) | Brick `#A8402F` with Bone word | same |
| Words on photos | Bone | Bone |
| Shadows, scrims, glass over photos | plum shade `#1A1020` | same |
| Launch screen | Pistachio | Plum |

No black anywhere. Brick is the only red and is used for Delete alone. Each color has one job:
- Pistachio is the light ground. Plum is the dark ground, and posts without a picture are Plum in both modes.
- Bone is the text on dark and on photos, and the box in dark mode.
- Plum Ink is the text on light. Plum is the box in light mode and the light-mode accent.
- Sunflower is the lid, your reason on a photo, and the action word and accent in dark mode.
- Shadows and scrims are the plum shade, so dark parts stay warm.

#### Stone (a second set of colors, chosen in Settings › Look › Colors)

The same colors as Scales' Stone: warm stone to read on, graphite for anything your hand is on. Dark puts the post on graphite with the sheets a step darker. Sunflower stays the lid, your reason on a photo and the dark accent; the logo and app icon stay Plum. Pistachio stays the default.

| Job | Light | Dark |
|---|---|---|
| Ground | Stone `#C9C6BD` | Graphite `#23262B` |
| Text | `#1F2124` | `#EEEAE2` |
| Quiet | `#55524B` | `#A5A39D` |
| Card | `#BDBAB0` | `#2E3238` |
| Hairlines; fields | `#B3B0A7`; `#ACA9A0` | `#3A3D43`; `#42464C` |
| Bottom box, Shoebox and Settings glass; posts without a picture | Graphite `#23262B` | `#16181B` |
| Words on photos and dark | `#EEEAE2` | `#EEEAE2` |
| Shadows and scrims | `#121316` | same |

Every photo is measured once (average brightness and spread from a 16 by 16 copy) and graded: bright ones get more plum shade and a little less color, dark ones are lifted, flat ones get more contrast. Then a light Oceanic soft-light tint, an edge vignette, and shading top and bottom so the status bar and the glass always read.

### 5.4 App icon

Shoebox 1's layered Liquid Glass icon (`App/Shoebox/AppIcon.icon`: lid, box and cards), recolored: tile Bone or Plum, box Plum (`#3B2240`) on Bone and Bone (`#F1E9D8`) on Plum, cards `#A798AD` or `#8E7A92`, lid Sunflower. Each layer is glass, so iOS renders it in Liquid Glass, dark and tinted on its own. The same artwork is drawn in the app (`AppLogo`, from `Assets.xcassets` Logo*).

### 5.5 Retired

The Nectarine bar with Later and Open, the Later list and date picker, neumorphic cards, the Daily Issue, Midnight Gold, Plum and Peach, the Timeline layout, and a separate sort screen.

## 6. Data and safety

- **One store.** SwiftData in the App Group `group.com.grahamdeno.shoebox`, shared by the app and the share sheet. CloudKit sync is off.
- **Sync-ready.** Every save has a UUID, created and updated times, and a soft-delete marker.
- **Daily automatic backup.** Once a day, the whole store is written as JSON (photos included) to Files and to iCloud Drive (Shoebox › Backups). The last 7 are kept, plus the biggest. Shoebox 1's backups are never touched.
- **Privacy.** No account, no ads, no tracking. Saves stay on the phone. Link previews and email pass through the relay (`https://api.inmyshoebox.com`). Email waits there until the phone collects it, up to 7 days, then it is deleted; link previews are cached by Cloudflare for 24 hours. The policy is at `https://inmyshoebox.com/privacy`.

## 7. Not built yet, in order

Built for 1.0 on November 15: Home Screen and Lock Screen widgets (2.10), Next and Put away on the notification (2.9), `shoebox://` links, Siri and Shortcuts (Keep in Shoebox, Open Today, Open Your Shoebox). The relay's source is in this repo (`relay/app`).

1. School newsletters turned into short dated posts by AI, with the child's name masked as `{child}` (Core `NameMask` is ready).
2. The richer return planner: Core rules R1 to R20 plus Foundation Models, and "before the meeting" from the calendar.
3. Screenshots as saves.
4. Find and Bring back in Shortcuts.
5. Plus, for people who paid once: more addresses (one per child or school), alternate app icons and new color sets.

## 6a. Planned for 1.1: each newsletter date for the right person (approved November 20, 2026)

**Built November 20, 2026** (Graham waived the stage gates: no users yet). Version 1.1 also carries everything planned for 1.0.1, which was never submitted. Code: `Core/.../Rules/SchoolPeople.swift` (matching, labels), `App/Shoebox/Services/People.swift` (cards, migration, labels follow cards), `App/Shoebox/Settings/PersonFlow.swift` (guided setup and editor), store version 2 in `Shared/Store.swift`, `Scripts/privacy_guard.py`. The widget already drew in fixed Plum colors (it never followed light mode), so scope item 2 needed no change.

**1.1 scope, frozen November 20, 2026 (Graham):** (1) this email epic; (2) the widget drawn in Plum, matching "Plum always"; (3) severity 3 and 4 problems found in Graham's phone check of 1.0.1 build 2041. New ideas go to 1.2. Spanish and French are out of 1.1. A Fable security check of this epic comes before building. Building starts after Apple approves 1.0.1.

Builds on 1.0.1's one card per person (`Prefs.mailFor`, one line each). Goal: a forwarded school newsletter turns into posts for every date that matters to this family, and only those, each post saying who it is for.

**Decisions:** guided setup runs once, when someone gets their address for the first time (people with an address keep their cards and see one quiet line on the Email screen, "New: teams and levels. Tap a person to add them."; no prompt on Today). "Myself" has only a first name and "Anything to watch for". School is per person, optional. A line that matches two people is one post with both names. Kindergarten is a grade ("K", "Kindergarten"); Pre-K is not.

1. **Guided setup.** One question per screen: first name; grade (K, 1st to 12th, None) and school (optional); sports, each with team (Boys, Girls, Coed) and level (optional: JV, Varsity, A team, B team); music, clubs and activities; anything else to watch for (teacher, homeroom, bus number, coach). Then Add someone (a child, or Myself) or Done. Skip on every screen keeps what was answered. Words as choices; largest text, VoiceOver (each choice says whether it is chosen) and Reduce Motion (no slide). Titles: "Who is it for?", "What grade?", "Which school?", "Sports?", "Boys, girls or both?", "Which level?", "Music, clubs, anything else?", "Anything else to watch for?"; "Optional." under school and level; "Like a teacher, a bus number or a coach." under the last.
2. **Matched per person.** Given Sam (4th, soccer) and Ava (11th, band): "4th grade band concert" is not kept; "Soccer practice moved to Thursday" under a "4th Grade" heading is kept for Sam. Tapping a card opens each answer on its own small screen; Delete on a card has Undo. The 1.0.1 lines migrate once into cards without loss.
3. **Teams and levels.** Boys soccer: "Soccer tryouts" kept, "Girls soccer game Thursday" dropped, "Boys soccer at Hoggard" kept. Coed: lines naming boys' or girls' teams for that sport dropped, others kept. Level JV: Varsity lines for that sport dropped; no level keeps both.
4. **Whole-school dates.** "Whole school" in Settings › Email, On by default ("Picture day, no-school days and other dates for every family."). On: a line or heading naming no grade and no activity, with a school-wide phrase or under a general heading, is kept. A line under an activity heading none of the people do is dropped unless it names one of their words. Off: only lines matching a person. School-wide phrases add picture day, book fair, spirit week, PTO, PTA, open house, testing, delay, early dismissal, half day, teacher workday, festival, fundraiser; general headings add "school news", "this week", "save the date". A short list of known activities in ShoeboxCore, with tests, tells activity headings from general ones.
5. **Posts say who they are for.** The first name, small, above the headline (Sunflower on Plum, Bone on a photo); two names for two people; the school's name, or "School", for whole-school lines. The name comes only from the person's card, never from the newsletter's text. It is never written to the widget's data or to any notification, never used for a stock picture search, and is left off a sent picture unless chosen (7a). The school label follows the same rules. Renaming a card renames it on existing posts; deleting a card removes its name from existing posts once Undo has passed (SEC-10, Graham, Nov 20).
6. **Newsletter links wait for a tap.** A post made from a newsletter's dated line never fetches its link on its own (no preview, no page picture). The link opens only from Open the page. Its picture comes from the stock search. A link per line would otherwise tell its sender which lines matched.

**Requirements** (with the Fable security check of November 20, 2026).

- **R1.** The people cards (names, grades, schools, teams, levels, details) and the name on a post never go to the relay, the stock picture search, link previews, the widget, notifications, Siri, Spotlight or logs. Cards are stored in the App Group's settings as one versioned value and are not in Shoebox's backup file. The name on a post is part of the post and is in backups. Card names are never offered as the first name for the email address. Generic scene words from a post's own text (for example "soccer") may still be sent for a stock picture, as today; card names and school words are removed first. `Scripts/privacy_guard.py`, with a self-test, enforces this on every PR and in the TestFlight workflow before signing, and merges before any other 1.1 code.
- **R2.** Matching runs on the phone by rules. Apple Intelligence may judge "whole school, this person, or neither" when the rules can't decide. It only picks from that fixed set, sees people as Person 1 and Person 2 with no names, and never brings back a line the rules dropped.
- **R3.** The 1.0.1 text migrates once, guarded by a stored flag (not by whether the cards are empty), inside the one function every reader uses, so it runs before any mail is read, including in the background. Running it twice gives the same cards. A line that can't be taken apart becomes a card with no name and its whole text under Anything to watch for. The old text stays under `mailFor`, unread by 1.1, for one release; removing it is a 1.2 item. A 1.0.1 build installed after 1.1 (TestFlight only) reads that older text. Tested over real 1.0.1 lines, twice.
- **R4.** The post's name is a new stored text field with an empty default, added as store version 2: today's Save frozen as version 1, a lightweight stage in `ShoeboxMigrationPlan`, and a test that opens a store file made by 1.0.1 with nothing lost. The backup file carries the field as optional; older backups still restore. Always reviewed.

**Edge cases.** Twins in the same grade (one post, both names); a child with no grade (words only); a newsletter with no headings; an empty card (ignored); "Year 4" still grade 4. A first name is at most 30 characters: letters, spaces, hyphens and apostrophes. Delete everything removes the cards, the old text and the names on posts; its before-delete copy in Files holds the posts with their names.

**Out of scope.** Reading a school's calendar from a website or feed; sharing people or posts between phones (7a, 7b); photos of children.

**Logged for later (Fable security check, outside 1.1).** Page pictures for shared links are fetched straight from the phone, so the site sees the phone's address. Anyone who knows a Shoebox address can mail it.

## 7a. Planned for 1.2 (approved November 20, 2026)

**1.2 scope frozen December 11, 2026:** this section and 7c. New ideas go to the next version.

From the Fable strategy review of family sharing (November 19): no shared family Shoebox in 1.2; Send a post, free; sync decided only on evidence. Security review (Fable) at Stage 3. Always reviewed.

**Send a post.** As a parent, I want to send a post to someone as a picture so that they can read it anywhere and, if they have Shoebox, keep it in theirs.

- **Send** is a word on the opened post's bottom strip and a VoiceOver action. It opens a small screen showing the picture exactly as it will go, two choices, and Send at the bottom right, which opens the standard share sheet.
- **The picture is the post itself** (Graham's pick, mockup A): its photo or Plum ground, the glass panel with the reason, headline and date line ("Sat, Nov 28 · 5:00 PM"), the small Shoebox mark (lid and word) bottom left, and a small QR code bottom right. 1080 x 1350 (4:5). Anyone can read it in Messages, email or a social app, with no app.
- **The code** is read only by Shoebox, on the phone (Vision's barcode reader). It is not a web address: most people will text the picture, not scan it. It holds the version, the headline (up to 120 characters), the date and whether it has a time, the reason if included (up to 140) and the link if any (https only, up to 300). Nothing about the sender. Never hidden data in the image file.
- **Receiving:** sharing the picture to Shoebox (Messages, Photos, Files) reads the code and fills the writing screen exactly, with the picture as the post's photo and the quiet line "From a sent post. Check it, then Keep." Nothing is kept without Keep. A cropped or unreadable code falls back to reading the picture's text, as for any photo. The same picture kept twice says "Already in your Shoebox."
- **Untrusted data:** the code's contents are plain text for the fields, never instructions; never used to open, fetch or call anything. The whole code at most 700 bytes; fields cut to their limits; dates outside 1 year back to 3 years ahead dropped; a link that isn't https, or carries a username or password, dropped. A link shows as text and opens only from a kept post's "Open the page".
- **Choices on the Send screen:** "Your reason: On / Off", on by default. When the post has a who-it's-for name (1.1), "Sam's name: Off / On", off every time and never remembered.
- **Words:** "They get their own copy. If they have Shoebox, they can keep it." A post with a file: "The file stays with you."
- **Edge cases:** largest text and small phone (the Send screen scrolls; the picture's own words are a fixed size); VoiceOver describes the preview; no photo (Plum with the Sunflower glow); a very long headline (three lines on the picture, up to 120 characters in the code); no date (no date line).
- **Rules:** nothing passes through a server of ours; the privacy guard covers the code builder (no name unless chosen); one privacy page line: "When you send a post, you choose who gets it and what's on it. It goes through the app you pick, not through us." Free, not Plus.
- **Out of scope:** sync, any server, more than one post at once, sending to a person inside Shoebox.

**Partner feedback row.** Settings › Help and about: "Want to share a Shoebox with a partner? Tell us", opening Mail to support with the subject "Sharing a Shoebox" and the line "I'd like to share a Shoebox with:". Without Mail, it opens inmyshoebox.com/support. Nothing is recorded.

## 7c. Planned for 1.2: the design pass (approved December 11, 2026)

From a cold design review by Fable (December 11; findings DR-1 to DR-31, `claude/shoebox-design-review-fable-dec11.md` in the Claude project) and the mockups Graham approved the same day (design canvas "Shoebox design review mockups"). Everything approved except the bold idea, card edges behind the lid. Where this section and sections 2 and 5 disagree, this section wins once built; the build brings 2 and 5 in line. Opus reviews the build in full (core flow).

**1. A post without a photo is designed (DR-4).** As a parent, I want a post without a photo to show me what matters at a glance so that the screen I see most never looks empty.
- A dated post sets its day in the open space above the panel, left aligned at 24 pt: weekday 22 semibold Sunflower, day number 120 bold Bone, month 22 Bone. The panel then holds headline, countdown, snippet and source.
- An undated post sets its headline in the open space at 34 to 44 pt (the largest that fits in four lines). The panel holds the reason and source only.
- A stock picture is used only when Apple Intelligence chose it with confidence; otherwise the post is drawn this way.

**2. One order in the panel (DR-5, DR-6, DR-7).**
- Order: reason, headline, date line, snippet (at most two lines), source. A leading date in the snippet that matches the date line is removed.
- On Today the date line is the countdown inside 5 days ("Today", "Tomorrow", "In 3 days", with the time if it has one) and the date beyond.
- "Back Nov 23, then every day." leaves Today. The opened post says "You'll see this again Nov 23, then daily."
- The panel is measured, not a fixed 270 pt, and the photo is framed on its subject above the measured panel.
- The source line drops "You," and starts with a capital ("Your Shoebox email", "Maple Grove newsletter").

**3. The moves are taught by the screen (DR-8, DR-9, DR-10).**
- For the first 5 posts ever, and after 14 days away: "Flick up for the next" under the counter and "Pull down when it's done" above the lid, 13 pt Bone at 60%. After 3 seconds idle on those posts the card nudges 12 pt up and back once (not with Reduce Motion).
- Press and hold a post: Next, Put away, Open, Edit. The same four are VoiceOver actions.
- The count sits on the lid: "12 in your Shoebox", Plum Ink 15 semibold. The line under the lid is for "Let go to put it away" and Undo. On the first three launches the lid lifts 6 pt and drops once (not with Reduce Motion).
- "+ New" has one home on every Today state: bottom right above the lid, a glass word, 17 semibold.

**4. Haptics and motion (DR-11, DR-29).** Replaces "rattles on every flick up".
- Next: one soft tap (intensity 0.4) and a 2 degree lid twitch. Put away and drop in: the full rattle. The last post of the day: the lid settles level with one firm knock, then "That's all for today."
- With Reduce Motion, Next and Put away cross-fade in 0.2 s; no throw, nudge, lift or twitch.

**5. Undo for everyone (DR-12).** Every move posts a VoiceOver announcement ("Put away. Undo available."). With VoiceOver or Switch Control on, Undo stays until the next move, and Undo is also an action on the next post.

**6. The opened post (DR-13, DR-14).** The reason is Sunflower 19 semibold text, never a filled shape. The header is left aligned at 20 pt in Today's order (reason, headline, date line, return line, source), and Today's panel grows into it (matched transition).

**7. Edit (DR-15, DR-16, DR-17).**
- One exit: "Done" in the Sunflower spot at the bottom right. No Close at the top. "Saved" shows under it as changes save.
- "Date" becomes "It's on" (what the post is about); "When" becomes "Show me" (when it comes back), here and on every writing screen. Values: "Sat, Nov 28 · 5:00 PM"; "Today", "Tomorrow", "Saturday", "5 days before".
- The Show me sheet is titled "When do you want to see it?", with the post's date under it and the choices as words (Today, Tomorrow, 5 days before, The day before, On the day, Pick a day); the current one in Sunflower.
- "Change photo" at the bottom left opens Photo Library, Take Photo, Remove photo. Delete is a quiet last word under the panel, with Undo.

**8. First run (DR-18, DR-19).**
- Two screens: (1) the icon, "Keep it. It comes back to you.", "Keep what you mean to come back to. Each morning a few come out of the box, with your reason on top." and Start; (2) Today with the welcome post and two more teaching posts, learned by doing the moves.
- The notification ask moves to after the first real save: "Kept. Back Friday." then "Want a few each morning?", "One quiet notification when your posts are ready. Nothing else.", Time 7:30 AM, Not now, Turn on.
- One name for each thing everywhere (app, website, store, SPEC): Next (flick up), Put away (pull down), reason (in sentences; "Why" stays the field label), post, It's on, Show me.

**9. Writing screens and the share sheet (DR-20, DR-21).** Two action styles only: quiet Bone 17 medium words (Photo or file, Paste, Change photo; no underline, no grey capsule) and the one Sunflower action. The share sheet joins the `[screens]` run, plays a success haptic on Keep, and is checked on iPhone SE at the largest text size.

**10. Shoebox and Settings (DR-22 to DR-25).** Quiet text on sheets becomes `#D6C8D8` (5.33 to 1 on the sheet, 6.95 on cards; cards use `#4A3352`). With Increase Contrast, quiet text is Bone. Placeholders at 60% Bone. Coming up rows: "In 3 days · Maple Grove newsletter". Chevrons are the chevron.right symbol, hidden from VoiceOver. "Each day" becomes "Posts each day".

**11. The system (DR-26, DR-27, DR-28).**
- Action rule (replaces "words, never pills"): on a photo a word sits on glass (16 pt corners); on Plum a word stands alone; one filled shape per screen, the Sunflower action; the reason is never filled.
- Named type styles replace numbers at call sites, each tied to a Dynamic Type style: caption 13 (Footnote), meta 15 (Subheadline), body 17 (Body), lead 19 (Title 3), title 22 (Title 2), writing 24 (Title 2), headline 28 (Title 1), display 34 (Large Title), day 120 (Large Title, scaled). Tracking only at 28 and up. SPEC 2.1 reads 28, not 30.
- No Dynamic Type caps and no 80% headline scale. At accessibility sizes the post panel scrolls and drops the snippet; the writing panel takes the full height.

**12. The widget acts (DR-30).** The medium widget shows the current post with Next and Put away (App Intents). Checked in tinted and clear Home Screen modes. Notifications say only the count and the timing ("6 for today. One is tomorrow."), never a name.

**13. Store and icon (DR-1, DR-2, DR-3; Stage 6).** One line everywhere: "Keep it. It comes back to you." Name "Shoebox: It Comes Back" and subtitle "Keep it now. See it on the day." (changes the App Store record: Grok sets them on the 1.2 ship go). Five shots: Today with a bright photo, "Share it. Say why.", the Shoebox, the newsletter dates (with Shoebox Plus), the widget with "A few a day. Then it ends." New icon: a box front with a rim, an open Sunflower lid, three uneven Bone cards (final art from the sketch on the canvas, approved by Graham before it ships).

**14. Docs (DR-31).** SPEC 2.1, 2.4, 2.7 and 5.1, the TodayView comments and the website ("Shoebox 1", "dark mode" alt text) brought in line.

**Out of scope.** Card edges behind the lid (dropped by Graham). Light mode. Any change to how posts are chosen each day.

## 7b. Sharing between people (decisions of November 20, 2026)

- **Syncing one person's devices through iCloud: not planned.** Shoebox is iPhone only, and backups already cover a new phone.
- **A shared family Shoebox, and "one address, two phones" for forwarded mail: both wait for evidence.** SwiftData has no CloudKit sharing, so a shared Shoebox means replacing the storage layer. "One address, two phones" is unverified: it needs the sealed-mail design read and a security review before it is shaped.
- **The evidence:** count the partner feedback emails and App Store reviews asking to share, one per person. At 60 days after 1.2 ships, if there are at least 200 downloads, 10 or more requests means shape sync. Below 200 downloads at 60 days, decide at 200 downloads or 120 days, whichever comes first, with the same 10 (Fable's numbers, with the low-download case added).

## 8. Release decisions (November 2, 2026)

The decisions 1.0 shipped with.

| Decision | Choice |
|---|---|
| Who it's for | Busy parents and working adults, about 28 to 50 |
| Version | 1.0 on the existing record (`MARKETING_VERSION` 1.0.0). Never create a new record or remove the old one |
| Price | Free download. **Shoebox Plus**, a one-time $9.99 lifetime unlock with Restore Purchases, adds the email address (forwarding, newsletter dates, pictures for email posts). The relay mints an address only for a verified purchase |
| Language | English for v1.0 and 1.1. Spanish for Mexico and French for Canada (screens plus reading that language's dates, reasons and newsletters) moved out of 1.1 to a later release (Graham, Nov 20, 2026) |
| First save | Shows on Today the day it is kept (section 3, rules 1 and 6) |
| Empty Today | One welcome post that teaches the moves (section 2.6) |
| Daily limit | Default 10; new and soon-dated posts always join (section 3, rule 1) |
| Mail retention on the relay | 7 days, plus a background refresh that collects mail without opening the app |
| Notification actions | Next and Put away on the notification, in v1.0 |
| AI | On the phone only. No cloud AI and no relay AI fallback in v1.0 |
| Relay | Its own Worker (`relay/app`, `https://api.inmyshoebox.com`). Workers Paid before any launch post, at about 50 Plus users, or on any error |
| Seller and policy | Graham DeNoyer as an individual. Support mail reaches Graham's Gmail under Support/Shoebox |
| Storefronts | v1.0: United States, Canada, Mexico, United Kingdom, Australia, New Zealand. No EU (the trader rule would publish a home address). Future countries are not added automatically |
| Repo | Private, fresh history from November 15, 2026 |
| Small Business Program | Submitted November 2 |

## 9. Shoebox Plus

- One non-consumable in-app purchase, $9.99, bought once and restored on any phone with the same Apple Account.
- Without it: everything except getting a Shoebox email address. With it: the address, newsletter dates and pictures for email posts.
- Settings › Email shows "Get your address with Shoebox Plus" until bought, with "One payment. No subscription." under it; Settings gets **Restore purchases** as a quiet word.
- Family Sharing is on (decided November 15). The purchase display name is "Shoebox Plus (one-time)".
- The phone sends the signed purchase to the relay when it asks for an address; the relay checks it before minting.
- Offered in Settings from the first day (decided November 19, 1.0.1; it was after the first week). Never in the first run and never by a prompt on Today. A later quiet row on Today's end screen waits for the 30-day check: add it if two or more people ask where email is, or if fewer than 2 in 100 first-time downloads buy Plus once there are 100.
- **TestFlight and App Review get it free** (decided November 5). When StoreKit verifies the install came from the App Store sandbox, Settings › Email offers the first name and Get address at once, with no purchase. The phone sends the signed app transaction (`AppTransaction`) as `beta`; the relay accepts it only for this app and only in Sandbox, up to five phones per Apple Account. "Buy Shoebox Plus" stays as a quiet second row so App Review can find the purchase. The same build on the App Store reads Production, so the free path ends at launch with no code change. Testers' addresses keep working after launch; collecting is never gated.

## 10. How we work

- **The model for each step.** Graham picks it: Opus for feel, data safety and judgment; Sonnet for building and shipping. Name the next step's model at every handoff.
- **Shipping.** Merge and ship only on Graham's go-ahead. Claude opens and merges pull requests itself, on branches, never on `main`.
- **Submit for Review.** Graham presses it. TestFlight uploads follow the go-ahead to ship. Push `main` to the `testflight` branch; tests run first, and build numbers are 2000 + run number x 10 + attempt (the archive's last build was 1691).
- **Irreversible steps.** Submit, publish, delete and deploy go first in any handoff and stand out.
- **Writing.** Plain and compact. No em-dashes. No military metaphors in published text.
- **Checks.** Iterate fast: batch changes, build once when Graham asks. CI screenshots only when they're worth it: put `[screens]` in a commit message, then read the `ci-screens` branch.
