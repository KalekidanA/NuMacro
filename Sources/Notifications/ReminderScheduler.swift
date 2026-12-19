// Sources/Notifications/ReminderScheduler.swift — reminder settings and the local-notification scheduler behind a protocol.
import Foundation
import OSLog
import UserNotifications

/// What the system allows for NuMacro notifications.
enum ReminderPermission: Equatable, Sendable {
    case notDetermined, allowed, denied
}

/// The five reminders the user can turn on in Settings > Reminders.
enum ReminderKind: String, CaseIterable, Codable, Sendable {
    case weighIn, workout, breakfast, lunch, dinner

    /// Stable notification id for the daily reminders.
    var notificationID: String { "reminder.\(rawValue)" }

    /// Notification ids of the workout reminder, one per weekday so only the plan's days fire.
    static var workoutIDs: [String] { (1...7).map { "reminder.workout.\($0)" } }
}

/// A time of day in the phone's local time.
struct ReminderTime: Codable, Equatable, Sendable {
    var hour: Int
    var minute: Int

    init(hour: Int, minute: Int) {
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
    }
}

/// One reminder's switch and time.
struct ReminderOption: Codable, Equatable, Sendable {
    var enabled: Bool
    var time: ReminderTime
}

/// All five reminders. Off by default, saved in `UserDefaults` under `reminders`.
struct ReminderSettings: Codable, Equatable, Sendable {
    var weighIn = ReminderOption(enabled: false, time: ReminderTime(hour: 7, minute: 30))
    var workout = ReminderOption(enabled: false, time: ReminderTime(hour: 17, minute: 30))
    var breakfast = ReminderOption(enabled: false, time: ReminderTime(hour: 8, minute: 0))
    var lunch = ReminderOption(enabled: false, time: ReminderTime(hour: 12, minute: 30))
    var dinner = ReminderOption(enabled: false, time: ReminderTime(hour: 18, minute: 30))

    subscript(kind: ReminderKind) -> ReminderOption {
        get {
            switch kind {
            case .weighIn: weighIn
            case .workout: workout
            case .breakfast: breakfast
            case .lunch: lunch
            case .dinner: dinner
            }
        }
        set {
            switch kind {
            case .weighIn: weighIn = newValue
            case .workout: workout = newValue
            case .breakfast: breakfast = newValue
            case .lunch: lunch = newValue
            case .dinner: dinner = newValue
            }
        }
    }

    /// True when any of the five is switched on.
    var hasAnyEnabled: Bool {
        ReminderKind.allCases.contains { self[$0].enabled }
    }

    static func load(from defaults: UserDefaults, key: String) -> ReminderSettings {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(ReminderSettings.self, from: data) else {
            return ReminderSettings()
        }
        return decoded
    }

    func save(to defaults: UserDefaults, key: String) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: key)
        }
    }
}

/// One notification for the scheduler to set up.
struct ReminderRequest: Equatable, Sendable {
    enum Trigger: Equatable, Sendable {
        /// Fires every day at this local time.
        case daily(hour: Int, minute: Int)
        /// Fires every week on this weekday (1 is Sunday) at this local time.
        case weekly(weekday: Int, hour: Int, minute: Int)
        /// Fires once at this date.
        case once(date: Date)
    }

    let id: String
    let title: String
    let body: String
    let trigger: Trigger
}

/// The notification ids NuMacro uses, so cancelling is exact.
enum ReminderCatalog {
    /// The three nudge slots (3, 10 and 30 days).
    static let nudgeIDs = ["nudge.1", "nudge.2", "nudge.3"]

    /// Every id one reminder kind can use, including weekdays that are no longer in the plan.
    static func ids(for kind: ReminderKind) -> [String] {
        switch kind {
        case .workout: ReminderKind.workoutIDs
        default: [kind.notificationID]
        }
    }

    /// The rest-timer notification, set when a set is logged and cancelled on skip or finish.
    static let restTimerID = "rest.timer"

    /// Every notification id NuMacro ever schedules.
    static var allIDs: [String] {
        ReminderKind.allCases.flatMap(ids(for:)) + nudgeIDs + [restTimerID]
    }
}

/// Talks to the system about notifications, behind a protocol so tests use a fake.
protocol ReminderScheduler: Sendable {
    /// Reads the current permission without asking.
    func permission() async -> ReminderPermission
    /// Shows the system permission sheet when needed and returns the answer.
    func requestPermission() async -> ReminderPermission
    /// Adds these notifications, replacing any pending one with the same id.
    func schedule(_ requests: [ReminderRequest]) async
    /// Removes pending notifications with these ids.
    func cancel(ids: [String]) async
}

/// The real scheduler: local notifications only, no server and no push.
struct NotificationReminderScheduler: ReminderScheduler {
    private let logger = Logger(subsystem: "com.upbeamtech.numacro", category: "reminders")

    func permission() async -> ReminderPermission {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .allowed
        case .denied:
            return .denied
        case .notDetermined:
            return .notDetermined
        @unknown default:
            return .notDetermined
        }
    }

    func requestPermission() async -> ReminderPermission {
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .sound])
            return granted ? .allowed : .denied
        } catch {
            logger.error("Notification permission question did not finish: \(error.localizedDescription)")
            return .denied
        }
    }

    func schedule(_ requests: [ReminderRequest]) async {
        guard !requests.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        for request in requests {
            let content = UNMutableNotificationContent()
            content.title = request.title
            content.body = request.body
            content.sound = .default
            let notification = UNNotificationRequest(
                identifier: request.id,
                content: content,
                trigger: UNCalendarNotificationTrigger(
                    dateMatching: dateComponents(for: request.trigger),
                    repeats: isRepeating(request.trigger)
                )
            )
            do {
                try await center.add(notification)
            } catch {
                logger.error("Could not schedule \(request.id): \(error.localizedDescription)")
            }
        }
    }

    func cancel(ids: [String]) async {
        guard !ids.isEmpty else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func dateComponents(for trigger: ReminderRequest.Trigger) -> DateComponents {
        switch trigger {
        case .daily(let hour, let minute):
            var components = DateComponents()
            components.hour = hour
            components.minute = minute
            return components
        case .weekly(let weekday, let hour, let minute):
            var components = DateComponents()
            components.weekday = weekday
            components.hour = hour
            components.minute = minute
            return components
        case .once(let date):
            return Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        }
    }

    private func isRepeating(_ trigger: ReminderRequest.Trigger) -> Bool {
        switch trigger {
        case .daily, .weekly: true
        case .once: false
        }
    }
}
