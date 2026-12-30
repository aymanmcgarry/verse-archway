import ArchwayCore
import Foundation
import Observation
import StoreKit
import SwiftUI
import UserNotifications
import WidgetKit

/// What the user tapped before the Plus page opened. It is switched on once they have paid.
enum Want: Equatable {
    case topic(Topic)
    case style(ArchStyle)
    /// One widget that follows the day.
    case day
    /// This verse stays on the widgets.
    case keep(Verse)
    case learn(Verse)
    /// The name of a photo that was just chosen.
    case photo(String)
    case icon(ArchStyle)
    case nightReminder

    /// The same change for the preview before paying and for the real thing afterwards.
    func apply(to choices: inout Choices, now: Date = .now) {
        switch self {
        case .topic(let topic): choices.topic = topic; choices.followsDay = false; choices.keptVerse = nil
        case .style(let style): choices.style = style; choices.dayLight = false
        case .day: choices.followsDay = true; choices.dayLight = true; choices.keptVerse = nil
        case .keep(let verse): choices.keptVerse = verse.id; choices.learningSince = nil
        case .learn(let verse): choices.keptVerse = verse.id; choices.learningSince = now
        case .photo(let name): choices.photo = name
        case .icon, .nightReminder: break
        }
    }
}

@MainActor @Observable
final class AppModel {
    let shop = Shop()
    private let store: ChoicesStore

    /// The user's saved choices, including paid ones that are resting without Plus.
    var choices: Choices {
        didSet {
            guard choices != oldValue else { return }
            store.choices = choices
            // A new Bible, or another verse, starts in the chosen Bible.
            if choices.bible != oldValue.bible || choices.topic != oldValue.topic || choices.everyThreeHours != oldValue.everyThreeHours
                || choices.followsDay != oldValue.followsDay || choices.dayTopics != oldValue.dayTopics || choices.keptVerse != oldValue.keptVerse {
                store.otherBibleUntil = nil
                otherBibleUntil = nil
            }
            if choices.keptVerse != oldValue.keptVerse || choices.learningSince != oldValue.learningSince {
                store.showsWordsUntil = nil
                showsWordsUntil = nil
            }
            applyEverywhere()
        }
    }

    var favorites: Favorites {
        didSet { if favorites != oldValue { store.favorites = favorites } }
    }

    private(set) var plus: PlusState
    /// Until when the verse shows in the other Bible. A tap on a widget changes it too.
    private(set) var otherBibleUntil: Date?
    /// Until when the hidden words of the verse being learned are shown.
    private(set) var showsWordsUntil: Date?
    let speaker = Speaker()
    /// A chapter that a page asked for. The main screen opens it.
    var reading: Passage?
    /// The verse whose wallpaper is being made.
    var wallpaper: Verse?
    /// Set when the user has just picked a topic or style, or shared a verse. Apple's rating request may follow.
    private(set) var finishedSomething = false
    /// True once the Plus page or the rating request has appeared, until the user leaves the app. Never both in one visit.
    private(set) var interrupted = false
    var showsPlus = false
    /// The message that Plus has ended. Saved until it was read, because iOS may close the app before anyone sees it.
    var showsEnded = false { didSet { store.owesEndedMessage = showsEnded } }
    /// True when Plus stopped because a card was refused, not because the plan was cancelled.
    private(set) var paymentFailed = false
    /// Set after a purchase that started from the second reminder, so its page can ask for permission.
    var turnOnNightReminder = false
    /// True when the user has turned this app's notifications off.
    private(set) var remindersRefused = false
    /// True from the end of the welcome until the user leaves the app.
    var justFinishedWelcome = false
    var widgetIsAdded: () async -> Bool = AppModel.hasWidget
    /// What the Plus page shows on the user's own verse first.
    private(set) var want: Want?
    private(set) var scheduling: Task<Void, Never>?
    private var approval: Task<Void, Never>?
    private var refreshing: Task<Void, Never>?
    private var nextLook: Task<Void, Never>?
    var schedule: (Choices) async -> Void = { await Reminders.schedule($0) }
    var askPermission: () async -> UNAuthorizationStatus? = { await Reminders.permission() }
    var askApple: () async -> PlusProduct.Answer = { await PlusProduct.current() }
    /// How long the app waits between two looks for a renewal that comes late.
    var lateRenewalPause = Duration.seconds(10)
    var reloadWidgets: () -> Void = { WidgetCenter.shared.reloadAllTimelines() }

    init(store: ChoicesStore = AppGroup.store) {
        #if DEBUG
        Debug.prepare(store)
        #endif
        self.store = store
        choices = store.choices
        favorites = store.favorites
        plus = store.plus
        otherBibleUntil = store.otherBibleUntil
        showsWordsUntil = store.showsWordsUntil
        showsEnded = store.owesEndedMessage
    }

    var inForce: Choices { choices.inForce(plus) }

    func content(at date: Date) -> VerseContent {
        VerseContent(at: date, choices: inForce, otherUntil: otherBibleUntil, wordsUntil: showsWordsUntil)
    }

    /// A saved verse, as its picture is shared.
    func content(of verse: Verse, at date: Date = .now) -> VerseContent {
        let c = inForce
        return VerseContent(verse: verse, bible: choices.bible, style: c.style(at: date), photo: c.photo)
    }

    /// The same moment as it would look with Plus and the thing that was tapped.
    func preview(of want: Want, at date: Date) -> VerseContent {
        var c = choices
        // Learning is shown halfway, because on its first day nothing is hidden yet.
        want.apply(to: &c, now: Calendar.current.date(byAdding: .day, value: -3, to: date) ?? date)
        return VerseContent(at: date, choices: c, otherUntil: nil, wordsUntil: nil)
    }

    /// A tap on the verse in the app does what a tap on the widget does.
    func tapVerse(at date: Date) {
        guard content(at: date).isLearning else { return swapBible(at: date) }
        store.showOrHideWords(at: .now)
        showsWordsUntil = store.showsWordsUntil
        reloadWidgets()
        guard let until = showsWordsUntil else { return }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(ByHeart.look))
            if self?.showsWordsUntil == until { self?.showsWordsUntil = nil }
        }
    }

    func swapBible(at date: Date) {
        store.swapBible(at: date)
        otherBibleUntil = store.otherBibleUntil
        reloadWidgets()
    }

    /// The saved verses this version of the app knows.
    var savedVerses: [Verse] { VerseLibrary.shared.verses(favorites.ids) }

    // MARK: Reminder

    var reminderIsOn: Bool { (inForce.reminderOn || inForce.nightReminderOn) && !remindersRefused }

    /// True when the iPhone has never asked, so its question comes next. Also true without an answer: asking twice does no harm.
    func reminderNeedsPermission() async -> Bool {
        let permission = await askPermission()
        return permission == nil || permission == .notDetermined
    }

    func turnReminderOn(night: Bool = false) async {
        remindersRefused = !(await Reminders.ask())
        // Saved even when refused, so the reminder starts once the user allows it in Settings.
        if night { choices.nightReminderOn = true } else { choices.reminderOn = true }
    }

    func checkReminderPermission() async {
        // A new iPhone brings back the user's choices, but not the permission. Off is then the honest answer.
        guard choices.reminderOn || choices.nightReminderOn else { return remindersRefused = false }
        let permission = await askPermission()
        if permission == .notDetermined { choices.reminderOn = false; choices.nightReminderOn = false }
        remindersRefused = permission == .denied
    }

    // MARK: Choosing

    func openPlus(for want: Want? = nil) {
        self.want = want
        interrupted = true
        store.sawPlusPage = true
        showsPlus = true
    }

    /// The Plus page opens by itself once ever, after the verse has reached a widget and the user is back in the app.
    /// Not for anyone who has seen the page or has Plus, and not when the prices can't load.
    func shouldShowPlusOnce() async -> Bool {
        guard !interrupted, !store.sawPlusPage, !justFinishedWelcome, await widgetIsAdded() else { return false }
        await refreshPlus()
        guard !plus.isActive else { return false }
        await shop.load()
        // Someone else may have started loading.
        for _ in 0..<50 where shop.isLoading { try? await Task.sleep(for: .milliseconds(100)) }
        return shop.isReady && !store.sawPlusPage && !showsEnded && !interrupted
    }

    // MARK: Rating

    func finishedWelcome() {
        justFinishedWelcome = true
        store.firstDay = store.firstDay ?? .now
        choices.finishedWelcome = true
    }

    func didFinishSomething() { finishedSomething = true }

    func startNewVisit() {
        justFinishedWelcome = false
        finishedSomething = false
        interrupted = false
    }

    /// True at most once per visit, right after the user finished something. The caller then asks.
    func shouldAskForRating(now: Date = .now) -> Bool {
        guard finishedSomething else { return false }
        finishedSomething = false
        guard !interrupted, !showsPlus, !showsEnded,
              RatingRule.mayAsk(firstDay: store.firstDay, lastAsked: store.askedForRating, now: now) else { return false }
        interrupted = true
        store.askedForRating = now
        return true
    }

    private static func hasWidget() async -> Bool {
        #if DEBUG
        if Debug.hasWidget { return true }
        #endif
        return await withCheckedContinuation { done in
            WidgetCenter.shared.getCurrentConfigurations { result in
                done.resume(returning: ((try? result.get()) ?? []).isEmpty == false)
            }
        }
    }

    func pick(topic: Topic?) {
        if let topic { return pick(.topic(topic)) }
        // The daily verse is free, also for someone whose paid choices rest.
        var c = choices
        c.topic = nil; c.followsDay = false; c.keptVerse = nil; c.learningSince = nil
        change(to: c)
    }

    func pick(style: ArchStyle) {
        if style.isFree { var c = choices; Want.style(style).apply(to: &c); change(to: c) } else { pick(.style(style)) }
    }

    /// Something that is part of Plus. Without it the Plus page shows how it would look.
    func pick(_ want: Want) {
        guard plus.isActive else { return openPlus(for: want) }
        var c = choices
        want.apply(to: &c)
        change(to: c)
    }

    private func change(to new: Choices) {
        if choices != new { didFinishSomething() }
        choices = new
    }

    func stopKeeping() { choices.keptVerse = nil; choices.learningSince = nil }

    /// Returns false if the data is no picture.
    func pick(photo data: Data) -> Bool {
        guard let name = OwnPhoto.save(data) else { return false }
        pick(.photo(name))
        if plus.isActive { OwnPhoto.clean(keeping: name) }
        return true
    }

    func removePhoto() {
        choices.photo = nil
        OwnPhoto.clean(keeping: nil)
    }

    // MARK: Plus

    func buy(_ product: Product, with action: PurchaseAction? = nil) async -> Shop.Outcome {
        let outcome = await shop.buy(product, with: action)
        if outcome == .bought {
            await refreshPlus()
            grantWant()
        }
        if outcome == .waiting { watchForApproval() }
        return outcome
    }

    /// Apple's news that a parent approved sometimes comes late or not at all while the app is open (seen Dec 26, 2026).
    /// So the app also looks by itself for ten minutes. After that, opening the app looks again.
    private func watchForApproval() {
        approval?.cancel()
        approval = Task { [weak self] in
            for _ in 0..<200 {
                try? await Task.sleep(for: .seconds(3))
                guard !Task.isCancelled, let self else { return }
                await self.purchasesChanged()
                if self.plus.isActive { return }
            }
        }
    }

    /// True if something was found.
    func restore() async -> Bool {
        try? await AppStore.sync()
        await refreshPlus()
        return plus.isActive
    }

    func plusPageClosed() {
        // A photo that was only tried on is not kept.
        if case .photo = want { OwnPhoto.clean(keeping: choices.photo) }
        want = nil
    }

    /// One at a time, or an older answer could arrive last.
    func refreshPlus() async {
        let previous = refreshing
        let mine = Task {
            await previous?.value
            await askAboutPlus()
        }
        refreshing = mine
        await mine.value
    }

    private func askAboutPlus() async {
        var (new, end, renews) = await askApple()
        #if DEBUG
        if let forced = Debug.plus { new = forced; end = nil }
        #endif
        set(plus: new)
        paymentFailed = new.isActive ? false : await PlusProduct.paymentFailed()
        lookAgain(at: new.isActive ? end : nil, renews: renews)
    }

    /// Apple sends no news when a plan runs out, so an app that stays open looks for itself just after the end.
    private func lookAgain(at end: Date?, renews: Bool) {
        nextLook?.cancel()
        #if DEBUG
        if Debug.isDeaf { return }
        #endif
        guard let end else { return }
        let wait = Self.wait(until: end, from: .now)
        let ask = askApple, pause = lateRenewalPause
        nextLook = Task { [weak self] in
            try? await Task.sleep(for: .seconds(wait))
            // A renewal can come a little late, and that must not look like an ending.
            for _ in 0..<6 where renews && !Task.isCancelled {
                if await ask().state.isActive { break }
                try? await Task.sleep(for: pause)
            }
            guard !Task.isCancelled else { return }
            await self?.purchasesChanged()
        }
    }

    /// Seconds until the next look. A plan that is over and still open is in its days of grace, or Apple's answer comes late.
    static func wait(until end: Date, from now: Date) -> TimeInterval { end > now ? end.timeIntervalSince(now) + 3 : 60 }

    func set(plus new: PlusState) {
        // Whoever has had Plus knows the page.
        if new.isActive {
            store.sawPlusPage = true
            if showsEnded { showsEnded = false }
        }
        guard new != plus else { return }
        if PlusState.hasEnded(from: plus, to: new) { showsEnded = true }
        plus = new
        store.plus = new
        applyEverywhere()
    }

    func grantWant() {
        guard plus.isActive else { return }
        guard let want else { return }
        var c = choices
        want.apply(to: &c)
        choices = c
        if case .photo(let name) = want { OwnPhoto.clean(keeping: name) }
        if case .icon(let style) = want { AppIcon.use(style) }
        if want == .nightReminder { turnOnNightReminder = true }
        self.want = nil
    }

    func listenForPurchases() async {
        #if DEBUG
        if Debug.isDeaf { return }
        #endif
        // Renewals, refunds, family approvals and purchases on another device all arrive here.
        // A plan can report its change in either list, so both are followed.
        async let statuses: Void = listenForPlanChanges()
        for await result in Transaction.updates {
            if case .verified(let t) = result { await t.finish() }
            await purchasesChanged()
        }
        await statuses
    }

    private func listenForPlanChanges() async {
        for await _ in Product.SubscriptionInfo.Status.updates { await purchasesChanged() }
    }

    private func purchasesChanged() async {
        await refreshPlus()
        if plus.isActive, showsPlus {
            grantWant()
            showsPlus = false
        }
    }

    func becameActive() async {
        otherBibleUntil = store.otherBibleUntil
        showsWordsUntil = store.showsWordsUntil
        await purchasesChanged()
        await checkReminderPermission()
        applyEverywhere()
        await shop.load()
    }

    private func applyEverywhere() {
        reloadWidgets()
        let c = inForce
        let previous = scheduling
        previous?.cancel()
        scheduling = Task {
            // Wait for the old run to stop, or it could add one last reminder after this run has cleared them.
            await previous?.value
            await schedule(c)
        }
    }
}
