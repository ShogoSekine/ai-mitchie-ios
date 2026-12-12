import Foundation

/// みっちーの固定メッセージ（API を使わず、端末内で完結する）
enum MitchieMessages {

    // MARK: - 完了後の褒めメッセージ
    private static let praises: [String] = [
        "よくやった！今日の君の努力は最高だぜ！その一歩が未来を変える！💪",
        "完走おめでとう！やり切った君は、昨日の君より確実に強いぜ！🔥",
        "最高だ！今日やった事実は、誰にも消せない君の財産だぜ！✨",
        "ナイスファイト！汗をかいた分だけ、体は必ず応えてくれるぜ！👊",
        "やったな！始めるのが一番大変なのに、君は最後までやり切った！🚀",
        "素晴らしい！今日の君、めちゃくちゃカッコよかったぜ！😆",
        "お疲れさま！しっかり休んで、また明日も一緒にいこうぜ！🍵",
        "さすがだ！コツコツ積み上げる君を、俺はずっと見てるぜ！🌟",
    ]

    /// 完了日ごとの褒めメッセージ。セット数を入れた一言を添えることがある
    static func praise(completedSets: Int) -> String {
        let base = praises.randomElement() ?? praises[0]
        guard completedSets > 0, Bool.random() else { return base }
        return "\(completedSets)セット、全部やり切ったな！\n" + base
    }

    // MARK: - 休んだ後のフォローメッセージ
    private static let shortBreak: [String] = [
        "久しぶりだな！でも戻ってきてくれて最高だぜ！一緒にまた走り出そう！🔥",
        "ちょっと休んだだけさ。大事なのは、また始めることだぜ！💪",
        "おかえり！今日の一歩が、また君の流れを作るぜ！✨",
    ]

    private static let longBreak: [String] = [
        "よく戻ってきてくれたな！間が空いても、君の積み上げは消えてないぜ！🌟",
        "待ってたぜ！今日は軽めでもいい、また始めたことが一番えらい！👊",
        "おかえり！ゼロからじゃない、君には今までの経験があるぜ！🚀",
    ]

    // MARK: - 通知の文面
    private static let reminders: [String] = [
        "今日のトレーニングの時間だぜ！5分だけでも、一緒にやろう！💪",
        "準備はいいか？今日の一歩を踏み出そうぜ！🔥",
        "みっちーが待ってるぜ！無理せず、できる分だけでOK！👊",
        "今日も少しだけ動こう！続けることが一番の力だぜ！🌟",
    ]

    /// 休んだ日の声かけ。責めずに、戻りやすい言い方にする
    private static let gentleNudges: [String] = [
        "元気にしてるか？気が向いたら、軽くひと動きしてみようぜ。待ってるぜ！🍵",
        "休んでも大丈夫だぜ。また始めたくなったら、いつでも戻っておいで！✨",
        "ちょっと間が空いても、君の積み上げは消えてないぜ。今日は軽めでもOK！🌱",
    ]

    static func reminder() -> String {
        reminders.randomElement() ?? reminders[0]
    }

    static func gentleNudge(daysOff: Int) -> String {
        gentleNudges.randomElement() ?? gentleNudges[0]
    }

    static func followup(daysOff: Int) -> String {
        let pool = daysOff >= 7 ? longBreak : shortBreak
        return pool.randomElement() ?? pool[0]
    }
}
