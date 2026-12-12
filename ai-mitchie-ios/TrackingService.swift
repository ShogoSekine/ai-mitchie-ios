import Foundation
import AppTrackingTransparency
import GoogleMobileAds

/// 広告まわりの同意・年齢設定（ATT と AdMob のリクエスト設定）。
/// - ATT の許可ダイアログは、最初のトレーニングを完了した後（価値を感じた後）に1回だけ出す。
/// - 13歳未満の利用者には ATT を出さず、広告を子ども向け扱い（非パーソナライズ）にする。
enum TrackingService {
    static let adultAge = 13
    private static let ageKey = "userAge"

    // MARK: - 年齢
    /// 入力された年齢を保存し、AdMob の設定に反映する（オンボーディング完了時・プロフィール編集時）
    static func updateAge(_ age: Int) {
        UserDefaults.standard.set(age, forKey: ageKey)
        applyAudienceSettings()
    }

    /// 保存済みの年齢に応じて、AdMob のリクエスト設定を切り替える。起動時にも呼ぶ。
    static func applyAudienceSettings() {
        let config = MobileAds.shared.requestConfiguration
        guard let age = UserDefaults.standard.object(forKey: ageKey) as? Int else { return }
        let isMinor = age < adultAge
        config.tagForChildDirectedTreatment = NSNumber(value: isMinor)
        config.tagForUnderAgeOfConsent = NSNumber(value: isMinor)
        if isMinor { config.maxAdContentRating = .general }
    }

    private static var isMinor: Bool {
        guard let age = UserDefaults.standard.object(forKey: ageKey) as? Int else { return false }
        return age < adultAge
    }

    // MARK: - ATT
    /// 最初のトレーニング完了後にホームへ戻ったタイミングで呼ぶ。未回答のときだけダイアログが出る。
    /// 許可された場合のパーソナライズは、次回の広告リクエスト（次回起動以降）から反映される。
    @MainActor
    static func requestTrackingIfNeeded() async {
        guard !isMinor, ATTrackingManager.trackingAuthorizationStatus == .notDetermined else { return }
        // 画面遷移が落ち着いてから出す（アプリが active でないと表示されないため）
        try? await Task.sleep(for: .seconds(1))
        let status = await ATTrackingManager.requestTrackingAuthorization()
        AnalyticsService.trackingPermission(granted: status == .authorized)
    }
}
