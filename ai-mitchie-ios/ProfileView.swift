import SwiftUI
import SwiftData
import UserNotifications

struct ProfileView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]

    @State private var isEditing = false
    @Environment(\.openURL) private var openURL
    @Query private var sessions: [DailySessionModel]

    // 通知設定
    @State private var reminderEnabled = NotificationService.isReminderEnabled
    @State private var reminderTime = ProfileView.date(from: NotificationService.reminderTime)
    @State private var notificationDenied = false

    // 編集用バッファ
    @State private var editName: String = ""
    @State private var editAge: Int = 25
    @State private var editHeight: Double = 165
    @State private var editWeight: Double = 60
    @State private var editGoal: WorkoutGoal = .health
    @State private var editBodyType: TargetBodyType = .athlete
    @State private var editRank: MitchieRank = .lv1

    private var profile: UserProfile? { profiles.first }

    var body: some View {
        List {
            // みっちーキャラ + 統計
            Section {
                HStack(spacing: 16) {
                    ZStack {
                        Circle()
                            .fill(Color.orange.opacity(0.15))
                            .frame(width: 64, height: 64)
                        Image(systemName: "figure.strengthtraining.traditional")
                            .font(.system(size: 30))
                            .foregroundColor(.orange)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(profile?.name ?? "トレーニー")
                            .font(.title3).bold()
                        Text("レベル \(profile?.level ?? 1) / \(MitchieRank(rawValue: profile?.level ?? 1)?.name ?? "")")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 4)

                HStack(spacing: 0) {
                    StatItem(icon: "🔥", value: "\(profile?.streakCount ?? 0)日", label: "連続")
                    Divider()
                    StatItem(icon: "💪", value: "\(profile?.totalWorkouts ?? 0)回", label: "累計")
                    Divider()
                    StatItem(icon: "🎯", value: profile?.targetBodyType ?? "-", label: "体型目標")
                }
                .frame(height: 60)
            }

            // 基本情報
            Section("基本情報") {
                if isEditing {
                    // 編集モード
                    HStack {
                        Text("ニックネーム")
                        Spacer()
                        TextField("名前", text: $editName)
                            .multilineTextAlignment(.trailing)
                    }
                    HStack {
                        Text("年齢")
                        Spacer()
                        Stepper("\(editAge)歳", value: $editAge, in: 5...80)
                            .fixedSize()
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("身長")
                            Spacer()
                            Text(String(format: "%.0f cm", editHeight)).bold()
                        }
                        Slider(value: $editHeight, in: 140...210, step: 1).accentColor(.orange)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("体重")
                            Spacer()
                            Text(String(format: "%.1f kg", editWeight)).bold()
                        }
                        Slider(value: $editWeight, in: 30...150, step: 0.5).accentColor(.orange)
                    }
                } else {
                    // 表示モード
                    InfoRow(label: "ニックネーム", value: profile?.name ?? "-")
                    InfoRow(label: "年齢", value: "\(profile?.age ?? 0)歳")
                    InfoRow(label: "身長", value: String(format: "%.0f cm", profile?.height ?? 0))
                    InfoRow(label: "体重", value: String(format: "%.1f kg", profile?.weight ?? 0))
                }
            }

            // トレーニング設定
            Section("トレーニング設定") {
                if isEditing {
                    Picker("目標", selection: $editGoal) {
                        ForEach(WorkoutGoal.allCases) { g in
                            Text(g.rawValue).tag(g)
                        }
                    }
                    Picker("体型目標", selection: $editBodyType) {
                        ForEach(TargetBodyType.allCases) { b in
                            Text(b.rawValue).tag(b)
                        }
                    }
                    Picker("レベル", selection: $editRank) {
                        ForEach(MitchieRank.allCases) { r in
                            Text("Lv.\(r.rawValue) \(r.name)").tag(r)
                        }
                    }
                } else {
                    InfoRow(label: "目標", value: profile?.goal ?? "-")
                    InfoRow(label: "体型目標", value: profile?.targetBodyType ?? "-")
                    InfoRow(label: "レベル", value: "Lv.\(profile?.level ?? 1) \(MitchieRank(rawValue: profile?.level ?? 1)?.name ?? "")")
                }
            }


            // 通知
            Section {
                Toggle("毎日のリマインダー", isOn: $reminderEnabled)
                    .tint(.orange)
                if reminderEnabled {
                    DatePicker("通知する時刻", selection: $reminderTime, displayedComponents: .hourAndMinute)
                }
                if notificationDenied {
                    Button("通知がオフになっています。設定を開く") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .font(.footnote)
                }
            } header: {
                Text("通知")
            } footer: {
                Text("休んだ日は、責めずにやさしく声をかけるぜ。")
            }

            // 規約・サポート（URL が設定されているものだけ表示）
            if AppLinks.privacyPolicy != nil || AppLinks.terms != nil || AppLinks.support != nil {
                Section("このアプリについて") {
                    if let url = AppLinks.privacyPolicy { Link("プライバシーポリシー", destination: url) }
                    if let url = AppLinks.terms { Link("利用規約", destination: url) }
                    if let url = AppLinks.support { Link("サポート・お問い合わせ", destination: url) }
                }
            }

            // 健康・安全に関する注意
            Section {
                Text("本アプリは医療行為や診断を行うものではありません。持病・怪我・妊娠中など健康に不安がある場合は、利用前に医師に相談してください。運動中に痛みやめまい、息苦しさを感じたら、すぐに中止してください。AIが作るプランの正確性や効果は保証されません。")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } header: {
                Text("ご利用にあたって")
            }
        }
        .task { await syncNotificationState() }
        .onChange(of: reminderEnabled) { _, enabled in
            Task { await applyReminderToggle(enabled) }
        }
        .onChange(of: reminderTime) { _, newValue in
            NotificationService.reminderTime = Calendar.current.dateComponents([.hour, .minute], from: newValue)
            refreshReminders()
        }
        .navigationTitle("プロフィール")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button(isEditing ? "完了" : "編集") {
                    if isEditing { saveEdits() }
                    else { loadEdits() }
                    withAnimation { isEditing.toggle() }
                }
                .bold(isEditing)
            }
        }
    }

    // MARK: - 通知ロジック
    private static func date(from comps: DateComponents) -> Date {
        Calendar.current.date(bySettingHour: comps.hour ?? 19, minute: comps.minute ?? 0, second: 0, of: Date()) ?? Date()
    }

    /// 端末側の通知許可の状態を、画面の表示に反映する
    private func syncNotificationState() async {
        let status = await NotificationService.authorizationStatus()
        notificationDenied = (status == .denied)
        if status == .denied, reminderEnabled {
            reminderEnabled = false
            NotificationService.isReminderEnabled = false
        }
    }

    private func applyReminderToggle(_ enabled: Bool) async {
        if enabled {
            var status = await NotificationService.authorizationStatus()
            if status == .notDetermined {
                _ = await NotificationService.requestAuthorization()
                status = await NotificationService.authorizationStatus()
            }
            guard status == .authorized || status == .provisional else {
                // 許可がないときはスイッチを戻し、設定アプリへの案内を出す
                notificationDenied = true
                reminderEnabled = false
                NotificationService.isReminderEnabled = false
                return
            }
            notificationDenied = false
            NotificationService.isReminderEnabled = true
            refreshReminders()
        } else {
            NotificationService.isReminderEnabled = false
            NotificationService.cancelAll()
        }
    }

    private func refreshReminders() {
        let profile = profile
        let sessions = sessions
        Task { await NotificationService.refresh(profile: profile, sessions: sessions) }
    }

    // MARK: - 編集ロジック
    private func loadEdits() {
        guard let p = profile else { return }
        editName = p.name
        editAge = p.age
        editHeight = p.height
        editWeight = p.weight
        editGoal = WorkoutGoal(rawValue: p.goal) ?? .health
        editBodyType = TargetBodyType(rawValue: p.targetBodyType) ?? .athlete
        editRank = MitchieRank(rawValue: p.level) ?? .lv1
    }

    private func saveEdits() {
        guard let p = profile else { return }
        p.name = editName.isEmpty ? p.name : editName
        p.age = editAge
        TrackingService.updateAge(editAge)
        p.height = editHeight
        p.weight = editWeight
        p.goal = editGoal.rawValue
        p.targetBodyType = editBodyType.rawValue
        p.level = editRank.rawValue
        try? modelContext.save()
    }

}

// MARK: - サブビュー
private struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label).foregroundColor(.secondary)
            Spacer()
            Text(value).bold()
        }
    }
}

private struct StatItem: View {
    let icon: String
    let value: String
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text(icon)
            Text(value).font(.headline).bold()
            Text(label).font(.caption2).foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
