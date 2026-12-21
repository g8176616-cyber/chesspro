(() => {
  "use strict";
  if (window.__chessAssistLoaded) return;
  window.__chessAssistLoaded = true;

  const FILES = "abcdefgh";
  const state = {
    enabled: false,
    autoPlay: false,
    sideOverride: null,
    lastFen: null,
    best: null,
    side: "w",
    busy: false
  };

  const boardEl = () =>
    document.querySelector("chess-board") ||
    document.querySelector("wc-chess-board") ||
    document.querySelector(".board");

  const pieceCode = (el) => {
    const cls = [...el.classList];
    const color = cls.find((c) => c === "w" || c === "b");
    const type = cls.find((c) => c.length === 1 && "pnbrqk".includes(c));
    if (!color || !type) return null;
    return color === "w" ? type.toUpperCase() : type;
  };

  const squareOf = (el) => {
    const cls = [...el.classList].find((c) => /^square-\d\d$/.test(c));
    if (!cls) return null;
    const n = cls.slice(7);
    const file = parseInt(n[0], 10);
    const rank = parseInt(n[1], 10);
    if (file < 1 || file > 8 || rank < 1 || rank > 8) return null;
    return FILES[file - 1] + rank;
  };

  const squareNum = (sq) => `${FILES.indexOf(sq[0]) + 1}${sq[1]}`;

  const readBoard = () => {
    const board = boardEl();
    if (!board) return null;
    const pieces = board.querySelectorAll(".piece");
    if (!pieces.length) return null;
    const map = {};
    pieces.forEach((p) => {
      const sq = squareOf(p);
      const code = pieceCode(p);
      if (sq && code) map[sq] = code;
    });
    return Object.keys(map).length >= 2 ? map : null;
  };

  const flipped = () => {
    const board = boardEl();
    return !!board && (board.classList.contains("flipped") || board.getAttribute("flipped") !== null);
  };

  const detectSide = () => {
    if (state.sideOverride) { state.side = state.sideOverride; return; }
    const turn = document.querySelector(".clock-player-turn");
    if (turn) {
      const isWhite = !!turn.closest(".clock-white") ||
        [...turn.classList].some((c) => c.includes("white"));
      state.side = isWhite ? "w" : "b";
      return;
    }
    state.side = flipped() ? "b" : "w";
  };

  const toFen = (map) => {
    let fen = "";
    for (let rank = 8; rank >= 1; rank--) {
      let empty = 0;
      for (let f = 0; f < 8; f++) {
        const p = map[FILES[f] + rank];
        if (p) {
          if (empty) { fen += empty; empty = 0; }
          fen += p;
        } else empty++;
      }
      if (empty) fen += empty;
      if (rank > 1) fen += "/";
    }
    return `${fen} ${state.side} - - 0 1`;
  };

  const cloudEval = async (fen) => {
    try {
      const url = `https://lichess.org/api/cloud-eval?fen=${encodeURIComponent(fen)}&multiPv=1`;
      const res = await fetch(url, { headers: { Accept: "application/json" } });
      if (!res.ok) return null;
      const data = await res.json();
      if (!data || !data.pvs || !data.pvs.length) return null;
      const pv = data.pvs[0];
      return {
        depth: data.depth,
        move: pv.moves.split(" ")[0],
        cp: pv.cp,
        mate: pv.mate
      };
    } catch (e) {
      return null;
    }
  };

  let overlay = null;
  let arrowLayer = null;

  const ensureOverlay = () => {
    if (overlay) return;
    overlay = document.createElement("div");
    overlay.style.cssText = "position:fixed;inset:0;pointer-events:none;z-index:2147483000";
    arrowLayer = document.createElementNS("http://www.w3.org/2000/svg", "svg");
    arrowLayer.setAttribute("width", "100%");
    arrowLayer.setAttribute("height", "100%");
    arrowLayer.style.cssText = "position:absolute;inset:0;overflow:visible";
    overlay.appendChild(arrowLayer);
    document.documentElement.appendChild(overlay);
  };

  const squareCenter = (sq) => {
    const board = boardEl();
    if (!board) return null;
    const r = board.getBoundingClientRect();
    const cell = r.width / 8;
    let file = FILES.indexOf(sq[0]);
    let rank = parseInt(sq[1], 10);
    if (flipped()) { file = 7 - file; rank = 9 - rank; }
    return {
      x: r.left + (file + 0.5) * cell,
      y: r.top + (8 - rank + 0.5) * cell
    };
  };

  const drawArrow = (uci) => {
    ensureOverlay();
    arrowLayer.innerHTML = "";
    if (!uci || uci.length < 4) return;
    const a = squareCenter(uci.slice(0, 2));
    const b = squareCenter(uci.slice(2, 4));
    if (!a || !b) return;
    const ns = "http://www.w3.org/2000/svg";
    const line = document.createElementNS(ns, "line");
    line.setAttribute("x1", a.x); line.setAttribute("y1", a.y);
    line.setAttribute("x2", b.x); line.setAttribute("y2", b.y);
    line.setAttribute("stroke", "#22e06a");
    line.setAttribute("stroke-width", "7");
    line.setAttribute("stroke-linecap", "round");
    line.setAttribute("opacity", "0.9");
    const head = document.createElementNS(ns, "circle");
    head.setAttribute("cx", b.x); head.setAttribute("cy", b.y);
    head.setAttribute("r", "11");
    head.setAttribute("fill", "#22e06a");
    head.setAttribute("opacity", "0.9");
    arrowLayer.appendChild(line);
    arrowLayer.appendChild(head);
  };

  let panel = null;
  let statusEl = null;

  const ensurePanel = () => {
    if (panel) return;
    panel = document.createElement("div");
    panel.style.cssText = [
      "position:fixed", "top:8px", "left:8px", "z-index:2147483001",
      "background:rgba(15,15,18,.92)", "color:#eee", "border:1px solid #333",
      "border-radius:10px", "padding:8px 10px", "font:12px/1.5 -apple-system,sans-serif",
      "display:flex", "flex-direction:column", "gap:6px", "width:190px",
      "pointer-events:auto"
    ].join(";");

    const row = (label, onChange) => {
      const wrap = document.createElement("label");
      wrap.style.cssText = "display:flex;align-items:center;justify-content:space-between;gap:8px";
      const input = document.createElement("input");
      input.type = "checkbox";
      input.addEventListener("change", () => onChange(input.checked));
      wrap.textContent = label;
      wrap.appendChild(input);
      panel.appendChild(wrap);
      return input;
    };

    const title = document.createElement("div");
    title.textContent = "ChessAssist";
    title.style.cssText = "font-weight:700;font-size:13px";
    panel.appendChild(title);

    row("engine", (v) => { state.enabled = v; refresh(); });
    row("autoplay", (v) => { state.autoPlay = v; if (v) refresh(); });

    const sideBtn = document.createElement("button");
    sideBtn.textContent = "side: auto";
    sideBtn.style.cssText = "background:#222;color:#ddd;border:1px solid #444;border-radius:6px;padding:4px;font:11px sans-serif";
    sideBtn.addEventListener("click", () => {
      state.sideOverride = state.sideOverride === null ? "w" : state.sideOverride === "w" ? "b" : null;
      sideBtn.textContent = "side: " + (state.sideOverride ?? "auto");
      refresh();
    });
    panel.appendChild(sideBtn);

    statusEl = document.createElement("div");
    statusEl.textContent = "off";
    statusEl.style.cssText = "color:#9f9;font-family:ui-monospace,monospace;font-size:11px;min-height:16px";
    panel.appendChild(statusEl);

    document.documentElement.appendChild(panel);
  };

  const renderStatus = (text) => {
    ensurePanel();
    if (statusEl) statusEl.textContent = text;
  };

  const squareElement = (sq) => {
    const board = boardEl();
    if (!board) return null;
    return board.querySelector(`.square-${squareNum(sq)}`) ||
           document.querySelector(`.square-${squareNum(sq)}`);
  };

  const fire = (el, type, x, y) => {
    const base = {
      bubbles: true, cancelable: true, composed: true,
      clientX: x, clientY: y, button: 0, buttons: type.includes("up") ? 0 : 1
    };
    if (type.startsWith("pointer")) {
      el.dispatchEvent(new PointerEvent(type, {
        ...base, pointerId: 1, pointerType: "mouse", isPrimary: true
      }));
    } else {
      el.dispatchEvent(new MouseEvent(type, base));
    }
  };

  const tapSquare = (sq) => {
    const el = squareElement(sq);
    if (!el) return false;
    const r = el.getBoundingClientRect();
    const x = r.left + r.width / 2;
    const y = r.top + r.height / 2;
    fire(el, "pointerdown", x, y);
    fire(el, "mousedown", x, y);
    setTimeout(() => {
      fire(el, "pointerup", x, y);
      fire(el, "mouseup", x, y);
      fire(el, "click", x, y);
    }, 70);
    return true;
  };

  const playUci = (uci) => {
    if (!uci || uci.length < 4 || state.busy) return;
    state.busy = true;
    const from = uci.slice(0, 2);
    const to = uci.slice(2, 4);
    const promo = uci[4];
    if (!tapSquare(from)) { state.busy = false; return; }
    setTimeout(() => {
      if (!tapSquare(to)) { state.busy = false; return; }
      if (promo) {
        setTimeout(() => {
          const promoEl =
            document.querySelector(".promotion-piece.wq, .promotion-piece.q, [class*='promotion'] .wq") ||
            document.querySelector("[class*='promotion'] [class*='queen']");
          if (promoEl) {
            const r = promoEl.getBoundingClientRect();
            fire(promoEl, "pointerdown", r.left + r.width / 2, r.top + r.height / 2);
            fire(promoEl, "click", r.left + r.width / 2, r.top + r.height / 2);
          }
          state.busy = false;
        }, 350);
      } else {
        setTimeout(() => { state.busy = false; }, 400);
      }
    }, 140);
  };

  const refresh = async () => {
    ensurePanel();
    if (!state.enabled) { renderStatus("off"); drawArrow(null); return; }
    const map = readBoard();
    if (!map) { renderStatus("board not found"); return; }
    detectSide();
    const fen = toFen(map);
    if (fen === state.lastFen && state.best) {
      drawArrow(state.best);
      return;
    }
    state.lastFen = fen;
    renderStatus("thinking…");
    const ev = await cloudEval(fen);
    if (!ev) { renderStatus("no cloud eval"); return; }
    state.best = ev.move;
    const score = ev.mate != null ? `#${ev.mate}` : (ev.cp / 100).toFixed(2);
    renderStatus(`${ev.move}  ${score}  d${ev.depth}`);
    drawArrow(ev.move);
    if (state.autoPlay && !state.busy) playUci(ev.move);
  };

  const start = () => {
    ensurePanel();
    ensureOverlay();
    let timer = null;
    const obs = new MutationObserver(() => {
      clearTimeout(timer);
      timer = setTimeout(refresh, 350);
    });
    const board = boardEl();
    if (board) {
      obs.observe(board, { childList: true, subtree: true, attributes: true, attributeFilter: ["class"] });
    }
    obs.observe(document.body, { childList: true, subtree: true });
    window.addEventListener("resize", () => drawArrow(state.best));
    setInterval(() => { if (state.enabled && !state.busy) refresh(); }, 2500);
    renderStatus("ready — включи engine");
  };

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", start);
  } else {
    start();
  }
})();
