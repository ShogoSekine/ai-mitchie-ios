import SwiftUI
import Combine
import SwiftData
import AudioToolbox
import UIKit

struct WorkoutTimerView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.modelContext) private var modelContext
    let session: DailySessionModel

    @State private var currentExerciseIndex = 0
    @State private var currentSet = 1
    @State private var isResting = false
    @State private var timeLeft: Double = 0
    @State private var totalDuration: Double = 0
    @State private var timerRunning = false
    @State private var isFinished = false
    @State private var finishDuration: TimeInterval = 0
    @State private var startTime: Date?
    @State private var stepEnd: Date?          // 現在のステップの終了予定時刻（実時間基準）
    @State private var pauseStart: Date?
    @State private var pausedTotal: TimeInterval = 0
    @State private var tickState = TickState()   // 参照型：更新しても再描画を起こさない
    @State private var showQuitConfirm = false

    // howTo シート
    @State private var showHowTo = false

    // 全体進捗管理
    @State private var currentStepCount = 1
    private var totalSteps: Int {
        session.exercises.map { $0.sets }.reduce(0, +)
    }

    // モチベーションメッセージ
    @State private var mitchieMotivation: String = ""
    let motivations = [
        "あと少し！君の筋肉が輝いてるぜ！✨",
        "呼吸を止めるな！酸素を細胞に送り込め！🔥",
        "限界の先にある景色、一緒に見ようぜ！🌅",
        "その汗、ダイヤモンドより美しいぜ！💎",
        "いいぞ！君の努力は裏切らない、俺が保証する！👊",
        "キツい時こそ笑え！筋肉が喜んでる証拠だ！😆",
        "今の君、世界で一番カッコいいぜ！🚀"
    ]

    let timer = Timer.publish(every: 0.25, on: .main, in: .common).autoconnect()

    private var currentExercise: ExerciseModel? {
        guard currentExerciseIndex < session.exercises.count else { return nil }
        return session.exercises[currentExerciseIndex]
    }

    var body: some View {
        if session.isRestDay {
            VStack(spacing: 16) {
                Image(systemName: "bed.double")
                    .font(.system(size: 56))
                    .foregroundColor(.gray)
                Text("本日はお休みです")
                    .font(.title2).bold()
                Text("今日のトレーニングは完了扱いです。体をしっかり休めて、次の一歩に備えようぜ！")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                Button("戻る") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
            .background(Color(white: 0.97).ignoresSafeArea())
            .onAppear {
                session.markAsCompletedIfRestDay(in: modelContext)
            }
        } else if !session.canStartWorkout {
            VStack(spacing: 16) {
                Image(systemName: "lock.circle")
                    .font(.system(size: 56))
                    .foregroundColor(.gray)
                Text(session.isCompleted ? "このトレーニングは完了済みだぜ！" : "まだこの日のトレーニングは開始できません")
                    .font(.title2).bold()
                    .multilineTextAlignment(.center)
                Text(session.isCompleted ? "次の予定日にまた会おう！" : "予定日になったら始められるぜ。")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                Button("戻る") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
            .background(Color(white: 0.97).ignoresSafeArea())
        } else {
            ZStack {
                Color(white: 0.97).ignoresSafeArea()

                GeometryReader { geo in
                // 小さい画面（SE等）では円とメッセージ欄を縮小する
                let scale = min(1, max(0.6, (geo.size.height - 50) / 640))
                VStack(spacing: 20 * scale) {
                // --- 進捗インジケーターエリア ---
                HStack(spacing: 30) {
                    VStack {
                        Text("この種目")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        if let ex = currentExercise, !isResting {
                            Text("あと \(ex.sets - currentSet + 1) セット")
                                .font(.headline)
                                .foregroundColor(.orange)
                        } else {
                            Text("-")
                                .font(.headline)
                                .foregroundColor(.gray)
                        }
                    }

                    Divider().frame(height: 30)

                    VStack {
                        Text("ミッション完了まで")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text("あと \(totalSteps - currentStepCount + 1) セット")
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                }
                .padding()
                .background(Color.white)
                .cornerRadius(15)
                .shadow(color: .black.opacity(0.05), radius: 5)
                .padding(.top)

                // 種目名 + ℹ️ ボタン
                VStack(spacing: 4) {
                    Text("Day \(session.dayNumber)")
                        .font(.subheadline).bold().foregroundColor(.gray)
                    HStack(spacing: 8) {
                        Text(isResting ? "リラックス・タイム" : (currentExercise?.name ?? ""))
                            .font(.system(size: 30, weight: .black, design: .rounded))
                            .foregroundColor(isResting ? .blue : .orange)
                            .multilineTextAlignment(.center)

                        // ℹ️ ボタン（運動中・howTo がある場合のみ表示）
                        if !isResting, let ex = currentExercise, !ex.howTo.isEmpty {
                            Button(action: { showHowTo = true }) {
                                Image(systemName: "info.circle")
                                    .font(.title3)
                                    .foregroundColor(.orange.opacity(0.7))
                            }
                        }
                    }
                }

                // 円形タイマー
                TimerRing(
                    stepEnd: timerRunning ? stepEnd : nil,
                    pausedTimeLeft: timeLeft,
                    totalDuration: totalDuration,
                    color: isResting ? .blue : .orange,
                    numberSize: 80 * scale
                )
                .frame(width: 240 * scale, height: 240 * scale)

                // Mitchieのメッセージエリア
                Text(mitchieMotivation)
                    .font(.headline)
                    .italic()
                    .multilineTextAlignment(.center)
                    .frame(height: 100 * scale)
                    .padding(scale < 1 ? 8 : 16)
                    .background(Color.white)
                    .cornerRadius(15)
                    .shadow(color: .black.opacity(0.05), radius: 5)
                    .padding(.horizontal)

                Spacer()

                Button(action: toggleRunning) {
                    Label(timerRunning ? "一時停止" : "スタート！",
                          systemImage: timerRunning ? "pause.fill" : "play.fill")
                        .font(.title3).bold()
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(timerRunning ? Color.secondary : Color.orange)
                        .foregroundColor(.white)
                        .cornerRadius(15)
                }
                .padding(.horizontal, 40)
                .padding(.bottom, 20)
            }
            // バナー広告（高さ50）と重ならないよう余白を確保
            .padding(.bottom, 50)
            .frame(width: geo.size.width, height: geo.size.height)
                }

            // 完了画面へは .navigationDestination で遷移（.constant(true) を使わない）
            }
            .navigationDestination(isPresented: $isFinished) {
                WorkoutCompleteView(session: session, duration: finishDuration)
            }
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: requestQuit) {
                        HStack(spacing: 2) {
                            Image(systemName: "chevron.left")
                            Text("戻る")
                        }
                    }
                }
            }
            .confirmationDialog("トレーニングをやめる？", isPresented: $showQuitConfirm, titleVisibility: .visible) {
                Button("やめる", role: .destructive) { dismiss() }
                Button("続ける", role: .cancel) { }
            } message: {
                Text("ここまでの進捗は保存されないぜ。")
            }
            .onAppear {
                UIApplication.shared.isIdleTimerDisabled = true   // 運動中は画面を消さない
                setupNextStep()
            }
            .onDisappear {
                UIApplication.shared.isIdleTimerDisabled = false
            }
            .onReceive(timer) { _ in tick() }
            .sheet(isPresented: $showHowTo) {
                if let ex = currentExercise {
                    ExerciseHowToSheet(exercise: ex)
                }
            }
        }
    }

    // MARK: - ロジック
    private func hasProgress() -> Bool {
        startTime != nil && !isFinished
    }

    func requestQuit() {
        if hasProgress() {
            showQuitConfirm = true
        } else {
            dismiss()
        }
    }

    func toggleRunning() {
        let now = Date()
        if timerRunning {
            // 一時停止：残り時間を確定
            if let end = stepEnd { timeLeft = max(0, end.timeIntervalSince(now)) }
            stepEnd = nil
            pauseStart = now
            timerRunning = false
        } else {
            if startTime == nil {
                startTime = now
                AnalyticsService.workoutStarted(dayNumber: session.dayNumber)
            }
            if let ps = pauseStart {
                pausedTotal += now.timeIntervalSince(ps)
                pauseStart = nil
            }
            stepEnd = now.addingTimeInterval(timeLeft)
            timerRunning = true
            cue(.start)
        }
    }

    /// 実時間ベースで残り時間を更新（バックグラウンド復帰時は経過した複数ステップ分を進める）
    func tick() {
        guard timerRunning, !isFinished else { return }
        let now = Date()
        while !isFinished, let end = stepEnd, end <= now {
            handleStepCompletion()
        }
        guard !isFinished, let end = stepEnd else { return }
        // timeLeft（@State）は更新しない：毎tickの全体再描画を避け、表示は TimerRing が担当する
        let shown = Int(ceil(max(0, end.timeIntervalSince(now))))
        if shown != tickState.lastShownSecond {
            tickState.lastShownSecond = shown
            if shown >= 1 && shown <= 3 { cue(.countdown) }
            if shown > 0 && shown % 10 == 0 && !isResting { updateMotivation() }
        }
    }

    func setupNextStep() {
        guard let currentExercise else { return }
        let duration = Double(max(1, isResting ? currentExercise.restSeconds : currentExercise.workSeconds))
        timeLeft = duration
        totalDuration = duration
        if isResting {
            mitchieMotivation = "しっかり休んで、次の爆発に備えようぜ！🍵"
        } else {
            updateMotivation()
        }
        // 実行中なら前ステップの終了時刻から連続させる（ずれを蓄積させない）
        if timerRunning, let end = stepEnd {
            stepEnd = end.addingTimeInterval(duration)
        }
    }

    func handleStepCompletion() {
        guard let currentExercise else { return }
        if !isResting {
            let isLastSet = currentSet >= currentExercise.sets
            let isLastExercise = currentExerciseIndex + 1 >= session.exercises.count
            if isLastSet && isLastExercise {
                // 最後のセットの後は休憩を挟まず完了
                finishWorkout()
                return
            }
            isResting = true
            cue(.rest)
            setupNextStep()
        } else {
            isResting = false
            if currentSet < currentExercise.sets {
                currentSet += 1
            } else {
                currentExerciseIndex += 1
                currentSet = 1
            }
            currentStepCount += 1
            cue(.start)
            setupNextStep()
        }
    }

    private func finishWorkout() {
        let end = stepEnd ?? Date()
        timerRunning = false
        timeLeft = 0
        finishDuration = max(0, end.timeIntervalSince(startTime ?? end) - pausedTotal)
        cue(.finish)
        withAnimation(.spring()) {
            isFinished = true
        }
    }

    func updateMotivation() {
        mitchieMotivation = motivations.randomElement() ?? ""
    }

    // MARK: - 音・触覚の合図
    private enum Cue { case start, rest, countdown, finish }

    private func cue(_ cue: Cue) {
        switch cue {
        case .start:
            UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            AudioServicesPlaySystemSound(1113)
        case .rest:
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            AudioServicesPlaySystemSound(1114)
        case .countdown:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            AudioServicesPlaySystemSound(1103)
        case .finish:
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AudioServicesPlaySystemSound(1025)
        }
    }
}


// MARK: - tick間で共有する可変状態（参照型なので書き込んでも再描画されない）
private final class TickState {
    var lastShownSecond = -1
}

// MARK: - 円形タイマー（残り時間の描画をここに閉じ込める）
private struct TimerRing: View {
    let stepEnd: Date?          // 実行中のみ非nil
    let pausedTimeLeft: Double  // 停止中に表示する残り秒
    let totalDuration: Double
    let color: Color
    let numberSize: CGFloat

    var body: some View {
        // 実行中は描画のたびに実時間から残りを計算する。一時停止中は更新不要。
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: stepEnd == nil)) { context in
            let left = remaining(at: context.date)
            ZStack {
                Circle()
                    .stroke(lineWidth: 20)
                    .opacity(0.1)
                    .foregroundColor(color)

                Circle()
                    .trim(from: 0, to: CGFloat(left / max(totalDuration, 1)))
                    .stroke(style: StrokeStyle(lineWidth: 20, lineCap: .round))
                    .foregroundColor(color)
                    .rotationEffect(Angle(degrees: -90))

                VStack {
                    Text("\(Int(ceil(left)))")
                        .font(.system(size: numberSize, weight: .black, design: .rounded))
                    Text("SECONDS")
                        .font(.caption).bold()
                }
            }
        }
    }

    private func remaining(at date: Date) -> Double {
        guard let stepEnd else { return pausedTimeLeft }
        return max(0, min(totalDuration, stepEnd.timeIntervalSince(date)))
    }
}
