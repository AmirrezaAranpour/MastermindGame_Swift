import Foundation

struct CreateGameResponse: Codable { let game_id: String }
struct GuessRequest: Codable { let game_id: String; let guess: String }
struct GuessResponse: Codable { let black: Int; let white: Int }
struct ErrorResponse: Codable { let error: String }

enum HTTPMethod: String { case GET, POST, DELETE }

struct APIClient {
    static let baseURL = URL(string: "https://mastermind.darkube.app")!
    static let dec = JSONDecoder()
    static let enc = JSONEncoder()

    @discardableResult
    static func request(method: HTTPMethod, path: String, body: Data? = nil) -> (Data?, HTTPURLResponse?, Error?) {
        let url = baseURL.appendingPathComponent(path)
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.httpMethod = method.rawValue
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        let sem = DispatchSemaphore(value: 0)
        var out: Data?; var resp: HTTPURLResponse?; var err: Error?
        URLSession.shared.dataTask(with: req) { d, r, e in
            out = d; resp = r as? HTTPURLResponse; err = e
            sem.signal()
        }.resume()
        sem.wait()
        return (out, resp, err)
    }

    static func createGame() throws -> String {
        let (data, resp, err) = request(method: .POST, path: "game")
        if let err = err { throw err }
        guard let r = resp else { throw NSError(domain: "API", code: -1, userInfo: [NSLocalizedDescriptionKey: "No response"]) }
        guard (200...299).contains(r.statusCode), let data = data else {
            if let data = data, let e = try? dec.decode(ErrorResponse.self, from: data) {
                throw NSError(domain: "API", code: r.statusCode, userInfo: [NSLocalizedDescriptionKey: e.error])
            }
            throw NSError(domain: "API", code: r.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(r.statusCode)"])
        }
        return try dec.decode(CreateGameResponse.self, from: data).game_id
    }

    static func submitGuess(gameId: String, guess: String) throws -> GuessResponse {
        let body = try enc.encode(GuessRequest(game_id: gameId, guess: guess))
        let (data, resp, err) = request(method: .POST, path: "guess", body: body)
        if let err = err { throw err }
        guard let r = resp else { throw NSError(domain: "API", code: -1, userInfo: [NSLocalizedDescriptionKey: "No response"]) }
        guard r.statusCode == 200, let data = data else {
            if let data = data, let e = try? dec.decode(ErrorResponse.self, from: data) {
                throw NSError(domain: "API", code: r.statusCode, userInfo: [NSLocalizedDescriptionKey: e.error])
            }
            throw NSError(domain: "API", code: r.statusCode, userInfo: [NSLocalizedDescriptionKey: "HTTP \(r.statusCode)"])
        }
        return try dec.decode(GuessResponse.self, from: data)
    }

    static func deleteGame(gameId: String) { _ = request(method: .DELETE, path: "game/\(gameId)") }
}

func readTrimmed() -> String? {
    guard let line = readLine() else { return nil }
    return line.trimmingCharacters(in: .whitespacesAndNewlines)
}
func isExit(_ t: String) -> Bool { ["exit","quit","q"].contains(t.lowercased()) }

func showRules() {
    print(#"""
─────────────────────────────────────────────────────────
🎯 قوانین بازی Mastermind
• کد مخفی ۴ رقمی است.
• هر رقم بین ۱ تا ۶.
• پس از هر حدس:
  - B (مهره سیاه) = رقم درست در جای درست
  - W (مهره سفید) = رقم درست در جای اشتباه
• در هر لحظه می‌توانید exit بزنید.
• دستورات: rules, help, exit
─────────────────────────────────────────────────────────
"""#)
}

func validateGuess(_ s: String) -> Bool {
    guard s.count == 4 else { return false }
    for ch in s { if ch < "1" || ch > "6" { return false } }
    return true
}

func play() {
    print("🧠 Mastermind CLI (Swift) – Using https://mastermind.darkube.app")
    showRules()

    var gameId: String? = nil
    defer { if let gid = gameId { APIClient.deleteGame(gameId: gid) } }

    while true {
        print("برای شروع بازی Enter را بزنید، یا exit: ", terminator: "")
        guard let cmd = readTrimmed() else { return }
        if isExit(cmd) { print("خداحافظ 👋"); return }

        do { gameId = try APIClient.createGame(); print("✅ بازی جدید ساخته شد. Game ID: \(gameId!)") }
        catch { print("❌ خطا در ساخت بازی: \(error.localizedDescription)"); continue }

        var attempts = 0
        while true {
            print("حدس خود را وارد کنید (۴ رقم ۱..۶) یا exit/help: ", terminator: "")
            guard let g = readTrimmed() else { continue }
            if isExit(g) { print("🔚 خروج."); return }
            if g == "help" || g == "rules" { showRules(); continue }
            guard validateGuess(g) else { print("⚠️ مثال صحیح: 1234"); continue }

            attempts += 1
            do {
                let r = try APIClient.submitGuess(gameId: gameId!, guess: g)
                print("🧩 پاسخ: B=\(r.black), W=\(r.white)")
                if r.black == 4 {
                    print("🏆 آفرین! در \(attempts) تلاش.")
                    APIClient.deleteGame(gameId: gameId!)
                    gameId = nil
                    break
                }
            } catch {
                print("❌ خطا در ارسال حدس: \(error.localizedDescription)")
                let nserr = error as NSError
                if nserr.domain == "API", nserr.code == 404 { print("ℹ️ بازی روی سرور یافت نشد."); gameId = nil; break }
            }
        }
    }
}

play()
