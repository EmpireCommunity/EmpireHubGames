import type { GameRules, MatchResult, ModeSpec, Seat, Transition } from "@empirehub/shared-types";

import { isKing, legalMoves, playMove, START } from "./board.ts";
import type { BoardMove } from "./board.ts";
import { drawReason, holdsDiagonal } from "./draws.ts";
import { parseIntent } from "./intent.ts";
import type { CheckersEvent, CheckersPublicView, CheckersState, Color, Mode, Move, Path } from "./types.ts";

type Step = Transition<CheckersState, CheckersEvent>;

const TURN = { kind: "turn", turnMs: 90_000 } as const;

const modes: readonly (ModeSpec & { id: Mode })[] = [
  { id: "brasileira", minSeats: 2, maxSeats: 2, teams: false, clock: TURN },
  {
    id: "relampago",
    minSeats: 2,
    maxSeats: 2,
    teams: false,
    clock: { kind: "bank", bankMs: 180_000, incrementMs: 2_000 },
  },
  { id: "perde-ganha", minSeats: 2, maxSeats: 2, teams: false, clock: TURN },
];

const seatOf = (state: CheckersState, color: Color): Seat => (color === "w" ? state.white : state.black);
const otherColor = (color: Color): Color => (color === "w" ? "b" : "w");

const copyMove = (move: Move): Move => ({ ...move, path: [...move.path], captured: [...move.captured] });

/** `winner` null is a draw. */
function finished(state: CheckersState, reason: MatchResult["reason"], winner: Seat | null): MatchResult {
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

const toMove = (state: CheckersState, seat: Seat): boolean => !state.result && seatOf(state, state.turn) === seat;

function movesFor(state: CheckersState, seat: Seat): BoardMove[] {
  return toMove(state, seat) ? legalMoves(state.board, state.turn) : [];
}

/** Applies a move already known to be legal. */
function perform(state: CheckersState, seat: Seat, move: BoardMove): Step {
  const piece = state.board[move.path[0]!]!;
  const { board, promoted } = playMove(state.board, move);
  const turn = otherColor(state.turn);
  const taken = move.captured.length > 0;
  const irreversible = taken || !isKing(piece);
  const materialChanged = taken || promoted;
  const lastMove: Move = { seat, path: [...move.path], captured: [...move.captured], promoted };

  const next: CheckersState = {
    ...state,
    board,
    turn,
    lastMove,
    positions: [...(irreversible ? [] : state.positions), `${board}${turn}`],
    quietPlies: materialChanged ? 0 : state.quietPlies + 1,
    diagonalPlies: !materialChanged && holdsDiagonal(board) ? state.diagonalPlies + 1 : 0,
  };

  const events: CheckersEvent[] = [{ type: "move", ...copyMove(lastMove) }];

  // A side with no piece has no move either. In perde-ganha, being that side wins.
  if (legalMoves(board, turn).length === 0) {
    const winner = state.mode === "perde-ganha" ? seatOf(next, turn) : seat;
    next.result = finished(next, "normal", winner);
  } else {
    const reason = drawReason(next);
    if (reason) {
      next.result = finished(next, "draw", null);
      events.push({ type: "draw", reason });
    }
  }
  return { state: next, events };
}

export const rules: GameRules<CheckersState, CheckersPublicView, null, CheckersEvent, Path[]> = {
  id: "checkers",
  modes,

  init(setup) {
    const mode = modes.find((candidate) => candidate.id === setup.mode);
    const [lower, higher] = [...setup.seats].sort((a, b) => a - b);
    const validSeats =
      setup.seats.length === 2 && lower !== higher && setup.seats.every((seat) => Number.isInteger(seat) && seat >= 0) &&
      (setup.first === undefined || setup.seats.includes(setup.first));
    // The server builds the setup, so a bad one is a bug and not a player's intent.
    if (!mode || !validSeats) throw new Error("invalid checkers setup");

    const white = setup.first ?? lower!;
    const state: CheckersState = {
      mode: mode.id,
      // Without `first` the lower seat plays white, so choosing a seat is choosing a colour.
      white,
      black: white === lower ? higher! : lower!,
      board: START,
      turn: "w",
      lastMove: null,
      positions: [`${START}w`],
      quietPlies: 0,
      diagonalPlies: 0,
      result: null,
    };
    return { state, events: [] };
  },

  apply(state, seat, raw) {
    const intent = parseIntent(raw);
    if (!intent) return { ok: false, error: "bad_intent" };
    if (state.result) return { ok: false, error: "illegal_move" };
    if (!toMove(state, seat)) return { ok: false, error: "not_your_turn" };
    const move = movesFor(state, seat).find(
      (option) =>
        option.path.length === intent.path.length && option.path.every((square, i) => square === intent.path[i]),
    );
    if (!move) return { ok: false, error: "illegal_move" };
    return { ok: true, ...perform(state, seat, move) };
  },

  legalIntents(state, seat) {
    return toMove(state, seat) ? movesFor(state, seat).map((move) => [...move.path]) : null;
  },

  publicView({ mode, white, black, board, lastMove }) {
    return { mode, white, black, board, lastMove: lastMove && copyMove(lastMove) };
  },

  // Nothing is hidden in checkers.
  seatView: () => null,

  toAct: (state) => (state.result ? [] : [seatOf(state, state.turn)]),

  timeout(state, seat) {
    if (!toMove(state, seat)) return { state, events: [] };
    if (state.mode === "relampago") {
      const winner = seat === state.white ? state.black : state.white;
      return { state: { ...state, result: finished(state, "timeout", winner) }, events: [] };
    }
    // A player with no legal move has already lost, so there is a first one.
    return perform(state, seat, movesFor(state, seat)[0]!);
  },

  forfeit(state, seat) {
    if (state.result || (seat !== state.white && seat !== state.black)) return { state, events: [] };
    const winner = seat === state.white ? state.black : state.white;
    return { state: { ...state, result: finished(state, "forfeit", winner) }, events: [] };
  },

  result: (state) =>
    state.result && { reason: state.result.reason, seats: state.result.seats.map((entry) => ({ ...entry })) },
};
