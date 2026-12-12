import Foundation
import UserNotifications

/// ローカル通知（毎日のリマインダー＋休んだ日のやさしい声かけ）。
/// - サーバーを使わない端末内通知のみ。トークンなどは一切扱わない。
/// - 予約は「今日から14日分」を毎回作り直す方式。アプリを開くたびに最新の状態で更新される。
///   しばらく開かなければ通知は自然に止まる（しつこく送り続けない）。
enum NotificationService {
    private static let center = UNUserNotificationCenter.current()
    private static let idPrefix = "mitchie.reminder."
    private static let scheduleDays = 14

    // MARK: - 設定（UserDefaults）
    private enum Key {
        static let enabled = "notification.reminderEnabled"
        static let hour = "notification.reminderHour"
        static let minute = "notification.reminderMinute"
        static let didAskPermission = "notification.didAskPermission"
    }

    static var isReminderEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: Key.enabled) }
        set { UserDefaults.standard.set(newValue, forKey: Key.enabled) }
    }

    /// 既定は 19:00
    static var reminderTime: DateComponents {
        get {
            let d = UserDefaults.standard
            let hour = d.object(forKey: Key.hour) as? Int ?? 19
            let minute = d.object(forKey: Key.minute) as? Int ?? 0
            return DateComponents(hour: hour, minute: minute)
        }
        set {
            UserDefaults.standard.set(newValue.hour ?? 19, forKey: Key.hour)
            UserDefaults.standard.set(newValue.minute ?? 0, forKey: Key.minute)
        }
    }

    // MARK: - 許可
    static func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// 許可ダイアログを出す。まだ聞いていない場合だけ表示され、結果を返す。
    @discardableResult
    static func requestAuthorization() async -> Bool {
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        UserDefaults.standard.set(true, forKey: Key.didAskPermission)
        AnalyticsService.notificationPermission(granted: granted)
        return granted
    }

    /// 最初のトレーニング完了直後（価値を感じた後）に1回だけ許可を求める。
    /// 許可されたらリマインダーを有効にする。拒否・聞き済みなら何もしない。
    static func requestAuthorizationAfterFirstWorkout() async {
        guard !UserDefaults.standard.bool(forKey: Key.didAskPermission),
              await authorizationStatus() == .notDetermined else { return }
        if await requestAuthorization() {
            isReminderEnabled = true
        }
    }

    // MARK: - 予約
    /// 通知を作り直す。
    /// - Parameters:
    ///   - lastWorkoutDate: 最後にトレーニングを完了した日（声かけの文面の切り替えに使う）
    ///   - restDays: プラン上の休息日（この日は通知しない）
    static func reschedule(lastWorkoutDate: Date?, restDays: [Date]) async {
        center.removePendingNotificationRequests(withIdentifiers: (0..<scheduleDays).map { idPrefix + String($0) })
        guard isReminderEnabled else { return }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        let cal = Calendar.current
        let now = Date()
        let today = cal.startOfDay(for: now)
        let time = reminderTime
        let restSet = Set(restDays.map { cal.startOfDay(for: $0) })
        let lastDay = lastWorkoutDate.map { cal.startOfDay(for: $0) }

        for offset in 0..<scheduleDays {
            guard let day = cal.date(byAdding: .day, value: offset, to: today),
                  let fireDate = cal.date(bySettingHour: time.hour ?? 19, minute: time.minute ?? 0, second: 0, of: day),
                  fireDate > now else { continue }
            // 今日すでにトレーニング済みなら、今日の分は送らない
            if let lastDay, lastDay == day { continue }
            // プラン上の休息日は送らない
            if restSet.contains(day) { continue }

            // 最後の完了から2日以上空いた日は、責めない声かけに切り替える
            let daysOff = lastDay.flatMap { cal.dateComponents([.day], from: $0, to: day).day } ?? 0
            let content = UNMutableNotificationContent()
            content.title = "AIみっちー"
            content.body = daysOff >= 2 ? MitchieMessages.gentleNudge(daysOff: daysOff) : MitchieMessages.reminder()
            content.sound = .default

            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: idPrefix + String(offset), content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    /// 画面側から呼ぶ入口。プロフィールとセッションから予約に必要な情報を取り出して作り直す。
    @MainActor
    static func refresh(profile: UserProfile?, sessions: [DailySessionModel]) async {
        let restDays = sessions.filter { $0.isRestDay }.compactMap { $0.scheduledDate }
        await reschedule(lastWorkoutDate: profile?.lastWorkoutDate, restDays: restDays)
    }

    static func cancelAll() {
        center.removePendingNotificationRequests(withIdentifiers: (0..<scheduleDays).map { idPrefix + String($0) })
    }
}
