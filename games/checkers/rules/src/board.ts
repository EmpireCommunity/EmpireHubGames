import type { Color, Path, Square } from "./types.ts";

export interface BoardMove {
  path: Path;
  captured: Square[];
}

// The first two directions go up the board (forward for white), the last two go down.
const DIRECTIONS: readonly [number, number][] = [
  [1, -1],
  [1, 1],
  [-1, -1],
  [-1, 1],
];

/** For each square, the squares met along each diagonal direction, nearest first. */
const RAYS: readonly (readonly Square[])[][] = Array.from({ length: 64 }, (_, from) =>
  DIRECTIONS.map(([dy, dx]) => {
    const ray: Square[] = [];
    let row = Math.floor(from / 8) + dy;
    let column = (from % 8) + dx;
    while (row >= 0 && row < 8 && column >= 0 && column < 8) {
      ray.push(row * 8 + column);
      row += dy;
      column += dx;
    }
    return ray;
  }),
);

export const START: string = Array.from({ length: 64 }, (_, square) => {
  const row = Math.floor(square / 8);
  if ((row + (square % 8)) % 2 !== 0 || row === 3 || row === 4) return ".";
  return row < 3 ? "w" : "b";
}).join("");

export const colorOf = (piece: string): Color | null => (piece === "." ? null : (piece.toLowerCase() as Color));
export const isKing = (piece: string): boolean => piece === "W" || piece === "B";
export const onLongDiagonal = (square: Square): boolean => square % 9 === 0;

const crowns = (color: Color, square: Square): boolean => Math.floor(square / 8) === (color === "w" ? 7 : 0);

/** Every complete capture sequence of the piece on `from`, whatever its length. */
function captures(board: string, from: Square, color: Color): BoardMove[] {
  const king = isKing(board[from]!);
  const found: BoardMove[] = [];
  // The moving piece has left its square; captured pieces stay on the board until the move ends.
  const empty = (square: Square) => square === from || board[square] === ".";

  const extend = (at: Square, path: Path, captured: Square[]): void => {
    let extended = false;
    for (const ray of RAYS[at]!) {
      let index = 0;
      if (king) while (index < ray.length && empty(ray[index]!)) index++;
      const target = ray[index];
      if (target === undefined || empty(target) || captured.includes(target) || colorOf(board[target]!) === color) continue;
      for (let next = index + 1; next < ray.length && empty(ray[next]!); next++) {
        extended = true;
        extend(ray[next]!, [...path, ray[next]!], [...captured, target]);
        if (!king) break;
      }
    }
    if (!extended && captured.length > 0) found.push({ path, captured });
  };

  extend(from, [from], []);
  return found;
}

function steps(board: string, from: Square, color: Color): BoardMove[] {
  const king = isKing(board[from]!);
  const rays = king ? RAYS[from]! : RAYS[from]!.slice(color === "w" ? 0 : 2, color === "w" ? 2 : 4);
  const found: BoardMove[] = [];
  for (const ray of rays) {
    for (const to of ray) {
      if (board[to] !== ".") break;
      found.push({ path: [from, to], captured: [] });
      if (!king) break;
    }
  }
  return found;
}

/** Legal moves of a side: capturing is mandatory and only the captures that take the most pieces count. */
export function legalMoves(board: string, color: Color): BoardMove[] {
  const own: Square[] = [];
  for (let square = 0; square < 64; square++) if (colorOf(board[square]!) === color) own.push(square);

  const taking = own.flatMap((square) => captures(board, square, color));
  if (taking.length === 0) return own.flatMap((square) => steps(board, square, color));
  const most = Math.max(...taking.map((move) => move.captured.length));
  return taking.filter((move) => move.captured.length === most);
}

/** Applies a legal move. A man is crowned only if the move ends on the last row. */
export function playMove(board: string, move: BoardMove): { board: string; promoted: boolean } {
  const squares = board.split("");
  const from = move.path[0]!;
  const to = move.path[move.path.length - 1]!;
  const piece = squares[from]!;
  const promoted = !isKing(piece) && crowns(colorOf(piece)!, to);
  squares[from] = ".";
  for (const square of move.captured) squares[square] = ".";
  squares[to] = promoted ? piece.toUpperCase() : piece;
  return { board: squares.join(""), promoted };
}
