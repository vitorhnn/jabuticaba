const std = @import("std");
const defs = @import("./defs.zig");
const Board = @import("./board.zig").Board;
const Piece = defs.Piece;

pub fn eval(board: Board) i64 {
    var out: i64 = 0;

    const table = std.EnumArray(Piece, i64).init(.{
        .pawn = 100,
        .knight = 300,
        .bishop = 300,
        .rook = 500,
        .queen = 900,
        .king = 9999,
    });

    const curr_bb = board.side_boards.get(board.side_move);
    const opp_bb = board.side_boards.get(board.side_move.opposite());

    inline for (std.enums.values(Piece)) |piece| {
        if (piece == .king)
            continue;

        const piece_bb = board.piece_boards.get(piece);
        const piece_mul = table.get(piece);

        out += piece_bb.intersect(curr_bb).count() * piece_mul;
        out -= piece_bb.intersect(opp_bb).count() * piece_mul;
    }

    return out;
}
