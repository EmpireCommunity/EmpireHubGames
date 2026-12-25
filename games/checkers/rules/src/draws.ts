// Draws of the IDF rules for draughts-64, article 7. A "move" there is one by each player, so two plies.
import { colorOf, isKing, onLongDiagonal } from "./board.ts";
import type { CheckersState, Color, DrawReason } from "./types.ts";

interface Side {
  kings: number;
  men: number;
  kingSquare: number;
}

function count(board: string, color: Color): Side {
  const side: Side = { kings: 0, men: 0, kingSquare: -1 };
  for (let square = 0; square < 64; square++) {
    const piece = board[square]!;
    if (colorOf(piece) !== color) continue;
    if (!isKing(piece)) side.men++;
    else {
      side.kings++;
      side.kingSquare = square;
    }
  }
  return side;
}

/** The two sides as [lone king, opponent]; null when neither side is a lone king. */
function loneKing(board: string): [Side, Side] | null {
  const white = count(board, "w");
  const black = count(board, "b");
  const alone = (side: Side) => side.kings === 1 && side.men === 0;
  if (alone(white)) return [white, black];
  return alone(black) ? [black, white] : null;
}

/** 7.2.7 (position): three pieces, one a king or more, against a lone king that holds the long diagonal. */
export function holdsDiagonal(board: string): boolean {
  const sides = loneKing(board);
  if (!sides) return false;
  const [lone, other] = sides;
  return other.kings >= 1 && other.kings + other.men === 3 && onLongDiagonal(lone.kingSquare);
}

/** Why the position is a draw; null when it is not. */
export function drawReason(state: CheckersState): DrawReason | null {
  const { board, positions, quietPlies, diagonalPlies, mode } = state;
  // 7.2.3: the same position, same player to move, for the third time.
  const current = positions[positions.length - 1];
  if (positions.filter((position) => position === current).length >= 3) return "repetition";
  // 7.2.5: 15 moves each with kings only, without a capture.
  if (positions.length - 1 >= 30) return "king_moves";

  const white = count(board, "w");
  const black = count(board, "b");
  // 7.2.6: both sides have kings and the material has not changed.
  const total = white.kings + white.men + black.kings + black.men;
  if (white.kings > 0 && black.kings > 0) {
    if ((total === 4 || total === 5) && quietPlies >= 60) return "material";
    if ((total === 6 || total === 7) && quietPlies >= 120) return "material";
  }

  // The endings against a lone king are about failing to win, which is the opposite of the aim in perde-ganha.
  const sides = mode === "perde-ganha" ? null : loneKing(board);
  if (!sides) return null;
  const other = sides[1];
  const drawn =
    // 7.2.8: one king, two kings, or a king and a man: 5 moves.
    (other.kings >= 1 && other.kings + other.men <= 2 && quietPlies >= 10) ||
    // 7.2.7: 5 moves while the lone king holds the long diagonal.
    diagonalPlies >= 10 ||
    // 7.2.4: three kings or more: 15 moves.
    (other.kings >= 3 && quietPlies >= 30);
  return drawn ? "endgame" : null;
}
