// Regras puras do Jogo da Velha (template mínimo para EmpireHub).
// Roda no Node 26 sem etapa de build e sem dependências externas.

export type Seat = number;
export type Mark = "X" | "O";

export interface RulesContext {
  randomInt(maxExclusive: number): number;
}

export type ClockSpec =
  | { kind: "none" }
  | { kind: "turn"; turnMs: number }
  | { kind: "bank"; bankMs: number; incrementMs: number };

export interface ModeSpec {
  id: string;
  minSeats: number;
  maxSeats: number;
  teams: boolean;
  clock: ClockSpec;
}

export interface SeatResult {
  seat: Seat;
  outcome: "win" | "loss" | "draw";
  score: number | null;
}

export interface MatchResult {
  reason: "normal" | "blocked" | "forfeit" | "timeout" | "draw";
  seats: SeatResult[];
}

export interface Transition<S, E> {
  state: S;
  events: E[];
  newTurn?: { delayMs: number };
}

export type Applied<S, E> =
  | ({ ok: true } & Transition<S, E>)
  | { ok: false; error: "not_your_turn" | "illegal_move" | "bad_intent" };

export interface VelhaState {
  mode: "classico";
  seats: Seat[];
  marks: Record<string, Mark>;
  board: (Seat | null)[];
  turn: Seat;
  lastMove: number | null;
  winner: Seat | null;
  winLine: number[] | null;
  draw: boolean;
  resigned: Seat | null;
}

export interface VelhaPublicView {
  mode: "classico";
  board: (Seat | null)[];
  marks: { seat: Seat; mark: Mark }[];
  turn: Seat;
  lastMove: number | null;
  winLine: number[] | null;
}

export type VelhaEvent =
  | { type: "play"; seat: Seat; cell: number; mark: Mark }
  | { type: "end"; winner: Seat | null; reason: "normal" | "draw" | "forfeit"; line: number[] | null };

export type VelhaLegal = number[];

const WIN_LINES: readonly (readonly [number, number, number])[] = [
  [0, 1, 2],
  [3, 4, 5],
  [6, 7, 8],
  [0, 3, 6],
  [1, 4, 7],
  [2, 5, 8],
  [0, 4, 8],
  [2, 4, 6],
];

const MODES: readonly ModeSpec[] = [
  {
    id: "classico",
    minSeats: 2,
    maxSeats: 2,
    teams: false,
    clock: { kind: "turn", turnMs: 30_000 },
  },
];

function findWinLine(board: readonly (Seat | null)[]): number[] | null {
  for (const [a, b, c] of WIN_LINES) {
    if (board[a] !== null && board[a] === board[b] && board[b] === board[c]) {
      return [a, b, c];
    }
  }
  return null;
}

function otherSeat(seats: readonly Seat[], seat: Seat): Seat {
  return seats[0] === seat ? seats[1]! : seats[0]!; // há sempre duas cadeiras
}

function parseIntent(raw: unknown): { cell: number } | null {
  if (typeof raw !== "object" || raw === null || Array.isArray(raw)) return null;
  const keys = Object.keys(raw);
  if (keys.length !== 2 || !keys.includes("type") || !keys.includes("cell")) return null;
  const rec = raw as Record<string, unknown>;
  if (rec.type !== "play") return null;
  if (typeof rec.cell !== "number" || !Number.isInteger(rec.cell) || rec.cell < 0 || rec.cell > 8) return null;
  return { cell: rec.cell };
}

function buildResult(state: VelhaState): MatchResult | null {
  if (state.resigned !== null) {
    const winner = otherSeat(state.seats, state.resigned);
    return {
      reason: "forfeit",
      seats: state.seats.map((seat) => ({
        seat,
        outcome: seat === winner ? "win" : "loss",
        score: seat === winner ? 1 : 0,
      })),
    };
  }
  if (state.winner !== null) {
    return {
      reason: "normal",
      seats: state.seats.map((seat) => ({
        seat,
        outcome: seat === state.winner ? "win" : "loss",
        score: seat === state.winner ? 1 : 0,
      })),
    };
  }
  if (state.draw) {
    return {
      reason: "draw",
      seats: state.seats.map((seat) => ({ seat, outcome: "draw", score: 0 })),
    };
  }
  return null;
}

function placeMark(state: VelhaState, seat: Seat, cell: number): Transition<VelhaState, VelhaEvent> {
  const board = state.board.slice();
  board[cell] = seat;
  const mark = state.marks[String(seat)]!;
  const events: VelhaEvent[] = [{ type: "play", seat, cell, mark }];
  const line = findWinLine(board);
  const full = board.every((v) => v !== null);

  let next: VelhaState;
  if (line !== null) {
    next = { ...state, board, lastMove: cell, winner: seat, winLine: line };
    events.push({ type: "end", winner: seat, reason: "normal", line });
  } else if (full) {
    next = { ...state, board, lastMove: cell, draw: true };
    events.push({ type: "end", winner: null, reason: "draw", line: null });
  } else {
    next = { ...state, board, lastMove: cell, turn: otherSeat(state.seats, seat) };
  }

  return { state: next, events };
}

// O que o hub espera das regras (o contrato do capítulo 3 do guia). Um método pode ignorar o que não usa.
export interface GameRules<State, PublicView, SeatView, Event, Legal> {
  readonly id: string;
  readonly modes: readonly ModeSpec[];
  init(setup: { mode: string; seats: readonly Seat[]; first?: Seat }, ctx: RulesContext): Transition<State, Event>;
  apply(state: State, seat: Seat, intent: unknown, ctx: RulesContext): Applied<State, Event>;
  legalIntents(state: State, seat: Seat): Legal | null;
  publicView(state: State): PublicView;
  seatView(state: State, seat: Seat): SeatView;
  toAct(state: State): Seat[];
  timeout(state: State, seat: Seat, ctx: RulesContext): Transition<State, Event>;
  forfeit(state: State, seat: Seat, ctx: RulesContext): Transition<State, Event>;
  result(state: State): MatchResult | null;
}

export const rules: GameRules<VelhaState, VelhaPublicView, null, VelhaEvent, VelhaLegal> = {
  id: "velha",
  modes: MODES,

  init(setup) {
    if (setup.mode !== "classico") {
      throw new Error(`Modo desconhecido: ${setup.mode}`);
    }
    if (setup.seats.length !== 2 || setup.seats[0] === setup.seats[1]) {
      throw new Error("O jogo da velha exige exatamente dois lugares distintos.");
    }
    const seats = [...setup.seats];
    const first = setup.first ?? seats[0]!;
    if (!seats.includes(first)) {
      throw new Error(`Lugar inicial inválido: ${String(first)}`);
    }
    const second = otherSeat(seats, first);
    const state: VelhaState = {
      mode: "classico",
      seats,
      marks: { [String(first)]: "X", [String(second)]: "O" },
      board: Array.from({ length: 9 }, () => null),
      turn: first,
      lastMove: null,
      winner: null,
      winLine: null,
      draw: false,
      resigned: null,
    };
    return { state, events: [] };
  },

  apply(state, seat, intent) {
    if (buildResult(state) !== null) return { ok: false, error: "illegal_move" };
    if (state.turn !== seat) return { ok: false, error: "not_your_turn" };
    const parsed = parseIntent(intent);
    if (parsed === null) return { ok: false, error: "bad_intent" };
    if (state.board[parsed.cell] !== null) return { ok: false, error: "illegal_move" };
    return { ok: true, ...placeMark(state, seat, parsed.cell) };
  },

  legalIntents(state, seat) {
    if (buildResult(state) !== null || state.turn !== seat) return null;
    const legal: number[] = [];
    for (let i = 0; i < state.board.length; i += 1) {
      if (state.board[i] === null) legal.push(i);
    }
    return legal;
  },

  publicView(state) {
    return {
      mode: state.mode,
      board: state.board.slice(),
      marks: state.seats.map((seat) => ({ seat, mark: state.marks[String(seat)]! })),
      turn: state.turn,
      lastMove: state.lastMove,
      winLine: state.winLine ? state.winLine.slice() : null,
    };
  },

  seatView() {
    return null;
  },

  toAct(state) {
    return buildResult(state) === null ? [state.turn] : [];
  },

  timeout(state, seat) {
    if (buildResult(state) !== null || state.turn !== seat) return { state, events: [] };
    const cell = state.board.indexOf(null);
    if (cell < 0) return { state, events: [] };
    return placeMark(state, seat, cell);
  },

  forfeit(state, seat) {
    if (buildResult(state) !== null || !state.seats.includes(seat)) return { state, events: [] };
    const winner = otherSeat(state.seats, seat);
    return {
      state: { ...state, resigned: seat },
      events: [{ type: "end", winner, reason: "forfeit", line: null }],
    };
  },

  result(state) {
    return buildResult(state);
  },
};
