import Foundation

struct StyleProfile {
    let id: String
    let name: String
    let tagline: String
    let aggression: Double
    let sacrifice: Double
    let randomness: Double
    let contempt: Int
    let book: [String]
}

enum Styles {
    static let all: [StyleProfile] = [
        StyleProfile(id: "magnus", name: "Magnus", tagline: "grind, squeeze, no weaknesses",
                     aggression: 0.35, sacrifice: 0.15, randomness: 0.05, contempt: 30,
                     book: ["e2e4 e7e5 g1f3 b8c6 f1b5", "d2d4 g8f6 c2c4 e7e6"]),
        StyleProfile(id: "tal", name: "Tal", tagline: "sacrifice first, calculate later",
                     aggression: 0.95, sacrifice: 0.85, randomness: 0.30, contempt: 60,
                     book: ["e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4"]),
        StyleProfile(id: "kasparov", name: "Kasparov", tagline: "initiative above material",
                     aggression: 0.85, sacrifice: 0.60, randomness: 0.20, contempt: 50,
                     book: ["e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3"]),
        StyleProfile(id: "fischer", name: "Fischer", tagline: "precision, no mercy",
                     aggression: 0.60, sacrifice: 0.25, randomness: 0.08, contempt: 40,
                     book: ["e2e4 c7c5 g1f3 d7d6 d2d4 c5d4 f3d4 g8f6 b1c3 a7a6"]),
        StyleProfile(id: "petrosian", name: "Petrosian", tagline: "prophylaxis, iron defense",
                     aggression: 0.15, sacrifice: 0.05, randomness: 0.04, contempt: 10,
                     book: ["d2d4 g8f6 c2c4 e7e6 g1f3 b7b6"]),
        StyleProfile(id: "nakamura", name: "Nakamura", tagline: "speed, tricks, tempo",
                     aggression: 0.75, sacrifice: 0.45, randomness: 0.25, contempt: 45,
                     book: ["e2e4 e7e5 g1f3 b8c6 f1c4 f8c5"]),
        StyleProfile(id: "ding", name: "Ding", tagline: "quiet pressure, endgame truth",
                     aggression: 0.30, sacrifice: 0.10, randomness: 0.06, contempt: 20,
                     book: ["d2d4 g8f6 c2c4 e7e6 g2g3"]),
        StyleProfile(id: "caruana", name: "Caruana", tagline: "preparation, clean conversion",
                     aggression: 0.55, sacrifice: 0.20, randomness: 0.08, contempt: 35,
                     book: ["e2e4 e7e5 g1f3 b8c6 f1b5 a7a6"])
    ]

    static func profile(id: String) -> StyleProfile {
        all.first { $0.id == id } ?? all[0]
    }
}

enum MoveChooser {
    static func bookMove(history: [String], profile: StyleProfile) -> String? {
        for line in profile.book {
            let moves = line.split(separator: " ").map(String.init)
            guard history.count < moves.count else { continue }
            if Array(moves.prefix(history.count)) == history {
                return moves[history.count]
            }
        }
        return nil
    }

    static func pick(candidates: [Candidate],
                     profile: StyleProfile,
                     isCapture: (String) -> Bool,
                     isCheck: (String) -> Bool) -> Candidate? {
        guard let best = candidates.max(by: { $0.scoreForOrdering < $1.scoreForOrdering }) else { return nil }
        guard candidates.count > 1 else { return best }

        let bestScore = Double(best.scoreForOrdering)
        let noise = 20.0 + profile.randomness * 220.0
        let allowedDrop = profile.sacrifice * 140.0

        var weighted: [(Candidate, Double)] = []
        for c in candidates {
            let gap = bestScore - Double(c.scoreForOrdering)
            if gap > allowedDrop { continue }
            var w = exp(-gap / noise)
            if isCapture(c.move) { w *= 1.0 + profile.aggression * 1.6 }
            if isCheck(c.move) { w *= 1.0 + profile.aggression * 0.8 }
            weighted.append((c, w))
        }
        guard !weighted.isEmpty else { return best }
        let total = weighted.reduce(0.0) { $0 + $1.1 }
        var roll = Double.random(in: 0..<total)
        for (c, w) in weighted {
            roll -= w
            if roll <= 0 { return c }
        }
        return best
    }
}
