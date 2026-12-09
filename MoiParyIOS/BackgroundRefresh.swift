import BackgroundTasks
import UserNotifications
import Foundation

enum BackgroundRefresh {
    static let identifier = "ru.moipary.ios.refresh"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            run(task: task)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func run(task: BGAppRefreshTask) {
        schedule()
        let operation = Task {
            defer { task.setTaskCompleted(success: true) }
            do {
                let url = URL(string: "https://raw.githubusercontent.com/KBA4/moi-pary-data/main/data/changes.json")!
                let (data, response) = try await URLSession.shared.data(from: url)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }
                let changes = try JSONDecoder().decode(ChangesFile.self, from: data)
                let fingerprint = String(data: JSONEncoder().encode(changes), encoding: .utf8) ?? ""
                let defaults = UserDefaults(suiteName: "group.ru.moipary.ios")!
                let old = defaults.string(forKey: "changesFingerprint")
                defaults.set(fingerprint, forKey: "changesFingerprint")
                guard old != nil, old != fingerprint else { return }
                let settings = defaults.bool(forKey: "notificationsEnabled")
                guard settings else { return }
                let content = UNMutableNotificationContent()
                content.title = "Вышли новые замены"
                content.body = "Откройте «Мои пары», чтобы посмотреть изменения в расписании."
                content.sound = .default
                let request = UNNotificationRequest(identifier: "schedule-changes", content: content, trigger: nil)
                try await UNUserNotificationCenter.current().add(request)
            } catch { }
        }
        task.expirationHandler = { operation.cancel() }
    }
}
