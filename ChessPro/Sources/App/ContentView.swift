import SwiftUI
import UIKit

struct ContentView: View {
    @State private var pos = Position(fen: "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
    @State private var sel: Int? = nil
    @State private var styleID = "magnus"
    @State private var depth = 16
    @State private var engineSide = 0
    @State private var score = "—"
    @State private var lastMove: (Int, Int)? = nil

    private let sides = ["off", "white", "black", "both"]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text("ChessPro").font(.system(.headline, design: .rounded))
                Spacer()
                Picker("Style", selection: $styleID) {
                    ForEach(Styles.all, id: \.id) { s in Text(s.name).tag(s.id) }
                }
                .pickerStyle(.menu)
            }
            .padding(.horizontal)

            board

            Picker("Plays", selection: $engineSide) {
                ForEach(0..<4) { i in Text(sides[i]).tag(i) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)

            HStack {
                Stepper("depth \(depth)", value: $depth, in: 10...22, step: 2)
                Spacer()
                Text(score).font(.system(.body, design: .monospaced))
            }
            .padding(.horizontal)
        }
        .padding(.vertical)
        .onAppear {
            StockfishBridge.shared().start()
            refresh()
        }
        .onChange(of: pos.fen) { _ in refresh() }
    }

    private var board: some View {
        let size = UIScreen.main.bounds.width - 24
        return VStack(spacing: 0) {
            ForEach(0..<8, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { f in
                        square(r * 8 + f).frame(width: size / 8, height: size / 8)
                    }
                }
            }
        }
        .overlay(Rectangle().stroke(Color.black.opacity(0.6), lineWidth: 1))
    }

    private func square(_ i: Int) -> some View {
        let light = (i / 8 + i % 8) % 2 == 0
        let piece = pos.board[i]
        return ZStack {
            Rectangle().fill(light ? Color(white: 0.93) : Color(red: 0.44, green: 0.61, blue: 0.44))
            if sel == i { Rectangle().fill(Color.yellow.opacity(0.4)) }
            if let lm = lastMove, lm.0 == i || lm.1 == i { Rectangle().fill(Color.blue.opacity(0.22)) }
            Text(piece == " " ? "" : glyph(piece))
                .font(.system(size: 30))
                .foregroundColor(piece.isUppercase ? .white : .black)
        }
        .contentShape(Rectangle())
        .onTapGesture { tapped(i) }
    }

    private func glyph(_ c: Character) -> String {
        let map: [Character: String] = ["K": "♔", "Q": "♕", "R": "♖", "B": "♗", "N": "♘", "P": "♙",
                                        "k": "♚", "q": "♛", "r": "♜", "b": "♝", "n": "♞", "p": "♟"]
        return map[c] ?? ""
    }

    private func sqIndex(_ s: String) -> Int? {
        guard s.count == 2, let f = s.first?.asciiValue, let r = s.last?.wholeNumberValue else { return nil }
        return (8 - r) * 8 + Int(f - 97)
    }

    private func tapped(_ i: Int) {
        let moves = pos.legalMoves()
        if let s = sel {
            if let m = moves.first(where: { $0.from == s && $0.to == i && $0.promo == nil }) { play(m); return }
            if let m = moves.first(where: { $0.from == s && $0.to == i && $0.promo == "q" }) { play(m); return }
        }
        if pos.board[i] != " ", pos.board[i].isUppercase == pos.whiteToMove { sel = i } else { sel = nil }
    }

    private func play(_ m: Move) {
        lastMove = (m.from, m.to)
        sel = nil
        pos = pos.make(m)
    }

    private func refresh() {
        sel = nil
        if pos.legalMoves().isEmpty { score = "game over"; return }
        let fen = pos.fen
        let profile = Styles.profile(id: styleID)
        StockfishBridge.shared().analyzeFEN(fen, multipv: 4, depth: Int32(depth)) { dicts, _ in
            guard pos.fen == fen else { return }
            let cands = dicts.compactMap { Candidate(dict: ($0 as? [String: Any]) ?? [:]) }
            guard !cands.isEmpty else { return }
            let pick = MoveChooser.pick(
                candidates: cands,
                profile: profile,
                isCapture: { uci in
                    guard let to = sqIndex(String(uci.prefix(2))) else { return false }
                    return pos.board[to] != " "
                },
                isCheck: { uci in
                    let test = Position(fen: fen)
                    guard let m = test.legalMoves().first(where: { $0.uci == uci }) else { return false }
                    return test.make(m).inCheck(white: !test.whiteToMove)
                })
            guard let pick = pick else { return }
            if let m = pick.mate { score = "#\(m)" }
            else if let cp = pick.cp { score = String(format: "%+.2f", Double(cp) / 100.0) }
            let auto = engineSide == 3
                || (engineSide == 1 && pos.whiteToMove)
                || (engineSide == 2 && !pos.whiteToMove)
            if auto {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    guard pos.fen == fen,
                          let m = pos.legalMoves().first(where: { $0.uci == pick.move }) else { return }
                    play(m)
                }
            }
        }
    }
}
