import Foundation

struct Candidate {
    let move: String
    let cp: Int?
    let mate: Int?
    let pv: [String]
    let depth: Int

    var scoreForOrdering: Int {
        if let m = mate { return m > 0 ? 100000 - m : -100000 - m }
        return cp ?? 0
    }

    init?(dict: [String: Any]) {
        guard let move = dict["move"] as? String, !move.isEmpty else { return nil }
        self.move = move
        self.cp = (dict["cp"] as? NSNumber)?.intValue
        self.mate = (dict["mate"] as? NSNumber)?.intValue
        self.pv = (dict["pv"] as? [String]) ?? []
        self.depth = (dict["depth"] as? NSNumber)?.intValue ?? 0
    }
}
