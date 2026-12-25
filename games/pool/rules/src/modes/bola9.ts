// Bola 9, WPA rules of play, chapter 5.
import type { RulesContext, Seat } from "@empirehub/shared-types";

import type { Simulation } from "../physics.ts";
import { FOOT_SPOT, freeCueSpot, HEAD_STRING } from "../table.ts";
import type { Ball, FoulCode, PoolState } from "../types.ts";
import { ballOnView, inOrder, otherSeat, rackPlace, ROW_STEP, shuffle, spotOnFoot } from "./mode.ts";
import type { PoolMode, Settled } from "./mode.ts";

const NINE = 9;
const ROWS = [1, 2, 3, 2, 1];

/** Diamond with the 1 at the apex and the 9 in the middle, on the foot spot. */
function rack(ctx: RulesContext): Ball[] {
  const rest = shuffle([2, 3, 4, 5, 6, 7, 8], ctx);
  const balls: Ball[] = [];
  let slot = 0;
  ROWS.forEach((size, row) => {
    for (let place = 0; place < size; place++, slot++) {
      const n = slot === 0 ? 1 : slot === 4 ? NINE : rest.pop()!;
      balls.push({ n, ...rackPlace(FOOT_SPOT.x + (row - 2) * ROW_STEP, place, size, ctx) });
    }
  });
  return balls;
}

/** Adds or clears the shooter's consecutive fouls, and tells whether this was the third. */
function countFoul(state: PoolState, fouled: boolean): { fouls: PoolState["fouls"]; third: boolean } {
  const fouls = state.fouls!.map((entry) =>
    entry.seat === state.turn ? { seat: entry.seat, count: fouled ? entry.count + 1 : 0 } : { ...entry },
  );
  return { fouls, third: fouls.some((entry) => entry.count >= 3) };
}

function foulOf(state: PoolState, shot: Simulation, objects: number): FoulCode | null {
  if (shot.potted.some((ball) => ball.n === 0)) return "scratch";
  if (shot.firstContact === null) return "no_contact";
  if (shot.firstContact !== inOrder(state.balls)[0]) return "wrong_ball_first";
  if (objects > 0) return null;
  if (state.breaking) return shot.railed.length < 4 ? "illegal_break" : null;
  return shot.railAfterContact ? null : "no_rail";
}

function settle(state: PoolState, shot: Simulation): Settled {
  const shooter: Seat = state.turn;
  const objects = shot.potted.filter((ball) => ball.n !== 0);
  const nine = objects.some((ball) => ball.n === NINE);
  const foul = foulOf(state, shot, objects.length);
  const { fouls, third } = countFoul(state, foul !== null);

  const next: PoolState = {
    ...state,
    // Of the balls potted on a foul only the 9 comes back.
    balls: foul && nine ? spotOnFoot(NINE, shot.balls) : shot.balls,
    fouls,
    breaking: false,
    ballInHand: foul ? "anywhere" : null,
  };
  if (!foul && nine) return { state: { ...next, ended: "cleared" }, foul, winner: shooter };
  if (third) return { state: { ...next, ended: "third_foul" }, foul, winner: otherSeat(state, shooter) };
  if (foul || objects.length === 0) next.turn = otherSeat(state, shooter);
  return { state: next, foul, winner: null };
}

export const bola9: PoolMode = {
  hand: { allows: (x) => x < HEAD_STRING, spot: freeCueSpot },

  init: (seats, ctx) => ({
    mode: "bola-9",
    seats,
    turn: seats[0],
    balls: rack(ctx),
    breaking: true,
    ballInHand: "kitchen",
    groups: null,
    result: null,
    fouls: seats.map((seat) => ({ seat, count: 0 })),
  }),

  targets: (state) => inOrder(state.balls).slice(0, 1),
  mustCallPocket: () => false,
  settle,

  // Running out of time is a standard foul (WPA 3.14), so it counts towards the three.
  timeout(state) {
    const { fouls, third } = countFoul(state, true);
    const opponent = otherSeat(state, state.turn);
    const next: PoolState = { ...state, fouls, turn: opponent, ballInHand: state.breaking ? "kitchen" : "anywhere" };
    return { state: next, foul: "timeout", winner: third ? opponent : null };
  },

  score: () => 0,
  view: (state) => ({ ...ballOnView(state.balls), fouls: state.fouls!.map((entry) => ({ ...entry })) }),
};
