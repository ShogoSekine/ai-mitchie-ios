import Foundation

// MARK: - APIエラー型
enum APIError: Error, LocalizedError {
    case invalidURL
    case serverError(Int)
    case decodingError
    case networkError(Error)
    case configurationMissing
    case dailyLimitReached

    var errorDescription: String? {
        switch self {
        case .invalidURL:       return "URLが無効です"
        case .serverError(let code): return "サーバーエラー(\(code))"
        case .decodingError:    return "データの解析に失敗しました"
        case .networkError(let e): return e.localizedDescription
        case .configurationMissing: return "アプリの設定に問題があります。アプリを再インストールしてください"
        case .dailyLimitReached: return "今日はプランを作りすぎたみたいだぜ。明日またやってみてくれ！"
        }
    }
}

// MARK: - APIレスポンス用構造体

// 7日間プラン用
struct DailySessionDTO: Codable {
    let dayNumber: Int
    let mitchieQuote: String
    let exercises: [ExerciseDTO]
}

struct ExerciseDTO: Codable {
    let name: String
    let workSeconds: Int
    let restSeconds: Int
    let sets: Int
    let howTo: String

    // howTo が返ってこない旧データとの互換性
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name         = try c.decode(String.self, forKey: .name)
        workSeconds  = try c.decode(Int.self, forKey: .workSeconds)
        restSeconds  = try c.decode(Int.self, forKey: .restSeconds)
        sets         = try c.decode(Int.self, forKey: .sets)
        howTo        = (try? c.decodeIfPresent(String.self, forKey: .howTo)) ?? ""
    }
}

// MARK: - クライアントクラス
class MitchieAPIClient {
    static let shared = MitchieAPIClient()

    /// Info.plist から読む。欠けていてもクラッシュさせず、呼び出し側でエラーとして扱う。
    private func configValue(_ key: String) -> String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: key) as? String,
              !value.isEmpty, !value.hasPrefix("$(") else { return nil }
        return value
    }

    // MARK: - 共通リクエスト生成
    private func makeRequest(path: String, body: [String: Any]) throws -> URLRequest {
        guard let base = configValue("ApiGatewayUrl"), let apiKey = configValue("ApiGatewayKey") else {
            debugLog("ApiGatewayUrl / ApiGatewayKey が Info.plist（Config.xcconfig）に設定されていません")
            throw APIError.configurationMissing
        }
        let baseURL = base.hasSuffix("/") ? String(base.dropLast()) : base
        guard let url = URL(string: "\(baseURL)\(path)") else {
            throw APIError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.addValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        // リクエスト本文や API キーはログに出さない
        debugLog("POST \(path)")
        return request
    }

    private func perform(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw APIError.serverError(0)
            }
            guard http.statusCode == 200 else {
                throw APIError.serverError(http.statusCode)
            }
            return data
        } catch let e as APIError {
            throw e
        } catch {
            throw APIError.networkError(error)
        }
    }

    // MARK: - /plan: 7日間プラン生成
    func fetch7DayPlan(goal: String, level: Int) async throws -> [DailySessionDTO] {
        guard PlanRateLimiter.canGenerate else { throw APIError.dailyLimitReached }
        let request = try makeRequest(path: "/plan", body: ["goal": goal, "level": level, "days": 7])
        let data = try await perform(request)
        do {
            let sessions = try JSONDecoder().decode([DailySessionDTO].self, from: data)
            PlanRateLimiter.recordGeneration()
            debugLog("/plan: \(sessions.count)日分を取得")
            return sessions
        } catch {
            debugLog("/plan デコードエラー: \(error)")
            throw APIError.decodingError
        }
    }

    private func debugLog(_ message: String) {
        #if DEBUG
        print(message)
        #endif
    }
}

// MARK: - 端末側の生成回数制限
/// 1日あたりのプラン生成回数の上限（Bedrock の従量課金を守るための、端末側の一次防御）。
/// 本当の上限は API Gateway の使用量プラン側で必ず設定すること（アプリ側の制限は回避できる）。
enum PlanRateLimiter {
    static let dailyLimit = 5
    private static let dayKey = "planLimit.day"
    private static let countKey = "planLimit.count"

    private static var todayString: String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private static var countToday: Int {
        UserDefaults.standard.string(forKey: dayKey) == todayString
            ? UserDefaults.standard.integer(forKey: countKey) : 0
    }

    static var canGenerate: Bool { countToday < dailyLimit }

    static func recordGeneration() {
        UserDefaults.standard.set(todayString, forKey: dayKey)
        UserDefaults.standard.set(countToday + 1, forKey: countKey)
    }
}
