import SwiftData
import SwiftUI
import UIKit

struct Toast: Identifiable {
    let id = UUID()
    let text: String
    /// Nil when there is nothing to undo.
    let undo: (() -> Void)?
}

/// A post being read. Wraps the save so the full-screen cover has a stable identity: the same post opened twice
/// (a double tap) is the same item, so SwiftUI does not present a second cover over the first.
struct OpenedPost: Identifiable {
    var id: UUID { save.id }
    let save: Save
}

/// Today: one post at a time, full screen.
/// Swipe up past 100 pt: Later. The post comes back on its skip backoff, or on the next of its event's mornings.
/// Going through the Shoebox is its own walk: there a swipe up only shows the next post.
/// Pull down past 160 pt: Done. The lid tips open as you cross; let go and the post drops in. Later and Done are also
/// buttons above the lid.
/// Swipe left (clearly sideways): Delete shows beside it; a tap on Delete deletes, never the swipe alone.
/// A quick tap opens it. Press and hold for Later, Done, Add to Calendar, Share and Delete.
struct TodayView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @Query(sort: \Save.createdAt) private var all: [Save]

    @State private var pickIds: [String] = Prefs.pickIds
    /// How far the Shoebox sheet is out from behind the box: 0 hidden, 1 fully open. It follows the thumb.
    @State private var pull = BoxPull()
    @GestureState private var pulling = false
    @State private var showSettings = false
    @State private var showAdd = false
    @State private var opened: OpenedPost?
    @State private var toast: Toast?
    /// "Go through your Shoebox": the posts still to look at, all of them in order, and the ones already looked at.
    /// Its own walk, apart from the day's stack: a flick up only shows the next one and changes no dates.
    @State private var browseIds: [UUID] = []
    @State private var browseAll: [UUID] = []
    @State private var browsedIds: Set<UUID> = []

    // The gesture
    @State private var drag: CGFloat = 0
    @State private var dragStart = Clock.now
    @State private var dragging = false
    @State private var crossed = 0          // 1 past Next, -1 past Put away
    @State private var fly: CGFloat = 0
    @State private var flyScale: CGFloat = 1
    @State private var flyOpacity: Double = 1
    @State private var busy = false
    @State private var bump = 0
    @State private var backfilling = false
    /// The next post rises out of the lid after a flick up: 1 while it waits down at the lid, 0 once risen.
    @State private var rise: CGFloat = 0
    /// After Done the next post fades in where it is, instead of rising.
    @State private var risesFromLid = true
    /// Swipe left: the post slides aside and Delete shows beside it. 0 closed, -deleteWidth open.
    @State private var slide: CGFloat = 0
    @State private var slideStart: CGFloat = 0
    /// This drag's direction, settled once it has moved: true sideways (Delete), false up or down, nil not yet.
    @State private var sideways: Bool?
    @State private var revealed = false
    /// The welcome post (SPEC 2.6, 1.0.1 item C) has been moved once, or this install has kept something.
    @State private var welcomeSeen = Prefs.welcomeSeen
    /// After time away: one card first, saying what came back and what passed (GD-15).
    @State private var away: AwayReport?
    /// The opening Coming up card has been flicked past today.
    @State private var comingUpSeen = false
    @State private var askNotify = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let rules = TodayRules()
    private let actions = SaveActions()
    private let planner = LaterPlanner()

    static let upDistance: CGFloat = 100
    /// The least a fast flick up must travel to count as Next.
    static let flickMin: CGFloat = 36
    static let downDistance: CGFloat = 160
    static let deleteWidth: CGFloat = 112
    static let stripHeight: CGFloat = 120
    /// How far the lid sits below the top of the strip, and how far above the Shoebox sheet's top edge it rides.
    static let lidTop: CGFloat = 8
    static let sheetLidRise: CGFloat = 34

    private var now: Date { Clock.now }
    private var queue: [Save] {
        let walk = browseQueue
        return walk.isEmpty ? rules.today(all, ids: pickIds, now: now) : walk
    }
    /// What is left of "Go through your Shoebox". Empty when it is not running.
    private var browseQueue: [Save] {
        guard !browseIds.isEmpty else { return [] }
        let byId = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return browseIds.compactMap { byId[$0] }.filter { $0.deletedAt == nil && $0.status != .kept }
    }
    private var browsing: Bool { !browseQueue.isEmpty }
    /// Which one is showing, counted from the first, so one marked Done elsewhere never moves the others.
    private var browsePlace: Int { (browseQueue.first.flatMap { browseAll.firstIndex(of: $0.id) } ?? 0) + 1 }
    /// At the day's end: posts not seen today and not yet gone through.
    private var browsable: [Save] {
        rules.library(all, now: now).filter { s in
            if browsedIds.contains(s.id) { return false }
            guard let seen = s.seenOn else { return true }
            return !Calendar.current.isDate(seen, inSameDayAs: now)
        }
    }
    /// Everything in the Shoebox that is not put away.
    private var boxCount: Int { rules.library(all, now: now).count }
    private var anyKept: Bool { all.contains { $0.deletedAt == nil } }
    /// Nothing ever kept: one welcome post teaches the moves by doing them once. Not a save.
    private var showWelcome: Bool { all.isEmpty && !welcomeSeen && browseIds.isEmpty }
    static let welcomeID = UUID(uuidString: "5E1C0DE0-0000-4000-8000-000000000001")!
    /// Square at rest, rounding as it lifts and squaring again as it settles, so a corner never snaps.
    private var corner: CGFloat { min(44, max(44 * rise, abs(drag + fly) * 1.5)) }
    /// Upcoming dated posts for the opening Coming up card.
    private var comingUpPosts: [Save] {
        let start = Calendar.current.startOfDay(for: now)
        return rules.library(all, now: now).filter { s in
            guard let day = s.eventDate else { return false }
            return day >= start
        }
    }
    private var showComingUp: Bool {
        !comingUpSeen && !comingUpPosts.isEmpty && !browsing && away == nil && pull.progress < 0.98
    }

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom
            ZStack {
                Theme.ground.ignoresSafeArea()

                if let report = away, pull.progress < 0.98 {
                    awayCard(report, geo)
                        .accessibilityIdentifier("today.away")
                    topBar(onPhoto: false)
                } else if showComingUp {
                    ComingUpCard(posts: comingUpPosts, now: now, insets: geo.safeAreaInsets,
                                 bottomRoom: Self.stripHeight + 4, remaining: queue.count,
                                 onOpen: { opened = OpenedPost(save: $0) },
                                 onCalendar: { CalendarAdd.present(for: $0) },
                                 onNext: { withAnimation(.snappy) { comingUpSeen = true } })
                        .contentShape(Rectangle())
                        .offset(y: resisted(drag) + fly)
                        .gesture(comingUpGesture(height: height))
                    topBar(onPhoto: false)
                } else if let current = queue.first {
                    // Nothing shows behind the post while it moves: the next one arrives once, when this one has gone.
                    card(current, geo)
                        // Touches only where the post is seen: its photo can reach past the edge it is clipped to.
                        .contentShape(Rectangle())
                        .scaleEffect(cardScale * (rising ? 1 - 0.08 * rise : 1), anchor: .bottom)
                        .offset(x: slide, y: resisted(drag) + fly + (rising ? 180 * rise : 0))
                        .opacity(flyOpacity * (1 - Double(rise)))
                        .id(current.id)
                        .gesture(cardGesture(current, height: height, width: geo.size.width))
                        .accessibilityElement(children: .combine)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityHint("Opens this post")
                        .accessibilityAction(named: browsing ? "Next" : "Later") { goNext(current, height: height) }
                        .accessibilityAction(named: "Done") { goAway(current, height: height) }
                        .accessibilityAction(named: "Delete") { swipeDelete(current, width: geo.size.width) }
                        .onChange(of: current.id) { slide = 0; revealed = false }
                        .task(id: current.id) { await enrichAhead() }
                        .accessibilityHidden(pull.progress >= 0.98)
                    // Above the post, so a tap on Delete is Delete's (beneath it, the post took the tap).
                    if slide < 0 {
                        deleteWord(current, width: geo.size.width)
                    }
                    hints
                    topBar(onPhoto: current.imageData != nil && (current.imageSource != "stock" || Prefs.stockPictures))
                        .accessibilityHidden(pull.progress >= 0.98)
                    laterDoneBar(current, height: height, width: geo.size.width)
                        .accessibilityHidden(pull.progress >= 0.98)
                } else if showWelcome {
                    welcomeCard(geo)
                        .contentShape(Rectangle())
                        .scaleEffect(cardScale * (rising ? 1 - 0.08 * rise : 1), anchor: .bottom)
                        .offset(y: resisted(drag) + fly + (rising ? 180 * rise : 0))
                        .opacity(flyOpacity * (1 - Double(rise)))
                        .gesture(welcomeGesture(height: height))
                        .accessibilityElement(children: .combine)
                        .accessibilityAction(named: "Later") { welcomeMove(up: true, height: height) }
                        .accessibilityAction(named: "Done") { welcomeMove(up: false, height: height) }
                        .accessibilityIdentifier("today.welcome")
                        .accessibilityHidden(pull.progress >= 0.98)
                    hints
                    topBar(onPhoto: true)
                        .accessibilityHidden(pull.progress >= 0.98)
                    welcomeActions(height: height)
                } else {
                    // Open, the Shoebox covers Today: Today's words step out of VoiceOver's way.
                    Group {
                        stopScreen
                        newLow
                    }
                    .accessibilityHidden(pull.progress >= 0.98)
                }

                // The Shoebox slides out from behind the box, at the pace of the thumb.
                if pull.mounted {
                    // A tap above the sheet does nothing (a thumb reaching for Settings lands here); a drag closes it.
                    BoxDim(pull: pull)
                        .gesture(boxPull(height: height, top: geo.safeAreaInsets.top))
                    boxSheet(height: height, top: geo.safeAreaInsets.top)
                        // Closed, the sheet is unseen and must be unheard (UX audit: VoiceOver could reach every row).
                        .accessibilityHidden(pull.progress <= 0.02 && !pull.dragging)
                }

                glass
                    .modifier(BoxStripFade(pull: pull))

                strip
                    .modifier(BoxStripFade(pull: pull))
                    .gesture(boxPull(height: height, top: geo.safeAreaInsets.top))

                if let toast {
                    toastView(toast, aboveNew: queue.isEmpty)
                }
            }
        }
        .onAppear {
            refreshPick()
            showScreenForScreenshots()
            // Build the Shoebox sheet once, out of sight, so the first pull has nothing to build.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { pull.mounted = true }
            Task { try? await Task.sleep(for: .seconds(3)); await backfillPictures() }
        }
        .onChange(of: pulling) { _, now in
            // A drag the system cancelled (an edge swipe, a call) never ends: settle where it stopped.
            if !now && pull.dragging {
                pull.dragging = false
                settleBox(open: pull.progress > 0.5)
            }
        }
        .onChange(of: phase) { _, p in if p == .active { refreshPick(); Task { await backfillPictures() } } }
        .onChange(of: all.count) { _, _ in refreshPick() }
        .onChange(of: Router.shared.pending) { _, link in follow(link) }
        .task { follow(Router.shared.pending) }
        // Nothing shows behind a post, so the next one is made ready out of sight.
        .task(id: queue.prefix(2).map { "\($0.id)-\($0.imageData?.count ?? 0)" }) {
            for post in queue.prefix(2) {
                guard !Task.isCancelled, let data = post.imageData else { continue }
                await PhotoCache.warm(id: post.id, data: data)
            }
        }
        .fullScreenCover(item: $opened) { item in
            let save = item.save
            OpenedView(
                save: save,
                onClose: { opened = nil },
                onNotNow: { opened = nil; notNow(save) },
                onPutAway: { opened = nil; putAway(save) },
                onBringBack: { opened = nil; bringBack(save) },
                onDelete: { opened = nil; deleteSave(save) }
            )
        }
        .sheet(isPresented: $showAdd) {
            AddSheet(onKept: showKept)
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $askNotify) {
            NotifyAskSheet {
                askNotify = false
            }
        }
    }

    // MARK: The Shoebox sheet

    private static let boxSpring = Animation.spring(response: 0.32, dampingFraction: 0.9)

    /// Where the top of the sheet sits: hidden behind the box, and fully open just under the status bar.
    private func boxTops(_ height: CGFloat, _ top: CGFloat) -> (closed: CGFloat, open: CGFloat) {
        (height - Self.stripHeight + Self.lidTop + Self.sheetLidRise, top + 48)
    }

    private func boxSheet(height: CGFloat, top: CGFloat) -> some View {
        let tops = boxTops(height, top)
        let drag = boxPull(height: height, top: top)
        // On the header the drag must travel further before it takes over, so a tap on Today or Settings
        // that wobbles a few points is still a tap.
        let headerDrag = boxPull(height: height, top: top, minimum: 30)
        return ZStack(alignment: .top) {
            GlassSheet {
                VStack(spacing: 0) {
                    // Room for the open lid along the top edge. The whole top of the Shoebox pulls too.
                    Color.clear.frame(height: 12)
                    BoxView(planner: planner, pull: pull, otherPostOpen: opened != nil, onClose: { endBrowsing(); closeBox() }, onBringBack: { bringBack($0) },
                            onBrowse: { startBrowsing(rules.library(all, now: now)); closeBox() }, onSettings: { showSettings = true },
                            onHandOff: { if toast == nil { show($0) } },
                            pullGesture: AnyGesture(headerDrag.map { _ in () }))
                }
                .frame(height: height - tops.open)
            }
            .frame(height: height - tops.open)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: Metrics.sheetRadius, topTrailingRadius: Metrics.sheetRadius, style: .continuous))

            // The open lid along the sheet's top edge, where a grab handle would be. Pull it down to close; a tap does nothing.
            BoxSheetLid(pull: pull, onClose: { closeBox() })
                .padding(.horizontal, BoxLid.inset)
                .offset(y: -Self.sheetLidRise)
                .contentShape(Rectangle())
                .gesture(drag)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .modifier(BoxSheetFade(pull: pull))
        .modifier(BoxSheetOffset(pull: pull, closed: tops.closed, open: tops.open))
        .ignoresSafeArea()
    }

    /// One drag opens and closes the sheet: it follows the thumb one to one, and on release it settles open
    /// or closed by where it is and how fast you were going. Measured on the screen, not on the sheet, because
    /// the sheet moves under the finger and its own measure would shrink as it follows.
    private func boxPull(height: CGFloat, top: CGFloat, minimum: CGFloat = 4) -> some Gesture {
        let tops = boxTops(height, top)
        let travel = max(1, tops.closed - tops.open)
        return DragGesture(minimumDistance: minimum, coordinateSpace: .global)
            .updating($pulling) { _, state, _ in state = true }
            .onChanged { v in
                if !pull.dragging { pull.dragging = true; pull.start = pull.progress; pull.mounted = true }
                pull.progress = min(1, max(0, pull.start - v.translation.height / travel))
            }
            .onEnded { v in
                pull.dragging = false
                let predicted = pull.start - v.predictedEndTranslation.height / travel
                settleBox(open: predicted > 0.5)
            }
    }

    private func openBox() {
        pull.mounted = true
        settleBox(open: true)
    }

    private func closeBox() { settleBox(open: false) }

    private func settleBox(open: Bool) {
        if open { UIImpactFeedbackGenerator(style: .soft).impactOccurred() } else { pull.closedTick += 1 }
        withAnimation(Self.boxSpring) { pull.progress = open ? 1 : 0 }
    }

    // MARK: Layout

    /// A full-screen post. Square while it rests, rounded while it moves, like a card lifted off the stack.
    private func card(_ save: Save, _ geo: GeometryProxy) -> some View {
        PostCard(save: save, now: now, insets: geo.safeAreaInsets, bottomRoom: Self.stripHeight + 72,
                 stillWantThis: save.eventDate == nil && SkipLog.shared.count(save.id) >= 3,
                 looking: browsing,
                 waitsItsTurn: rules.isOnToday(save, now: now) && !pickIds.contains(save.id.uuidString))
            .ignoresSafeArea()
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .ignoresSafeArea()
    }

    private var rising: Bool { risesFromLid && !reduceMotion }

    private var cardScale: CGFloat {
        let pull = drag > 0 ? 1 - min(0.06, drag / Self.downDistance * 0.06) : 1
        return pull * flyScale
    }

    private func topBar(onPhoto: Bool) -> some View {
        VStack {
            HStack {
                if browsing {
                    // The way out of going through the Shoebox, where + New sits on Today.
                    Button { withAnimation(.snappy) { endBrowsing() } } label: {
                        Label("Today", systemImage: "chevron.left")
                            .typeRole(.body, weight: .medium)
                            .frame(minWidth: 88, minHeight: Metrics.touchMin, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to Today")
                    .accessibilityIdentifier("today.browse.end")
                } else {
                    Button { showAdd = true } label: {
                        Label("New", systemImage: "plus")
                            .typeRole(.body, weight: .medium)
                            .frame(minWidth: 88, minHeight: Metrics.touchMin, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Keep something new")
                }
                Spacer()
                if browsing {
                    Text("Shoebox, \(browsePlace) of \(browseAll.count)")
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .typeRole(.meta)
                        .monospacedDigit()
                        .opacity(0.92)
                        .accessibilityIdentifier("today.counter")
                } else if showComingUp {
                    Text("Today")
                        .typeRole(.meta)
                        .opacity(0.92)
                } else if !queue.isEmpty {
                    Text("\(max(1, pickIds.count - queue.count + 1)) of \(pickIds.count)")
                        .typeRole(.meta)
                        .monospacedDigit()
                        .opacity(0.92)
                        .accessibilityIdentifier("today.counter")
                }
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                        .typeRole(.body, weight: .medium)
                        .frame(minWidth: Metrics.touchMin, minHeight: Metrics.touchMin, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("today.settings")
            }
            .foregroundStyle(onPhoto ? Theme.onPhoto : Theme.ink)
            .shadow(color: onPhoto ? Theme.shade.opacity(0.35) : .clear, radius: 6)
            .padding(.horizontal, 24)
            .padding(.top, 4)
            .opacity(drag > 0 ? max(0.35, 1 - drag / Self.downDistance) : 1)
            Spacer()
        }
    }

    /// "Later" fades in as the post moves up, bold once it is far enough.
    private var hints: some View {
        let up = max(0, -drag) / Self.upDistance
        return VStack {
            hint(browsing ? "Next" : "Later", progress: up).padding(.top, 64)
            Spacer()
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func welcomeActions(height: CGFloat) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 12) {
                Button { welcomeMove(up: true, height: height) } label: {
                    Label("Later", systemImage: "clock")
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.card, in: Capsule())
                }
                .buttonStyle(.plain)
                Button { welcomeMove(up: false, height: height) } label: {
                    Label("Done", systemImage: "checkmark")
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.lidInk)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.sunflower, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, Self.stripHeight + 8)
        }
    }

    /// Permanent Later and Done, sitting cleanly above the slanted lid.
    /// A swipe can start on these buttons: a drag past 16 pt moves the card, a tap still presses the button.
    private func laterDoneBar(_ save: Save, height: CGFloat, width: CGFloat) -> some View {
        VStack {
            Spacer()
            HStack(spacing: 12) {
                Button { goNext(save, height: height) } label: {
                    Label(browsing ? "Next" : "Later", systemImage: browsing ? "chevron.up" : "clock")
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.card, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.later")
                Button { goAway(save, height: height) } label: {
                    Label("Done", systemImage: "checkmark")
                        .typeRole(.body, weight: .semibold)
                        .foregroundStyle(Theme.lidInk)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.sunflower, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.done")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, Self.stripHeight + 8)
        }
        .highPriorityGesture(cardGesture(save, height: height, width: width, minimumDistance: 16))
        .contextMenu {
            Button(browsing ? "Next" : "Later") { goNext(save, height: height) }
            Button("Done") { goAway(save, height: height) }
            if save.eventDate != nil {
                Button("Add to Calendar") { CalendarAdd.present(for: save) }
            }
            ShareLink(item: save.shareText) { Text("Share") }
            Button("Delete", role: .destructive) { swipeDelete(save, width: 390) }
        }
    }

    private func comingUpGesture(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { v in
                guard !busy, pull.progress < 0.02 else { return }
                if v.translation.height < 0 { drag = v.translation.height }
            }
            .onEnded { v in
                if v.translation.height <= -Self.upDistance || v.predictedEndTranslation.height <= -Self.upDistance {
                    withAnimation(.snappy) { comingUpSeen = true; drag = 0 }
                } else {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.72)) { drag = 0 }
                }
            }
    }

    private func hint(_ text: String, progress p: CGFloat) -> some View {
        Text(text)
            .scaledFont(size: 15, weight: p >= 1 ? .bold : .medium)
            .foregroundStyle(Theme.onPhoto)
            .shadow(color: Theme.shade.opacity(0.45), radius: 6)
            .opacity(p <= 0 ? 0 : (p >= 1 ? 1 : 0.2 + 0.5 * p))
    }

    /// The glass the box rises out of (SPEC 2.2): the lower 360 pt of the screen, clear at the top and nearly solid at the
    /// bottom edge. It shakes with the lid.
    private var glass: some View {
        VStack(spacing: 0) {
            Spacer()
            BoxGlass()
                .padding(.horizontal, -10)
                .keyframeAnimator(initialValue: BoxShake(), trigger: reduceMotion ? 0 : bump) { content, v in
                    content.offset(x: v.dx)
                } keyframes: { _ in boxShakeKeyframes }
        }
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
    }

    /// Your Shoebox, across the bottom: the Sunflower lid on the glass, with the count under it. The lid leans a little
    /// when a post is pulled down, and tips open with a glow once it is far enough to drop in. The glass and lid rattle
    /// when a post is flicked away or dropped in. Tap the box or pull it up to open the Shoebox.
    private var strip: some View {
        let ready = crossed == -1
        let leaning = drag > 40 && !ready
        return VStack(spacing: 0) {
            Spacer()
            ZStack(alignment: .top) {
                HStack(alignment: .center, spacing: 12) {
                    // The drop hint, or what is in the box ("7 in your Shoebox"), never both at once so neither clips.
                    if ready {
                        Text("Let go to put it away")
                            .scaledFont(size: 17, weight: .semibold)
                            .foregroundStyle(Theme.lid)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Spacer()
                    } else {
                        Spacer()
                        Text(TodayRules.boxLine(boxCount))
                            .scaledFont(size: 17)
                            .monospacedDigit()
                            .foregroundStyle(Theme.boxText.opacity(0.85))
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, Self.lidTop + BoxLid.height + 14)
                .animation(.snappy, value: ready)
                BoxLid(extraAngle: ready ? 5 : (leaning ? 1.5 : 0), glowing: ready)
                    .padding(.horizontal, BoxLid.inset)
                    .padding(.top, Self.lidTop)
                    .keyframeAnimator(initialValue: BoxShake(), trigger: reduceMotion ? 0 : bump) { content, v in
                        content.rotationEffect(.degrees(v.angle), anchor: .leading).offset(y: v.lift)
                    } keyframes: { _ in lidShakeKeyframes }
                    // The Shoebox sheet carries its own lid once it starts to move.
                    .modifier(BoxLidHide(pull: pull))
            }
            .frame(height: Self.stripHeight)
            .contentShape(Rectangle())
            .onTapGesture { openBox() }
            .keyframeAnimator(initialValue: BoxShake(), trigger: reduceMotion ? 0 : bump) { content, v in
                content.offset(x: v.dx)
            } keyframes: { _ in boxShakeKeyframes }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel(TodayRules.boxLine(boxCount))
            .accessibilityIdentifier("today.box")
            .accessibilityHint("Opens everything you are not done with")
        }
    }

    @KeyframesBuilder<BoxShake>
    private var boxShakeKeyframes: some Keyframes<BoxShake> {
        KeyframeTrack(\.dx) {
            LinearKeyframe(0, duration: 0.001)
            CubicKeyframe(-4, duration: 0.04)
            CubicKeyframe(4, duration: 0.06)
            CubicKeyframe(-3, duration: 0.06)
            CubicKeyframe(2, duration: 0.06)
            CubicKeyframe(-1, duration: 0.06)
            CubicKeyframe(0, duration: 0.08)
        }
    }

    @KeyframesBuilder<BoxShake>
    private var lidShakeKeyframes: some Keyframes<BoxShake> {
        KeyframeTrack(\.angle) {
            LinearKeyframe(0, duration: 0.001)
            CubicKeyframe(-5, duration: 0.05)
            CubicKeyframe(3, duration: 0.07)
            CubicKeyframe(-3.5, duration: 0.07)
            CubicKeyframe(2, duration: 0.07)
            CubicKeyframe(-1, duration: 0.06)
            CubicKeyframe(0, duration: 0.08)
        }
        KeyframeTrack(\.lift) {
            LinearKeyframe(0, duration: 0.001)
            CubicKeyframe(-5, duration: 0.05)
            CubicKeyframe(0, duration: 0.07)
            CubicKeyframe(-3, duration: 0.07)
            CubicKeyframe(0, duration: 0.07)
            CubicKeyframe(-1, duration: 0.06)
            CubicKeyframe(0, duration: 0.08)
        }
    }

    /// Rattle the box: the lid knocks and the haptics rustle.
    private func rattleBox(strong: Bool, after delay: Double = 0) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            bump += 1
            BoxRattle.play(strong: strong)
        }
    }

    /// The day's end: who we are at the top (the logo, the name and the line), then a message, not a post, with one
    /// choice: keep going through your Shoebox. + New sits low on the right, under the thumb (`newLow`).
    private var stopScreen: some View {
        let more = browsable
        let head: String
        let sub: String
        if !anyKept {
            head = "Nothing kept yet."
            sub = "Share a page to Shoebox from Safari or any app, or tap + New below."
        } else if !pickIds.isEmpty && !more.isEmpty {
            head = "That's \(pickIds.count) for today."
            sub = "Got time? Go through your Shoebox and act on what you like."
        } else if !more.isEmpty {
            head = "That's all for today."
            sub = "Got time? Go through your Shoebox and act on what you like."
        } else {
            head = "That's all for today."
            sub = nextBackText
        }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 0) {
                HStack(spacing: 14) {
                    AppLogo(size: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Shoebox")
                            .scaledFont(size: 22, weight: .bold)
                            .foregroundStyle(Theme.ink)
                        Text("Keep it. It comes back to you.")
                            .scaledFont(size: 15)
                            .foregroundStyle(Theme.quiet)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Shoebox. Keep it. It comes back to you.")
                Spacer(minLength: 12)
                // A quiet word at the top right (1.0.1 item E). The route from the Shoebox stays.
                Button { showSettings = true } label: {
                    Text("Settings")
                        .scaledFont(size: 16, weight: .medium)
                        .foregroundStyle(Theme.quiet)
                        .frame(minWidth: Metrics.touchMin, minHeight: Metrics.touchMin, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("today.settings")
            }
            .padding(.bottom, 88)
            Text(head)
                .scaledFont(size: 22, weight: .semibold)
                .foregroundStyle(Theme.ink)
            Text(sub)
                .scaledFont(size: 16)
                .foregroundStyle(Theme.quiet)
            if !more.isEmpty {
                VStack(spacing: 0) {
                    row("Go through your Shoebox") { startBrowsing(more) }
                }
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
                .padding(.top, 28)
            }
            Spacer()
        }
        .padding(.horizontal, 32)
        .padding(.top, 28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// + New on the day's end screen: low on the right, just above the box, where the right thumb rests.
    /// (On a post it stays at the top, clear of the flick and the words.)
    private var newLow: some View {
        VStack {
            Spacer()
            HStack {
                Spacer()
                Button { showAdd = true } label: {
                    Text("+ New")
                        .scaledFont(size: 17, weight: .semibold)
                        .foregroundStyle(Theme.ink)
                        .frame(minWidth: 88, minHeight: Metrics.touchMin, alignment: .trailing)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Keep something new")
            }
            .padding(.trailing, 24)
            .padding(.bottom, Self.stripHeight + 12)
        }
    }

    private func row(_ text: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(text).scaledFont(size: 17, weight: .medium).foregroundStyle(Theme.ink)
                Spacer()
                Text("\u{203A}").scaledFont(size: 22).foregroundStyle(Theme.quiet)
            }
            .frame(minHeight: 52)
            .contentShape(Rectangle())
            .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        }
        .buttonStyle(.plain)
    }

    private var nextBackText: String {
        guard let next = rules.away(all, now: now).first?.returnDate else { return "Everything is put away." }
        let label = planner.label(for: next, now: now)
        return label == "Tomorrow" ? "Next one back tomorrow." : "Next one back \(label)."
    }

    /// Undo: small, at the right, clear of the post's panel and of the thumb's swipe path. Over a post it sits at the top,
    /// under the count, where the photo is open (above the box it covered the panel's lower edge: UX audit). On the day's
    /// end screen, where there is no post, it sits above + New.
    private func toastView(_ toast: Toast, aboveNew: Bool = false) -> some View {
        UndoSpot(pull: pull, aboveNew: aboveNew,
                 endPadding: Self.stripHeight + 14 + Metrics.touchMin + 8,
                 postPadding: Self.stripHeight + 72) {
            UndoPill(text: toast.text, action: toast.undo == nil ? nil : "Undo") {
                toast.undo?()
                withAnimation(.snappy) { self.toast = nil }
                refreshPick()
            }
        }
        // Over a post it only fades: sliding in, it crossed the post's words.
        .transition(aboveNew ? AnyTransition.opacity.combined(with: .move(edge: .bottom)) : AnyTransition.opacity)
    }

    // MARK: After time away (GD-15)

    /// One card before the day's posts after time away: what came back, what passed, and two words.
    private func awayCard(_ report: AwayReport, _ geo: GeometryProxy) -> some View {
        let insets = geo.safeAreaInsets
        let cameBack = rules.today(all, ids: pickIds, now: now).filter { $0.status == .away }
        let canPutOff = cameBack.count > Prefs.perDay
        return ZStack(alignment: .bottom) {
            PostPhoto(id: Self.welcomeID, data: nil,
                      topClear: insets.top + 64, bottomClear: insets.bottom + Self.stripHeight + 16 + 270)
            VStack(alignment: .leading, spacing: 10) {
                Text(report.headline)
                    .scaledFont(size: 34, weight: .bold)
                    .tracking(-0.6)
                    .foregroundStyle(Theme.onPhoto)
                    .fixedSize(horizontal: false, vertical: true)
                Text(report.line)
                    .scaledFont(size: 17)
                    .foregroundStyle(Theme.onPhoto.opacity(0.95))
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 22) {
                    Button { withAnimation(.snappy) { away = nil } } label: {
                        SurfaceWord(text: report.cameBack > 0 ? "Go through them" : "Go on")
                    }
                    .buttonStyle(.plain)
                    if canPutOff {
                        Button { putOffAWeek(cameBack) } label: { SurfaceWord(text: "Put the rest off a week") }
                            .buttonStyle(.plain)
                    }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .glassEffect(.regular.tint(Theme.shade.opacity(PhotoGrade.none.glassTint)), in: RoundedRectangle(cornerRadius: Metrics.cardRadius, style: .continuous))
            .padding(.horizontal, 12)
            .padding(.bottom, insets.bottom + Self.stripHeight + 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.plumNight)
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
    }

    /// Keeps the day's limit of what came back on Today and moves the rest a week on, with Undo.
    private func putOffAWeek(_ cameBack: [Save]) {
        let before = cameBack.map { ($0, $0.status, $0.returnDate, $0.seenOn) }
        let moved = rules.putOffAWeek(cameBack, keep: Prefs.perDay, now: now)
        try? context.save()
        withAnimation(.snappy) { away = nil }
        refreshPick()
        guard !moved.isEmpty else { return }
        let movedIds = Set(moved.map(\.id))
        show(Toast(text: "\(moved.count) back in a week", undo: {
            for (s, status, back, seen) in before where movedIds.contains(s.id) {
                s.status = status; s.returnDate = back; s.seenOn = seen
            }
            try? context.save()
            // Back on today's pick, as they were.
            var ids = Prefs.pickIds
            for s in moved where !ids.contains(s.id.uuidString) { ids.append(s.id.uuidString) }
            Prefs.pickIds = ids
            pickIds = ids
        }))
    }

    // MARK: The welcome post

    /// The same full-screen card as any post with no photo: Plum lit warm with Sunflower, the words on one glass panel.
    /// No stock picture is looked up for it.
    private func welcomeCard(_ geo: GeometryProxy) -> some View {
        let insets = geo.safeAreaInsets
        return ZStack(alignment: .bottom) {
            PostPhoto(id: Self.welcomeID, data: nil,
                      topClear: insets.top + 64, bottomClear: insets.bottom + Self.stripHeight + 72 + 16 + 220)
            VStack(alignment: .leading, spacing: 8) {
                Text("Flick up for later. Pull down when it's done.")
                    .typeRole(.display, weight: .bold)
                    .tracking(-0.6)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Or tap Later and Done below. This one is only for practice.")
                    .typeRole(.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .glassEffect(.regular.tint(Theme.shade.opacity(PhotoGrade.none.glassTint)), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .padding(.horizontal, 12)
            // Clear of Later and Done, like any post.
            .padding(.bottom, insets.bottom + Self.stripHeight + 72 + 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.ground)
        .ignoresSafeArea()
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .ignoresSafeArea()
    }

    /// Up and down only. A swipe left and a tap do nothing on the welcome post.
    private func welcomeGesture(height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { v in
                guard !busy, pull.progress < 0.02 else { return }
                if !dragging { dragging = true; dragStart = Clock.now }
                let dx = v.translation.width, dy = v.translation.height
                guard abs(dy) >= 6, abs(dy) >= abs(dx) else { return }
                drag = dy
                let c = -dy >= Self.upDistance ? 1 : (dy >= Self.downDistance ? -1 : 0)
                if c != crossed {
                    if c != 0 { UISelectionFeedbackGenerator().selectionChanged() }
                    crossed = c
                }
            }
            .onEnded { _ in
                guard !busy else { return }
                dragging = false
                crossed = 0
                if drag <= -Self.upDistance { welcomeMove(up: true, height: height) }
                else if drag >= Self.downDistance { welcomeMove(up: false, height: height) }
                else { withAnimation(.spring(response: 0.4, dampingFraction: 0.72)) { drag = 0 } }
            }
    }

    /// The move's usual feel (tick, rattle, drop), then Undo for 5 seconds. After that it never comes back.
    private func welcomeMove(up: Bool, height: CGFloat) {
        guard !busy else { return }
        if up {
            rattleBox(strong: false)
        } else {
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            rattleBox(strong: true, after: 0.18)
        }
        flyOff(up: up, height: height) {
            welcomeSeen = true
            Prefs.welcomeSeen = true
            show(Toast(text: up ? "Later" : "Done", undo: { welcomeSeen = false; Prefs.welcomeSeen = false }))
        }
    }

    /// + New kept something: "Kept" with where it went, and Undo for 5 seconds, as the share sheet says it (item D).
    /// Undo takes the new posts out again, as if Keep had not been tapped.
    private func showKept(_ saves: [Save]) {
        guard let first = saves.first else { return }
        refreshPick()
        show(Toast(text: "Kept. " + ReturnLine.kept(first, now: now), undo: {
            for s in saves { context.delete(s) }
            try? context.save()
            WidgetFeed.update(context)
        }))
        if !Prefs.notificationsOn && Prefs.askedNotifyAfterSave == false {
            Prefs.askedNotifyAfterSave = true
            askNotify = true
        }
    }

    // MARK: The gesture

    private func resisted(_ v: CGFloat) -> CGFloat {
        let a = abs(v)
        let s: CGFloat = v < 0 ? -1 : 1
        return s * (a <= 40 ? a : 40 + (a - 40) * 0.5)
    }

    private func cardGesture(_ current: Save, height: CGFloat, width: CGFloat, minimumDistance: CGFloat = 0) -> some Gesture {
        DragGesture(minimumDistance: minimumDistance)
            .onChanged { v in
                // The Shoebox is out over the post: the post takes no moves until it is closed.
                guard !busy, pull.progress < 0.02 else { return }
                if !dragging { dragging = true; dragStart = Clock.now; sideways = nil; slideStart = slide }
                let dx = v.translation.width, dy = v.translation.height
                if abs(dy) < 6 && abs(dx) < 6 { return }
                // Settled once: clearly sideways (wider than tall by half again) is Delete, so a loose flick up or
                // pull down still does Next or Put away. Leftward opens it; once open, either way moves it.
                if sideways == nil { sideways = abs(dx) > abs(dy) * 1.5 && (dx < 0 || slideStart < 0) }
                if sideways == true {
                    let x = min(0, slideStart + dx)
                    slide = x >= -Self.deleteWidth ? x : -Self.deleteWidth + (x + Self.deleteWidth) * 0.35
                    let shown = slide <= -Self.deleteWidth * 0.6
                    if shown != revealed {
                        revealed = shown
                        if shown { UISelectionFeedbackGenerator().selectionChanged() }
                    }
                    return
                }
                // Open, up and down wait until it is closed again.
                if slideStart < 0 { return }
                drag = dy
                let c = -dy >= Self.upDistance ? 1 : (dy >= Self.downDistance ? -1 : 0)
                if c != crossed {
                    if c != 0 { UISelectionFeedbackGenerator().selectionChanged() }
                    crossed = c
                }
            }
            .onEnded { v in
                guard !busy else { return }
                if pull.progress >= 0.02 && !dragging { return }
                dragging = false
                crossed = 0
                let wasSideways = sideways == true
                sideways = nil
                if wasSideways {
                    // Never deletes on its own: it stays open until Delete is tapped.
                    let open = slideStart + v.predictedEndTranslation.width <= -Self.deleteWidth * 0.5
                    revealed = open
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) { slide = open ? -Self.deleteWidth : 0 }
                    return
                }
                // Open: a tap or any other move closes it.
                if slideStart < 0 || slide < 0 {
                    revealed = false
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) { slide = 0; drag = 0 }
                    return
                }
                let dy = v.translation.height
                let moved = abs(dy) >= 6 || abs(v.translation.width) >= 6
                if !moved && Clock.now.timeIntervalSince(dragStart) < 0.35 {
                    drag = 0
                    if opened == nil { opened = OpenedPost(save: current) }
                    return
                }
                // A short, fast flick counts: Next looks at where the throw would end, as the box pull does (GD-26).
                // Done needs the full pull, because it ends the post's day: the lid tips open with a glow as you cross,
                // and the post drops in when you let go.
                if dy <= -Self.upDistance || (dy <= -Self.flickMin && v.predictedEndTranslation.height <= -Self.upDistance * 1.6) {
                    goNext(current, height: height)
                }
                else if dy >= Self.downDistance { goAway(current, height: height) }
                else { withAnimation(.spring(response: 0.4, dampingFraction: 0.72)) { drag = 0 } }
            }
    }

    /// Delete, beside the post once it is swiped left: the one place Brick is used on Today. It grows with an
    /// overswipe and as the post leaves, but only a tap deletes.
    private func deleteWord(_ save: Save, width: CGFloat) -> some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            Button { swipeDelete(save, width: width) } label: {
                Text("Delete")
                    .scaledFont(size: 17, weight: .semibold)
                    .foregroundStyle(Theme.bone)
                    .frame(width: max(Self.deleteWidth, -slide))
                    .frame(maxHeight: .infinity)
                    .background(Theme.brick)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // VoiceOver deletes from the post itself ("Delete" in its actions). The audit finds it by this handle.
            .accessibilityIdentifier("today.delete")
        }
        .ignoresSafeArea()
        .opacity(min(1, Double(-slide / Self.deleteWidth)))
    }

    /// Deletes the post from Today: it slides off to the left, the next one is there, and Undo shows for 5 seconds.
    private func swipeDelete(_ save: Save, width: CGFloat) {
        guard !busy else { return }
        busy = true
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
        withAnimation(.easeIn(duration: 0.25)) { slide = -width * 1.1; flyOpacity = 0 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            deleteSave(save)
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { slide = 0; drag = 0; flyOpacity = 1; revealed = false }
            busy = false
        }
    }

    /// Flies the post off, then makes the change and brings the next one in.
    private func flyOff(up: Bool, height: CGFloat, then change: @escaping () -> Void) {
        busy = true
        withAnimation(.easeIn(duration: 0.3)) {
            if up {
                fly = -height * 1.1
            } else {
                fly = height * 0.6
                flyScale = 0.9
            }
            flyOpacity = 0
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            change()
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                drag = 0; fly = 0; flyScale = 1; flyOpacity = 1
                // Up: the next post waits down at the lid, then rises out of it, once. Done: it fades in where it is.
                rise = 1
                risesFromLid = up
            }
            busy = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03) {
                withAnimation(rising ? .spring(response: 0.42, dampingFraction: 0.82) : .easeOut(duration: 0.25)) { rise = 0 }
            }
        }
    }

    private func goNext(_ save: Save, height: CGFloat) {
        rattleBox(strong: false)
        flyOff(up: true, height: height) { if browsing { lookedAt(save) } else { notNow(save) } }
    }

    private func goAway(_ save: Save, height: CGFloat) {
        // Set down firmly, then it fades away.
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        rattleBox(strong: true, after: 0.18)
        flyOff(up: false, height: height) { putAway(save) }
    }

    // MARK: Actions

    private func perform(_ text: String, on save: Save, _ change: (Save) -> Void) {
        perform(on: save) { change($0); return text }
    }

    /// Makes the change, keeps it, and shows Undo for 5 seconds. The change returns the words for the message.
    private func perform(on save: Save, _ change: (Save) -> String) {
        let place = browseIds.firstIndex(of: save.id)
        if let place {
            browseIds.remove(at: place)
            browsedIds.insert(save.id)
        }
        let snapshot = SaveSnapshot(save)
        let text = change(save)
        try? context.save()
        WidgetFeed.update(context)
        show(Toast(text: text, undo: {
            snapshot.restore(save)
            try? context.save()
            WidgetFeed.update(context)
            // Still going through the Shoebox, or that was its last post: back where it was.
            if let place, !browseAll.isEmpty, browsedIds.contains(save.id) {
                browseIds.insert(save.id, at: min(place, browseIds.count))
                browsedIds.remove(save.id)
            }
        }))
    }

    /// Shows Undo for 5 seconds.
    private func show(_ new: Toast) {
        withAnimation(.snappy) { toast = new }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(5))
            if toast?.id == new.id { withAnimation { toast = nil } }
        }
    }

    /// Next: back when your why says (a weekday, the weekend, tonight), else tomorrow.
    /// Dated posts keep their own schedule of reminders.
    private func notNow(_ save: Save) {
        perform(on: save) { actions.next($0, planner: planner, now: now) }
    }

    /// Delete: gone from every list, kept in backups, and Undo for 5 seconds.
    private func deleteSave(_ save: Save) {
        perform("Deleted", on: save) { actions.letGo($0, now: now) }
    }

    /// Into the box: done, kept and searchable.
    private func putAway(_ save: Save) {
        perform("Done", on: save) { actions.done($0, now: now) }
    }

    private func bringBack(_ save: Save) {
        closeBox()
        perform("Back on Today", on: save) { actions.bringBack($0, now: now) }
        var ids = Prefs.pickIds.filter { $0 != save.id.uuidString }
        ids.insert(save.id.uuidString, at: 0)
        Prefs.pickIds = ids
        Prefs.pickDay = rules.dayKey(now)
        pickIds = ids
    }

    /// Go through your Shoebox: these posts, one at a time, as a walk of its own. What is due soonest comes first.
    private func startBrowsing(_ posts: [Save]) {
        guard !posts.isEmpty else { return }
        browseIds = posts.map(\.id)
        browseAll = browseIds
        away = nil
        toast = nil
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Looked at and passed by: on to the next one. The post itself does not change.
    private func lookedAt(_ save: Save) {
        browseIds.removeAll { $0 == save.id }
        browsedIds.insert(save.id)
        if browseQueue.isEmpty {
            endBrowsing()
            show(Toast(text: "That was the last one", undo: nil))
        }
    }

    private func endBrowsing() {
        browseIds = []
        browseAll = []
        slide = 0
        revealed = false
    }

    // MARK: The day's pick

    private func refreshPick() {
        if !all.isEmpty && !welcomeSeen { welcomeSeen = true; Prefs.welcomeSeen = true }
        backfillDates()
        let passed = rules.retirePast(all, now: now)
        let mended = rules.mendMissedDays(all, now: now)
        if passed + mended > 0 { try? context.save() }
        let ids = rules.pick(all, now: now, previousDay: Prefs.pickDay, previousIds: Prefs.pickIds, perDay: Prefs.perDay)
        Prefs.pickDay = rules.dayKey(now)
        Prefs.pickIds = ids
        if ids != pickIds { pickIds = ids }
        // The first look at Today on a new day: after time away, say what happened, once.
        if Prefs.lastOpenDay != rules.dayKey(now) {
            comingUpSeen = false
            endBrowsing()
            browsedIds = []
            let cameBack = rules.today(all, ids: ids, now: now).filter { $0.status == .away }.count
            away = rules.awayReport(daysAway: rules.daysAway(since: Prefs.lastOpenDay, now: now), cameBack: cameBack, passed: passed)
            Prefs.lastOpenDay = rules.dayKey(now)
        }
        WidgetFeed.update(context)
    }

    /// A link from a widget, the notification or Shortcuts: Today, Keep something, or the Shoebox.
    private func follow(_ link: ShoeboxLink?) {
        guard let link else { return }
        Router.shared.pending = nil
        switch link {
        case .today:
            opened = nil
            showAdd = false
            showSettings = false
            endBrowsing()
            if pull.progress > 0.02 { closeBox() }
            refreshPick()
        case .new:
            opened = nil
            showSettings = false
            showAdd = true
        case .box:
            opened = nil
            showAdd = false
            showSettings = false
            openBox()
        }
    }

    /// Fills in link previews for the post on screen and the next two, then a stock picture
    /// for any of them that still has none.
    private func enrichAhead() async {
        for s in queue.prefix(3) where s.enrichedAt == nil && s.url != nil {
            await Relay.enrich(s)
        }
        try? context.save()
        for s in queue.prefix(3) where s.imageData == nil {
            await StockPhoto.fill(s)
        }
        try? context.save()
    }

    /// Posts that sit in the Shoebox never reach the front of Today, so they never got a picture. A few at a time, newest
    /// first, each opening of the app: the link's own picture, then a stock one. A miss is tried again tomorrow, not now.
    private func backfillPictures() async {
        guard !backfilling else { return }
        backfilling = true
        defer { backfilling = false }
        if StockPhoto.forgetOldTries(all) > 0 { try? context.save() }
        let waiting = rules.library(all, now: now)
            .filter { s in
                s.imageData == nil && s.kind != .photo && !StockPhoto.recentlyTried(s, now: now)
            }
            // Never-tried first, so posts the rules skip (health, money) do not hold the line every day.
            .sorted { ($0.stockTriedAt != nil ? 1 : 0, -$0.createdAt.timeIntervalSince1970) < ($1.stockTriedAt != nil ? 1 : 0, -$1.createdAt.timeIntervalSince1970) }
            .prefix(10)
        if !waiting.isEmpty { Prefs.pictureLog = [:] }
        for s in waiting {
            if Task.isCancelled { break }
            if s.enrichedAt == nil, s.url != nil { await Relay.enrich(s) }
            if s.imageData != nil { StockPhoto.record(.found); continue }
            let outcome = await StockPhoto.fill(s)
            StockPhoto.record(outcome)
            // Pixabay asked us to slow down: the rest wait for the next opening.
            if outcome == .serverBusy { break }
        }
        try? context.save()
    }

    /// Once, for the saves kept before dates were read for every save: read the date each one names.
    /// Reading is relative to the day it was kept, so "October 30" in a post kept on October 26 is this year's.
    private func backfillDates() {
        guard !Prefs.datesBackfilled else { return }
        for s in all where s.deletedAt == nil && s.status != .kept && s.eventDate == nil {
            // Read as of today, so a date already gone by is never taken, and nothing is moved to Kept unseen.
            guard DateReader.apply(to: s, asOf: now), let event = s.eventDate else { continue }
            if s.status == .away, let due = s.returnDate,
               let first = actions.reminders(for: event).first(where: { $0 > now }), first < due {
                s.returnDate = first
            }
        }
        try? context.save()
        Prefs.datesBackfilled = true
    }

    /// Debug only: `-screen <name>` opens a screen for CI screenshots.
    private func showScreenForScreenshots() {
        #if DEBUG
        switch UserDefaults.standard.string(forKey: "screen") {
        case "up": drag = -110; crossed = 1
        case "away": drag = 170; crossed = -1
        case "opened": if let first = queue.first, opened == nil { opened = OpenedPost(save: first) }
        case "box": pull.mounted = true; pull.progress = 1
        case "settings": pull.mounted = true; pull.progress = 1; showSettings = true
        case "add": showAdd = true
        default: break
        }
        #endif
    }
}

/// The box's shake, played as keyframes.
struct BoxShake {
    var dx: CGFloat = 0
    var angle: Double = 0
    var lift: CGFloat = 0
}

/// Where Today's Undo sits. Over a post: low on the left, under the lid, where "Let go to put it away" shows and in
/// reach of the thumb (GD-11; it was top right). On the day's end screen: above + New. With the Shoebox open: bottom
/// right above its search, where the Shoebox's own Undo sits, so it never covers the Shoebox's Today and Settings words
/// (UX-12). Its own view, so only it redraws while the sheet moves.
private struct UndoSpot<Content: View>: View {
    let pull: BoxPull
    let aboveNew: Bool
    let endPadding: CGFloat
    var postPadding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        let inBox = pull.progress > 0.5
        VStack {
            Spacer()
            HStack {
                if inBox || aboveNew { Spacer() }
                content
                if !(inBox || aboveNew) { Spacer() }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, inBox ? 92 : (aboveNew ? endPadding : postPadding))
        }
        .animation(.snappy, value: inBox)
    }
}
