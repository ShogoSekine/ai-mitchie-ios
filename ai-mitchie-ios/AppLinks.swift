import Foundation

/// アプリ内から開く外部リンク。
/// URL が決まっていないものは nil のままにしておくと、その項目は画面に表示されない。
/// 公式サイト（GitHub Pages）の公開後に、ここだけ書き換える。
enum AppLinks {
    /// プライバシーポリシー（例: https://<アカウント名>.github.io/privacy/）
    static let privacyPolicy: URL? = nil
    /// 利用規約
    static let terms: URL? = nil
    /// サポート・お問い合わせ
    static let support: URL? = nil
    /// フィードバック用（フォーム、または mailto:）。未設定なら Day7 画面のボタンは出さない
    static let feedback: URL? = nil
}
