import Foundation
import UserNotifications
import WidgetKit

@MainActor final class ScheduleStore: ObservableObject {
    @Published var groups: [String] = []
    @Published var activeGroup = "" { didSet { savePreferences(); publishWidgetData() } }
    @Published var date = Calendar.current.startOfDay(for: Date())
    @Published var tab = 0
    @Published var loading = false
    @Published var error: String?
    @Published var flipWeek = false { didSet { savePreferences(); publishWidgetData() } }
    @Published var notificationsEnabled = true { didSet { savePreferences() } }
    @Published private(set) var schedules: [String: [String: [String: [Lesson]]]] = [:]
    @Published private(set) var changes: [String: ChangeDay] = [:]
    @Published private(set) var bells = BellsFile(dayset: [:], sets: [:])
    private var anchor: WeekAnchor?
    private let base = URL(string: "https://raw.githubusercontent.com/KBA4/moi-pary-data/main/data/")!
    private let groupDefaults = UserDefaults(suiteName: "group.ru.moipary.ios")!
    private let dayFormatter: DateFormatter = { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f }()

    init() { loadCached(); Task { await refresh(silent: true) } }
    var dateKey: String { dayFormatter.string(from: date) }
    var weekTitle: String { weekKey(for: date) == "w" ? "Белая неделя" : "Зелёная неделя" }
    var visibleLessons: [DisplayLesson] { lessons(for: activeGroup, on: date) }

    func lessons(for group: String, on date: Date) -> [DisplayLesson] {
        guard !group.isEmpty else { return [] }
        let key = dayFormatter.string(from: date)
        let day = Calendar.current.component(.weekday, from: date) - 2
        guard day >= 0 else { return [] }
        let week = weekKey(for: date)
        let baseLessons = schedules[group]?[week]?[String(day)] ?? []
        guard let change = changes[key], change.groupEntries(for: group).isEmpty == false else {
            return display(baseLessons, dateKey: key)
        }
        let entries = change.groupEntries(for: group)
        if change.mode == "full_schedule" {
            return entries.filter { ($0.action ?? "replace") != "cancel" }.map { e in
                let teacher = e.teachers?.first ?? e.teacher
                let subject = subject(for: teacher, group: group, fallback: validText(e.old_text) ?? "Занятие по замене")
                return DisplayLesson(id: "\(key)-\(e.to)-\(subject)", n: e.to, subject: subject, teacher: teacher, cab: e.cab, replaced: true)
            }.sorted { $0.n < $1.n }
        }
        var result = baseLessons
        for e in entries {
            if e.action == "cancel" { result.removeAll { $0.n == e.to }; continue }
            if let from = e.from { result.removeAll { $0.n == from } }
            let teacher = e.teachers?.first ?? e.teacher
            let index = result.firstIndex(where: { $0.n == e.to })
            let old = index.map { result[$0] }
            let title = subject(for: teacher, group: group, fallback: validText(e.old_text) ?? old?.subject ?? "Занятие по замене")
            let lesson = Lesson(n: e.to, subject: title, teacher: teacher ?? old?.teacher, cab: e.cab ?? old?.cab)
            if let index { result[index] = lesson } else { result.append(lesson) }
        }
        return display(result, dateKey: key).sorted { $0.n < $1.n }
    }

    var teachers: [String] { Array(Set(schedules.values.flatMap { $0.values.flatMap { $0.values.flatMap { $0.compactMap(\.teacher) } } })).sorted() }
    func shift(_ days: Int) { date = Calendar.current.date(byAdding: .day, value: days, to: date) ?? date; if Calendar.current.component(.weekday, from: date) == 1 { shift(days > 0 ? 1 : -1) } }
    func requestNotifications() async {
        let result = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        if result == true { notificationsEnabled = true }
    }
    func refresh(silent: Bool = false) async {
        if loading { return }; loading = true; defer { loading = false }
        do {
            let oldFingerprint = UserDefaults.standard.string(forKey: "changesFingerprint")
            async let m: MetaFile = fetch("meta.json")
            async let b: BellsFile = fetch("bells.json")
            async let c: ChangesFile = fetch("changes.json")
            async let s1: ScheduleFile = fetch("schedule_c1.json")
            async let s2: ScheduleFile = fetch("schedule_c2.json")
            async let s3: ScheduleFile = fetch("schedule_c3.json")
            async let s4: ScheduleFile = fetch("schedule_c4.json")
            let files = try await (m, b, c, s1, s2, s3, s4)
            anchor = files.0.week_anchor; bells = files.1; changes = Dictionary(uniqueKeysWithValues: files.2.days.map { ($0.date, $0) })
            schedules = Dictionary(uniqueKeysWithValues: [files.3, files.4, files.5, files.6].flatMap { $0.groups.map { ($0.key, $0.value) } })
            groups = schedules.keys.sorted(); if activeGroup.isEmpty { activeGroup = groups.first ?? "" }
            let fingerprint = try String(data: JSONEncoder().encode(files.2), encoding: .utf8) ?? ""
            UserDefaults.standard.set(fingerprint, forKey: "changesFingerprint")
            if !silent, notificationsEnabled, oldFingerprint != nil, oldFingerprint != fingerprint { scheduleChangeNotification() }
            cache(); publishWidgetData(); BackgroundRefresh.schedule()
        } catch { if !silent { error = error.localizedDescription } }
    }
    private func scheduleChangeNotification() {
        let content = UNMutableNotificationContent(); content.title = "Вышли новые замены"; content.body = "Откройте «Мои пары», чтобы посмотреть изменения в расписании."; content.sound = .default
        let request = UNNotificationRequest(identifier: "schedule-changes", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
    private func fetch<T: Decodable>(_ name: String) async throws -> T { let (data, response) = try await URLSession.shared.data(from: base.appendingPathComponent(name)); guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }; return try JSONDecoder().decode(T.self, from: data) }
    private func weekKey(for date: Date) -> String {
        guard let anchorDate = anchor?.monday.dateValue else { return "w" }
        let weeks = Calendar.current.dateComponents([.weekOfYear], from: anchorDate, to: date).weekOfYear ?? 0
        let base = weeks.isMultiple(of: 2) ? (anchor?.week ?? "w") : ((anchor?.week ?? "w") == "w" ? "g" : "w")
        return flipWeek ? (base == "w" ? "g" : "w") : base
    }
    private func subject(for teacher: String?, group: String, fallback: String) -> String {
        guard let teacher else { return fallback }
        let found = schedules[group].flatMap { $0.values.flatMap { $0.values.flatMap { $0.filter { $0.teacher == teacher }.map(\.subject) } } }
        return found?.reduce(into: [:]) { $0[$1, default: 0] += 1 }.max(by: { $0.value < $1.value })?.key ?? fallback
    }
    private func validText(_ text: String?) -> String? { guard let text, !text.isEmpty, text.range(of: #"^\d+(\s*(или|[-–])\s*\d+)?$"#, options: .regularExpression) == nil else { return nil }; return text }
    private func display(_ lessons: [Lesson], dateKey: String) -> [DisplayLesson] { lessons.map { DisplayLesson(id: "\(dateKey)-\($0.n)-\($0.subject)", n: $0.n, subject: $0.subject, teacher: $0.teacher, cab: $0.cab) } }
    private func cache() { if let d = try? JSONEncoder().encode(schedules) { groupDefaults.set(d, forKey: "schedules") }; if let d = try? JSONEncoder().encode(changes) { groupDefaults.set(d, forKey: "changes") }; if let d = try? JSONEncoder().encode(bells) { groupDefaults.set(d, forKey: "bells") }; if let d = try? JSONEncoder().encode(anchor) { groupDefaults.set(d, forKey: "anchor") } }
    private func loadCached() { if let d = groupDefaults.data(forKey: "schedules"), let x = try? JSONDecoder().decode([String: [String: [String: [Lesson]]]].self, from: d) { schedules = x; groups = x.keys.sorted(); activeGroup = groupDefaults.string(forKey: "activeGroup") ?? groups.first ?? "" }; if let d = groupDefaults.data(forKey: "changes"), let x = try? JSONDecoder().decode([String: ChangeDay].self, from: d) { changes = x }; if let d = groupDefaults.data(forKey: "bells"), let x = try? JSONDecoder().decode(BellsFile.self, from: d) { bells = x }; if let d = groupDefaults.data(forKey: "anchor"), let x = try? JSONDecoder().decode(WeekAnchor.self, from: d) { anchor = x }; flipWeek = groupDefaults.bool(forKey: "flipWeek") }
    private func savePreferences() { groupDefaults.set(activeGroup, forKey: "activeGroup"); groupDefaults.set(flipWeek, forKey: "flipWeek"); groupDefaults.set(notificationsEnabled, forKey: "notificationsEnabled") }
    private func publishWidgetData() { guard !activeGroup.isEmpty else { return }; groupDefaults.set(try? JSONEncoder().encode(lessons(for: activeGroup, on: Date())), forKey: "todayLessons"); groupDefaults.set(activeGroup, forKey: "widgetGroup"); WidgetCenter.shared.reloadAllTimelines() }
}

private extension ChangeDay { func groupEntries(for group: String) -> [ChangeEntry] { entries.filter { $0.group == group } } }
private extension String { var dateValue: Date? { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "en_US_POSIX"); return f.date(from: self) } }
