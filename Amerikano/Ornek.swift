#if DEBUG
import Foundation

/// Yalnızca simülatörde ekran görüntüsü almak için uydurma oyun verisi. Mağazaya giden uygulamada yoktur.
/// Kullanım: simctl launch <cihaz> <uygulama> -ornek tablo | kazanan | gecmis | tema
enum Ornek {
    private static let ad = UserDefaults.standard.string(forKey: "ornek")

    static var gorunum: String? {
        switch ad {
        case "tablo", "kazanan": return "play"
        case "gecmis": return "hist"
        case "tema": return "tema"
        default: return nil
        }
    }

    static var veri: [String: String]? {
        guard let ad else { return nil }
        let simdi = Date().timeIntervalSince1970 * 1000
        let gun = 86_400_000.0
        let oyunlar: [String: Any] = [
            "ornek1": oyun("ornek1", ["Ayşe", "Mehmet", "Zeynep", "Can"], el: 7, bas: simdi - 3_600_000, kayma: 0),
            "ornek2": oyun("ornek2", ["Ayşe", "Mehmet", "Zeynep", "Can"], el: 13, bas: simdi - 6 * gun, kayma: 1),
            "ornek3": oyun("ornek3", ["Zeynep", "Can", "Ayşe"], el: 13, bas: simdi - 13 * gun, kayma: 2),
        ]
        let tema: [String: Any] = ["pick": ["sade", "kiraz", "okyanus", "mocha"], "on": "sade", "u": 1]
        return [
            "games": metin(oyunlar),
            "cur": ad == "kazanan" ? "\"ornek2\"" : "\"ornek1\"",
            "tema": metin(tema),
        ]
    }

    private static func oyun(_ id: String, _ oyuncular: [String], el: Int, bas: Double, kayma: Int) -> [String: Any] {
        let kazanan = [0, 2, 1, 0, 3, 0, 2, 1, 0, 2, 3, 0, 1]
        let kalan = [27, 14, 35, 8, 42, 19, 6, 31, 23, 11, 38, 16, 25]
        var eller: [String: Any] = [:]
        for i in 0..<el {
            let k = (kazanan[i] + kayma) % oyuncular.count
            eller[String(i)] = oyuncular.indices.map { $0 == k ? -100 : kalan[(i * 3 + $0 * 5 + kayma) % kalan.count] }
        }
        let bitti = el == 13
        return [
            "id": id, "players": oyuncular, "hands": eller, "deal": ["0": 0], "show": true, "done": bitti,
            "startedAt": bas, "endedAt": bitti ? (bas + 5_400_000) as Any : NSNull() as Any, "u": bas,
        ]
    }

    private static func metin(_ x: Any) -> String {
        guard let d = try? JSONSerialization.data(withJSONObject: x) else { return "{}" }
        return String(data: d, encoding: .utf8) ?? "{}"
    }
}
#endif
