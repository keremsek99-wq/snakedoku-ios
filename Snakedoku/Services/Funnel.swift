import Foundation

/// One count: an event name, a level (0 when unused) and a detail ("" when unused).
/// The allowed names, levels and details are listed in funnel-worker/events.json.
struct FunnelEvent: Equatable {
    var name: String
    var level: Int = 0
    var detail: String = ""
    var n: Int = 1
    /// Counted once per install (people, not times), under this key.
    var onceKey: String? = nil
}

/// The coarse context a count is filed under. Never an identifier.
struct FunnelContext: Equatable {
    var version: String
    var region: String
    var lang: String
    var env: String
    var day: String
}

/// A bucket waiting to be sent: what was counted and the context it was counted in.
struct FunnelKey: Codable, Hashable {
    var name: String
    var level: Int
    var detail: String
    var version: String
    var region: String
    var lang: String
    var env: String
    var day: String
}

/// What stays on the phone between sends: counts not yet sent, which once-per-install
/// counts this install has made, and the first day this install counted anything.
struct FunnelState: Codable, Equatable {
    var pending: [FunnelKey: Int] = [:]
    var once: Set<String> = []
    /// "yyyy-MM-dd", or `FunnelBook.unknownInstall` for players who had progress before 1.5.2.
    var installDay: String? = nil
    var lastOpenDay: String? = nil
}

/// The queue's rules, without the network or the disk, so they can be tested.
struct FunnelBook: Equatable {
    static let unknownInstall = "before-1.5.2"
    /// Distinct buckets kept while offline; the oldest days go first beyond this.
    static let maxKeys = 400
    static let batchSize = 20

    private(set) var state: FunnelState

    init(state: FunnelState = FunnelState()) {
        self.state = state
    }

    var pendingKeys: Int { state.pending.count }

    /// Adds a count. A once-per-install count already made is ignored. Returns whether it was added.
    @discardableResult
    mutating func add(_ event: FunnelEvent, context: FunnelContext) -> Bool {
        if let once = event.onceKey {
            guard !state.once.contains(once) else { return false }
            state.once.insert(once)
        }
        let key = FunnelKey(name: event.name, level: event.level, detail: event.detail,
                            version: context.version, region: context.region, lang: context.lang,
                            env: context.env, day: context.day)
        state.pending[key, default: 0] += max(1, event.n)
        trim()
        return true
    }

    /// The app came to the front: a first launch for a new install, and one open per UTC day,
    /// filed by how many days ago this install first counted (d0, d1 ... d7, d14, d30).
    /// `hadProgress`: levels were already solved, so this install is older than the counts.
    mutating func noteOpen(context: FunnelContext, hadProgress: Bool) {
        if state.installDay == nil {
            if hadProgress {
                state.installDay = Self.unknownInstall
            } else {
                state.installDay = context.day
                add(FunnelEvent(name: "first_launch", onceKey: "first_launch"), context: context)
            }
        }
        guard state.lastOpenDay != context.day else { return }
        state.lastOpenDay = context.day
        let bucket: String
        if let installDay = state.installDay, let days = Self.days(from: installDay, to: context.day) {
            bucket = Self.sinceInstall(days)
        } else {
            bucket = "upgrade"
        }
        add(FunnelEvent(name: "app_open", detail: bucket), context: context)
    }

    /// Up to `batchSize` buckets, oldest day first.
    func nextBatch() -> [(key: FunnelKey, n: Int)] {
        state.pending
            .sorted { ($0.key.day, $0.key.name, $0.key.level, $0.key.detail) < ($1.key.day, $1.key.name, $1.key.level, $1.key.detail) }
            .prefix(Self.batchSize)
            .map { (key: $0.key, n: $0.value) }
    }

    /// The server took (or refused for good) these counts. Anything added meanwhile stays.
    mutating func settle(_ batch: [(key: FunnelKey, n: Int)]) {
        for item in batch {
            let left = (state.pending[item.key] ?? 0) - item.n
            state.pending[item.key] = left > 0 ? left : nil
        }
    }

    private mutating func trim() {
        guard state.pending.count > Self.maxKeys else { return }
        let drop = state.pending.keys.sorted { $0.day < $1.day }.prefix(state.pending.count - Self.maxKeys)
        for key in drop { state.pending[key] = nil }
    }

    // MARK: Dimensions

    static func sinceInstall(_ days: Int) -> String {
        switch days {
        case ..<0: return "d0"
        case 0...7: return "d\(days)"
        case 8...13: return "d8-13"
        case 14: return "d14"
        case 15...29: return "d15-29"
        case 30: return "d30"
        default: return "d31plus"
        }
    }

    /// Levels 1–200 one by one, then in tens, so the counts stay few.
    static func levelBucket(_ level: Int) -> Int {
        let clamped = min(max(level, 1), 2000)
        return clamped <= 200 ? clamped : clamped / 10 * 10
    }

    static func secondsBucket(_ seconds: Int) -> String {
        switch seconds {
        case ..<30: return "lt30"
        case 30..<60: return "30-60"
        case 60..<120: return "60-120"
        case 120..<300: return "120-300"
        default: return "300plus"
        }
    }

    static func streakBucket(_ streak: Int) -> String {
        switch streak {
        case ...1: return "1"
        case 2: return "2"
        case 3: return "3"
        case 4...6: return "4-6"
        case 7: return "7"
        case 8...13: return "8-13"
        case 14: return "14"
        case 15...29: return "15-29"
        default: return "30plus"
        }
    }

    /// Puzzle.kindLabel ("teach-thimble", "piece-ribbon", "hard" ...) to its group.
    static func kindGroup(_ kind: String) -> String {
        if kind.hasPrefix("teach") { return "teach" }
        if kind.hasPrefix("piece") { return "piece" }
        switch kind {
        case "hard", "veryhard", "breather", "daily": return kind
        default: return "regular"
        }
    }

    /// An id-like detail: lower-case letters, digits and . _ - (anything else becomes "_"),
    /// starting with a letter, at most 24 characters.
    static func clean(_ value: String) -> String {
        tidy(value, allowed: "abcdefghijklmnopqrstuvwxyz0123456789._-")
    }

    /// "step:product": the first part letters, digits and _; the second may also hold dots.
    static func pair(_ first: String, _ second: String) -> String {
        "\(tidy(first, allowed: "abcdefghijklmnopqrstuvwxyz0123456789_")):\(tidy(second, allowed: "abcdefghijklmnopqrstuvwxyz0123456789_."))"
    }

    private static func tidy(_ value: String, allowed: String) -> String {
        let set = Set(allowed)
        let mapped = String(value.lowercased().map { set.contains($0) ? $0 : "_" })
        let text = mapped.first?.isLetter == true ? mapped : "x" + mapped
        return String(text.prefix(24))
    }

    static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func utcDay(_ date: Date) -> String {
        dayFormatter.string(from: date)
    }

    static func days(from start: String, to end: String) -> Int? {
        guard let a = dayFormatter.date(from: start), let b = dayFormatter.date(from: end) else { return nil }
        return Int((b.timeIntervalSince(a) / 86_400).rounded())
    }

    /// The JSON body the worker takes.
    static func body(app: String, batch: [(key: FunnelKey, n: Int)]) -> Data? {
        let events: [[String: Any]] = batch.map { item in
            var event: [String: Any] = [
                "name": item.key.name, "version": item.key.version, "region": item.key.region,
                "lang": item.key.lang, "env": item.key.env, "day": item.key.day, "n": item.n,
            ]
            if item.key.level != 0 { event["level"] = item.key.level }
            if !item.key.detail.isEmpty { event["detail"] = item.key.detail }
            return event
        }
        return try? JSONSerialization.data(withJSONObject: ["app": app, "events": events], options: [.sortedKeys])
    }
}

/// Sends the book to the worker: on launch, when it fills up, and when the app goes to the background.
@MainActor
final class FunnelSender {
    enum Outcome { case accepted, rejected, retry }

    static let defaultsKey = "purl.funnel.v1"

    private let endpoint: URL
    private let defaults: UserDefaults
    private(set) var book: FunnelBook
    private var sending = false

    init(endpoint: URL, defaults: UserDefaults = .standard) {
        self.endpoint = endpoint
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.defaultsKey),
           let state = try? JSONDecoder().decode(FunnelState.self, from: data) {
            book = FunnelBook(state: state)
        } else {
            book = FunnelBook()
        }
    }

    func add(_ event: FunnelEvent, context: FunnelContext) {
        guard book.add(event, context: context) else { return }
        save()
        if book.pendingKeys >= FunnelBook.batchSize { flush() }
    }

    func noteOpen(context: FunnelContext, hadProgress: Bool) {
        book.noteOpen(context: context, hadProgress: hadProgress)
        save()
        flush()
    }

    func flush() {
        guard !sending, book.pendingKeys > 0 else { return }
        sending = true
        Task { await drain() }
    }

    private func drain() async {
        defer { sending = false }
        for _ in 0..<10 {
            let batch = book.nextBatch()
            guard !batch.isEmpty, let body = FunnelBook.body(app: "purl", batch: batch) else { return }
            switch await send(body) {
            case .accepted, .rejected:
                // A refused body never succeeds; dropping it keeps one bad count from blocking the rest.
                book.settle(batch)
                save()
            case .retry:
                return
            }
        }
    }

    private func send(_ body: Data) async -> Outcome {
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        request.timeoutInterval = 15
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .retry }
            if (200..<300).contains(http.statusCode) { return .accepted }
            if http.statusCode == 429 || (500..<600).contains(http.statusCode) { return .retry }
            return .rejected
        } catch {
            return .retry
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(book.state) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }
}
