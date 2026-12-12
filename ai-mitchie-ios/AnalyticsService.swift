import Foundation
import FirebaseCore
import FirebaseAnalytics

/// Firebase Analytics の薄いラッパー。
/// - GoogleService-Info.plist が無い場合は何も送らず、アプリは通常どおり動く（初期セットアップ前でも安全）。
/// - ニックネーム・年齢・身長・体重などの個人情報は一切送らない。
enum AnalyticsService {
    private(set) static var isEnabled = false

    // MARK: - 初期化
    static func configure() {
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else {
            debugLog("GoogleService-Info.plist が見つからないため、計測は無効です")
            return
        }
        FirebaseApp.configure()
        isEnabled = true
        // Debug / TestFlight / App Store のトラフィックを分けて見られるようにする
        Analytics.setUserProperty(AdConfig.channel, forName: "build_channel")
    }

    // MARK: - イベント定義（名前は Firebase コンソールのファネルと対応）
    /// オンボーディング完了（= 利用開始）
    static func onboardingCompleted(goal: String, level: Int) {
        log("onboarding_completed", ["goal": goalKey(goal), "level": level])
    }

    /// 7日プラン生成。isRegeneration は2回目以降の生成
    static func planGenerated(goal: String, level: Int, isRegeneration: Bool) {
        log("plan_generated", ["goal": goalKey(goal), "level": level, "is_regeneration": isRegeneration ? 1 : 0])
    }

    /// トレーニングのタイマーを初めて開始した
    static func workoutStarted(dayNumber: Int) {
        log("workout_started", ["day_number": dayNumber])
    }

    /// トレーニング完了。Day1 / Day3 はファネル用に専用イベントも送る
    static func workoutCompleted(dayNumber: Int, completedSets: Int, durationSeconds: Int) {
        log("workout_completed", [
            "day_number": dayNumber,
            "completed_sets": completedSets,
            "duration_sec": durationSeconds,
        ])
        if dayNumber == 1 { log("day1_completed") }
        if dayNumber == 3 { log("day3_completed") }
    }

    /// 7日プランの全セッションが完了したときに1回だけ送る（休息日が最後でも、サボって後ろへずれても検出できる）
    static func logPlanCompletedIfNeeded(plan: WorkoutPlan?) {
        guard let plan, !plan.sessions.isEmpty, plan.sessions.allSatisfy({ $0.isCompleted }) else { return }
        let key = "analytics.planCompleted.\(Int(plan.generatedAt.timeIntervalSince1970))"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)

        let cal = Calendar.current
        let elapsed = cal.dateComponents([.day], from: cal.startOfDay(for: plan.generatedAt), to: cal.startOfDay(for: Date())).day ?? 0
        log("plan_completed", ["elapsed_days": elapsed, "level": plan.level, "goal": goalKey(plan.goal)])
    }

    /// 通知の許可ダイアログの結果
    static func notificationPermission(granted: Bool) {
        log("notification_permission", ["granted": granted ? 1 : 0])
    }

    /// ATT（広告のトラッキング許可）の結果
    static func trackingPermission(granted: Bool) {
        log("tracking_permission", ["granted": granted ? 1 : 0])
    }

    /// Day7 完走画面の「66日プランに興味あり」。需要計測のみ（購入導線ではない）
    static func interest66Tapped() {
        log("interest_66_tapped")
    }

    /// フィードバック導線のタップ
    static func feedbackTapped() {
        log("feedback_tapped")
    }

    // MARK: - 内部
    private static func log(_ name: String, _ params: [String: Any]? = nil) {
        debugLog("📊 \(name) \(params ?? [:])")
        guard isEnabled else { return }
        Analytics.logEvent(name, parameters: params)
    }

    /// 日本語の目標名を、レポートで扱いやすい英字キーに変換
    private static func goalKey(_ raw: String) -> String {
        switch WorkoutGoal(rawValue: raw) {
        case .muscle:  return "muscle"
        case .shapeUp: return "shape_up"
        case .health:  return "health"
        case .none:    return "unknown"
        }
    }

    private static func debugLog(_ message: String) {
        #if DEBUG
        print(message)
        #endif
    }
}
