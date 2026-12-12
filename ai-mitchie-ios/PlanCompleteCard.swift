import SwiftUI

/// 7日プラン完走後に出すカード。
/// - 「66日プランに興味あり」: 需要計測のみ（購入導線ではない）。押下は1端末1回だけ記録する。
/// - フィードバック導線: URL（AppLinks.feedback）が設定されているときだけ表示。
struct PlanCompleteCard: View {
    @AppStorage("interest66Tapped") private var interestTapped = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 14) {
            Text("🎉 7日間、やり切ったな！")
                .font(.headline)
            Text("習慣づくりは、ここからが本番だぜ。\n66日プランを準備中です。興味ありますか？")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            if interestTapped {
                Label("ありがとう！参考にさせてもらうぜ", systemImage: "checkmark.circle.fill")
                    .font(.subheadline).bold()
                    .foregroundColor(.green)
            } else {
                Button {
                    interestTapped = true
                    AnalyticsService.interest66Tapped()
                } label: {
                    Text("66日プランに興味あり")
                        .font(.subheadline).bold()
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.orange)
                        .cornerRadius(12)
                }
            }

            if let url = AppLinks.feedback {
                Button {
                    AnalyticsService.feedbackTapped()
                    openURL(url)
                } label: {
                    Label("ご意見・ご感想を送る", systemImage: "envelope")
                        .font(.footnote)
                        .foregroundColor(.orange)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 8)
    }
}
