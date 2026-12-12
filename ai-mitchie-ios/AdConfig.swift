import Foundation

/// 実行環境に応じて AdMob の広告ユニット ID を切り替える。
/// - Debug / シミュレータ / TestFlight: Google 公式のテスト ID
/// - App Store 配信: 本番 ID
enum AdConfig {
    private static let testBannerID = "ca-app-pub-3940256099942544/2934735716"
    private static let productionBannerID = "ca-app-pub-1500641298650002/4330635975"

    /// TestFlight 配信のビルドはレシートが sandboxReceipt になる
    private static var isTestFlight: Bool {
        Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
    }

    /// 計測データの出所（Firebase のユーザープロパティ build_channel に使う）
    static var channel: String {
        #if DEBUG
        return "debug"
        #elseif targetEnvironment(simulator)
        return "simulator"
        #else
        return isTestFlight ? "testflight" : "appstore"
        #endif
    }

    static var useTestAds: Bool {
        #if DEBUG || targetEnvironment(simulator)
        return true
        #else
        return isTestFlight
        #endif
    }

    static var bannerAdUnitID: String {
        useTestAds ? testBannerID : productionBannerID
    }
}
