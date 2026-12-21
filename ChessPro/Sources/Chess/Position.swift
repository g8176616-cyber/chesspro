import Foundation

struct Move: Hashable {
    let from: Int
    let to: Int
    var promo: Character? = nil
    var uci: String {
        func sq(_ i: Int) -> String { String(UnicodeScalar(UInt8(97 + i % 8))) + String(8 - i / 8) }
        return sq(from) + sq(to) + (promo.map { String($0).lowercased() } ?? "")
    }
}

private let knightD = [(-2,-1),(-2,1),(-1,-2),(-1,2),(1,-2),(1,2),(2,-1),(2,1)]
private let kingD = [(-1,-1),(-1,0),(-1,1),(0,-1),(0,1),(1,-1),(1,0),(1,1)]
private let bishopD = [(-1,-1),(-1,1),(1,-1),(1,1)]
private let rookD = [(-1,0),(1,0),(0,-1),(0,1)]

struct Position {
    var board: [Character] = Array(repeating: " ", count: 64)
    var whiteToMove = true
    var castling: UInt8 = 0
    var ep = -1
    var halfmove = 0
    var fullmove = 1

    init(fen: String) {
        let parts = fen.split(separator: " ").map(String.init)
        var i = 0
        for ch in parts[0] {
            if ch == "/" { continue }
            if let d = ch.wholeNumberValue, d > 0 { i += d }
            else if i < 64 { board[i] = ch; i += 1 }
        }
        whiteToMove = parts.count > 1 && parts[1] == "w"
        if parts.count > 2 {
            if parts[2].contains("K") { castling |= 1 }
            if parts[2].contains("Q") { castling |= 2 }
            if parts[2].contains("k") { castling |= 4 }
            if parts[2].contains("q") { castling |= 8 }
        }
        if parts.count > 3, parts[3] != "-", let f = parts[3].first,
           let rank = parts[3].last?.wholeNumberValue {
            ep = (8 - rank) * 8 + Int(f.asciiValue! - 97)
        }
        halfmove = parts.count > 4 ? Int(parts[4]) ?? 0 : 0
        fullmove = parts.count > 5 ? Int(parts[5]) ?? 1 : 1
    }

    var fen: String {
        var s = ""
        for r in 0..<8 {
            var e = 0
            for f in 0..<8 {
                let c = board[r * 8 + f]
                if c == " " { e += 1; continue }
                if e > 0 { s += "\(e)"; e = 0 }
                s.append(c)
            }
            if e > 0 { s += "\(e)" }
            if r < 7 { s += "/" }
        }
        s += whiteToMove ? " w " : " b "
        var c = ""
        if castling & 1 != 0 { c += "K" }
        if castling & 2 != 0 { c += "Q" }
        if castling & 4 != 0 { c += "k" }
        if castling & 8 != 0 { c += "q" }
        s += c.isEmpty ? "-" : c
        s += " "
        s += ep >= 0 ? String(UnicodeScalar(UInt8(97 + ep % 8))) + String(8 - ep / 8) : "-"
        s += " \(halfmove) \(fullmove)"
        return s
    }

    func attacked(_ sq: Int, byWhite: Bool) -> Bool {
        let f = sq % 8, r = sq / 8
        let pr = byWhite ? r + 1 : r - 1
        if pr >= 0, pr < 8 {
            for df in [-1, 1] {
                let pf = f + df
                if pf >= 0, pf < 8, board[pr * 8 + pf] == (byWhite ? "P" : "p") { return true }
            }
        }
        for (dr, df) in knightD {
            let nf = f + df, nr = r + dr
            if nf >= 0, nf < 8, nr >= 0, nr < 8, board[nr * 8 + nf] == (byWhite ? "N" : "n") { return true }
        }
        for (dr, df) in kingD {
            let nf = f + df, nr = r + dr
            if nf >= 0, nf < 8, nr >= 0, nr < 8, board[nr * 8 + nf] == (byWhite ? "K" : "k") { return true }
        }
        for (dr, df) in bishopD {
            var nf = f + df, nr = r + dr
            while nf >= 0, nf < 8, nr >= 0, nr < 8 {
                let c = board[nr * 8 + nf]
                if c != " " {
                    if c.isUppercase == byWhite, "BQ".contains(c) { return true }
                    break
                }
                nf += df; nr += dr
            }
        }
        for (dr, df) in rookD {
            var nf = f + df, nr = r + dr
            while nf >= 0, nf < 8, nr >= 0, nr < 8 {
                let c = board[nr * 8 + nf]
                if c != " " {
                    if c.isUppercase == byWhite, "RQ".contains(c) { return true }
                    break
                }
                nf += df; nr += dr
            }
        }
        return false
    }

    func inCheck(white: Bool) -> Bool {
        guard let k = board.firstIndex(of: white ? "K" : "k") else { return true }
        return attacked(k, byWhite: !white)
    }

    private func push(_ i: Int, _ dr: Int, _ df: Int, _ out: inout [Move]) {
        let nf = i % 8 + df, nr = i / 8 + dr
        guard nf >= 0, nf < 8, nr >= 0, nr < 8 else { return }
        let t = nr * 8 + nf
        if board[t] == " " || board[t].isUppercase != whiteToMove {
            out.append(Move(from: i, to: t))
        }
    }

    func pseudoMoves() -> [Move] {
        var out: [Move] = []
        for i in 0..<64 {
            let p = board[i]
            if p == " " || p.isUppercase != whiteToMove { continue }
            let f = i % 8, r = i / 8
            let lp = Character(p.lowercased())
            if lp == "p" {
                let dir = whiteToMove ? -1 : 1
                let start = whiteToMove ? 6 : 1
                let promo = whiteToMove ? 0 : 7
                let one = i + dir * 8
                if one >= 0, one < 64, board[one] == " " {
                    if one / 8 == promo {
                        for q in ["q", "r", "b", "n"] { out.append(Move(from: i, to: one, promo: Character(q))) }
                    } else {
                        out.append(Move(from: i, to: one))
                        if r == start, board[i + dir * 16] == " " { out.append(Move(from: i, to: i + dir * 16)) }
                    }
                }
                for df in [-1, 1] {
                    let nf = f + df
                    guard nf >= 0, nf < 8 else { continue }
                    let t = one + df
                    guard t >= 0, t < 64 else { continue }
                    if board[t] != " ", board[t].isUppercase != whiteToMove {
                        if t / 8 == promo {
                            for q in ["q", "r", "b", "n"] { out.append(Move(from: i, to: t, promo: Character(q))) }
                        } else { out.append(Move(from: i, to: t)) }
                    } else if t == ep, board[t] == " " {
                        out.append(Move(from: i, to: t))
                    }
                }
            } else if lp == "n" {
                for (dr, df) in knightD { push(i, dr, df, &out) }
            } else if lp == "k" {
                for (dr, df) in kingD { push(i, dr, df, &out) }
                if whiteToMove, i == 60 {
                    if castling & 1 != 0, board[61] == " ", board[62] == " ", board[63] == "R",
                       !attacked(60, byWhite: false), !attacked(61, byWhite: false), !attacked(62, byWhite: false) {
                        out.append(Move(from: 60, to: 62))
                    }
                    if castling & 2 != 0, board[59] == " ", board[58] == " ", board[57] == " ", board[56] == "R",
                       !attacked(60, byWhite: false), !attacked(59, byWhite: false), !attacked(58, byWhite: false) {
                        out.append(Move(from: 60, to: 58))
                    }
                }
                if !whiteToMove, i == 4 {
                    if castling & 4 != 0, board[5] == " ", board[6] == " ", board[7] == "r",
                       !attacked(4, byWhite: true), !attacked(5, byWhite: true), !attacked(6, byWhite: true) {
                        out.append(Move(from: 4, to: 6))
                    }
                    if castling & 8 != 0, board[3] == " ", board[2] == " ", board[1] == " ", board[0] == "r",
                       !attacked(4, byWhite: true), !attacked(3, byWhite: true), !attacked(2, byWhite: true) {
                        out.append(Move(from: 4, to: 2))
                    }
                }
            } else {
                let deltas = lp == "b" ? bishopD : (lp == "r" ? rookD : bishopD + rookD)
                for (dr, df) in deltas {
                    var nf = f + df, nr = r + dr
                    while nf >= 0, nf < 8, nr >= 0, nr < 8 {
                        let t = nr * 8 + nf
                        if board[t] == " " { out.append(Move(from: i, to: t)) }
                        else {
                            if board[t].isUppercase != whiteToMove { out.append(Move(from: i, to: t)) }
                            break
                        }
                        nf += df; nr += dr
                    }
                }
            }
        }
        return out
    }

    func legalMoves() -> [Move] {
        pseudoMoves().filter { !make($0).inCheck(white: whiteToMove) }
    }

    func make(_ m: Move) -> Position {
        var p = self
        let piece = board[m.from]
        let wasCapture = board[m.to] != " "
        p.board[m.from] = " "
        if Character(piece.lowercased()) == "p", m.to == ep, !wasCapture {
            p.board[m.to + (whiteToMove ? 8 : -8)] = " "
        }
        p.board[m.to] = m.promo ?? piece
        if piece == "K" {
            p.castling &= ~3
            if m.to == 62 { p.board[63] = " "; p.board[61] = "R" }
            if m.to == 58 { p.board[56] = " "; p.board[59] = "R" }
        } else if piece == "k" {
            p.castling &= ~12
            if m.to == 6 { p.board[7] = " "; p.board[5] = "r" }
            if m.to == 2 { p.board[0] = " "; p.board[3] = "r" }
        }
        if m.from == 63 || m.to == 63 { p.castling &= ~1 }
        if m.from == 56 || m.to == 56 { p.castling &= ~2 }
        if m.from == 7 || m.to == 7 { p.castling &= ~4 }
        if m.from == 0 || m.to == 0 { p.castling &= ~8 }
        p.ep = -1
        if Character(piece.lowercased()) == "p", abs(m.to - m.from) == 16 {
            p.ep = (m.to + m.from) / 2
        }
        p.halfmove = (Character(piece.lowercased()) == "p" || wasCapture) ? 0 : halfmove + 1
        if !whiteToMove { p.fullmove += 1 }
        p.whiteToMove.toggle()
        return p
    }
}
