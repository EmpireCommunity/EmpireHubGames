import type { GameRules, MatchResult, ModeSpec, Seat } from "@empirehub/shared-types";
import { Chess } from "chess.js";
import type { Color, Move, PieceSymbol } from "chess.js";

import type { ChessEvent, ChessIntent, ChessPublicView, ChessState, End, Mode } from "./types.ts";

const START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
const HISTORY = 12;

const modes: readonly (ModeSpec & { id: Mode })[] = [
  { id: "xadrez", minSeats: 2, maxSeats: 2, teams: false, clock: { kind: "bank", bankMs: 600_000, incrementMs: 0 } },
  {
    id: "xadrez-relampago",
    minSeats: 2,
    maxSeats: 2,
    teams: false,
    clock: { kind: "bank", bankMs: 180_000, incrementMs: 2_000 },
  },
];

// The fields of a FEN.
const placement = (fen: string): string => fen.split(" ", 1)[0]!;
const turnOf = (fen: string): Color => fen.split(" ")[1] as Color;
const quietPlies = (fen: string): number => Number(fen.split(" ")[4]);
/** What makes two positions the same: placement, side to move, castling rights and a possible en passant. */
const positionKey = (fen: string): string => fen.split(" ", 4).join(" ");

/** The placement field as 64 characters, a8 to h1. */
const boardOf = (fen: string): string =>
  placement(fen)
    .replace(/\//g, "")
    .replace(/\d/g, (empty) => ".".repeat(Number(empty)));

const squareName = (index: number): string => `${"abcdefgh"[index % 8]!}${8 - Math.floor(index / 8)}`;

const seatOf = (state: ChessState, color: Color): Seat => (color === "w" ? state.white : state.black);
const toMove = (state: ChessState, seat: Seat): boolean => !state.result && seatOf(state, turnOf(state.fen)) === seat;

/** `winner` null is a draw. */
function finished(state: ChessState, reason: MatchResult["reason"], winner: Seat | null): MatchResult {
  return {
    reason,
    seats: [state.white, state.black]
      .sort((a, b) => a - b)
      .map((seat) => ({
        seat,
        outcome: winner === null ? "draw" : seat === winner ? "win" : "loss",
        score: null,
      })),
  };
}

/** The rule strings are strict: nothing but `type` and a UCI move. */
function parseIntent(raw: unknown): ChessIntent | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const { type, move } = raw as Record<string, unknown>;
  if (type !== "move" || Object.keys(raw).length !== 2) return null;
  return typeof move === "string" && /^[a-h][1-8][a-h][1-8][qrbn]?$/.test(move) ? { type, move } : null;
}

/** A square of chess.js's 0x88 board: a8 is 0, h1 is 119. */
const nameOf = (square: number): string => `${"abcdefgh"[square & 0xf]!}${8 - (square >> 4)}`;

interface Generator {
  _moves(options: { legal: true }): { from: number; to: number; promotion?: PieceSymbol }[];
}

/**
 * Every legal move in UCI. The public `moves({ verbose: true })` writes the notation and two FENs of each move and
 * takes over 20 ms in a busy position; the generator under it takes under 1 ms. It is private, hence the exact version
 * and the test that compares the two.
 */
export function legalMoves(fen: string): string[] {
  const chess = new Chess(fen) as unknown as Generator;
  return chess._moves({ legal: true }).map((move) => `${nameOf(move.from)}${nameOf(move.to)}${move.promotion ?? ""}`);
}

const letter = (piece: string, color: Color): string => (color === "w" ? piece.toUpperCase() : piece);

/** How the position after a move ends the game, if it does. Mate comes before the 50 moves. */
function endOf(fen: string, positions: readonly string[]): End | null {
  const chess = new Chess(fen);
  if (chess.isCheckmate()) return "mate";
  if (chess.isStalemate()) return "stalemate";
  if (chess.isInsufficientMaterial()) return "material";
  const current = positions[positions.length - 1];
  if (positions.filter((position) => position === current).length >= 3) return "repetition";
  return quietPlies(fen) >= 100 ? "fifty" : null;
}

/** Applies a move already played on chess.js from `state.fen`. */
function perform(state: ChessState, seat: Seat, move: Move): { state: ChessState; events: ChessEvent[] } {
  const fen = move.after;
  const positions = [...(quietPlies(fen) === 0 ? [] : state.positions), positionKey(fen)];
  const event: ChessEvent = {
    type: "move",
    seat,
    from: move.from,
    to: move.to,
    piece: letter(move.piece, move.color),
    san: move.san,
  };
  const captured = { ...state.captured };
  if (move.captured) {
    const theirs: Color = move.color === "w" ? "b" : "w";
    const piece = letter(move.captured, theirs);
    // En passant takes the pawn beside the one that moved.
    event.capture = { square: move.isEnPassant() ? `${move.to[0]!}${move.from[1]!}` : move.to, piece };
    captured[theirs === "w" ? "white" : "black"] += piece;
  }
  const rank = move.from[1]!;
  if (move.isKingsideCastle()) event.castle = { from: `h${rank}`, to: `f${rank}` };
  if (move.isQueensideCastle()) event.castle = { from: `a${rank}`, to: `d${rank}` };
  if (move.promotion) event.promotion = move.promotion;
  if (/[+#]$/.test(move.san)) event.check = true;

  const next: ChessState = {
    ...state,
    fen,
    positions,
    history: [...state.history, move.san].slice(-HISTORY),
    moves: state.moves + 1,
    captured,
    last: { from: move.from, to: move.to },
    end: endOf(fen, positions),
  };
  if (next.end) {
    next.result = next.end === "mate" ? finished(next, "normal", seat) : finished(next, "draw", null);
  }
  return { state: next, events: [event] };
}

/**
 * Whether this colour could mate by any series of legal moves, for a flag that falls. A lone king never can; a lone
 * knight needs a piece of the other side that is not a queen, to block its own king; bishops of one square colour need
 * a pawn, a knight or a bishop of the other colour there.
 */
function canMate(fen: string, color: Color): boolean {
  const board = boardOf(fen);
  const own: { piece: string; dark: number }[] = [];
  const other: { piece: string; dark: number }[] = [];
  for (let index = 0; index < 64; index++) {
    const found = board[index]!;
    if (found === "." || found.toLowerCase() === "k") continue;
    const side = (found === found.toUpperCase()) === (color === "w") ? own : other;
    side.push({ piece: found.toLowerCase(), dark: (Math.floor(index / 8) + index) % 2 });
  }
  if (own.length === 0) return false;
  if (own.some(({ piece }) => "prq".includes(piece))) return true;
  if (own.length === 1 && own[0]!.piece === "n") return other.some(({ piece }) => piece !== "q");
  const bishops = own.every(({ piece, dark }) => piece === "b" && dark === own[0]!.dark);
  return !bishops || other.some(({ piece, dark }) => "pn".includes(piece) || (piece === "b" && dark !== own[0]!.dark));
}

export const rules: GameRules<ChessState, ChessPublicView, null, ChessEvent, string[]> = {
  id: "chess",
  modes,

  init(setup, ctx) {
    const mode = modes.find((candidate) => candidate.id === setup.mode);
    const [lower, higher] = [...setup.seats].sort((a, b) => a - b);
    const validSeats =
      setup.seats.length === 2 && lower !== higher && setup.seats.every((seat) => Number.isInteger(seat) && seat >= 0) &&
      (setup.first === undefined || setup.seats.includes(setup.first));
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (!mode || !validSeats) throw new Error("invalid chess setup");

    // Without `first` the colours are drawn.
    const white = setup.first ?? (ctx.randomInt(2) === 0 ? lower! : higher!);
    const state: ChessState = {
      mode: mode.id,
      white,
      black: white === lower ? higher! : lower!,
      fen: START,
      positions: [positionKey(START)],
      history: [],
      moves: 0,
      captured: { white: "", black: "" },
      last: null,
      end: null,
      result: null,
    };
    return { state, events: [] };
  },

  apply(state, seat, raw) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    if (!toMove(state, seat)) return { ok: false, error: "not_your_turn" };
    if (!legalMoves(state.fen).includes(intent.move)) return { ok: false, error: "illegal_move" };
    const [from, to, promotion] = [intent.move.slice(0, 2), intent.move.slice(2, 4), intent.move[4]];
    const move = new Chess(state.fen).move(promotion ? { from, to, promotion } : { from, to });
    return { ok: true, ...perform(state, seat, move) };
  },

  legalIntents(state, seat) {
    return toMove(state, seat) ? legalMoves(state.fen) : null;
  },

  publicView(state) {
    const { mode, white, black, fen, last, captured, history, moves, end } = state;
    const board = boardOf(fen);
    const turn = turnOf(fen);
    const check = new Chess(fen).inCheck() ? squareName(board.indexOf(letter("k", turn))) : null;
    return {
      mode,
      board,
      white,
      black,
      turn: seatOf(state, turn),
      check,
      last: last && { ...last },
      captured: { ...captured },
      history: [...history],
      moves,
      end,
    };
  },

  // Nothing is hidden in chess.
  seatView: () => null,

  toAct: (state) => (state.result ? [] : [seatOf(state, turnOf(state.fen))]),

  // Both clocks are banks: time out is the flag.
  timeout(state, seat) {
    if (!toMove(state, seat)) return { state, events: [] };
    const opponent: Color = seat === state.white ? "b" : "w";
    const winner = canMate(state.fen, opponent) ? seatOf(state, opponent) : null;
    return { state: { ...state, result: finished(state, "timeout", winner) }, events: [] };
  },

  forfeit(state, seat) {
    if (state.result || (seat !== state.white && seat !== state.black)) return { state, events: [] };
    const winner = seat === state.white ? state.black : state.white;
    return { state: { ...state, result: finished(state, "forfeit", winner) }, events: [] };
  },

  result: (state) =>
    state.result && { reason: state.result.reason, seats: state.result.seats.map((entry) => ({ ...entry })) },
};
