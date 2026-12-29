const std = @import("std");
const Board = @import("./board.zig").Board;
const eval = @import("./eval.zig");
const movegen = @import("./movegen.zig");

pub fn search(board: Board) movegen.Move {
    var backing_buf: [512]movegen.Move = undefined;
    var moves = std.ArrayList(movegen.Move).initBuffer(&backing_buf);

    movegen.movegen(&board, &moves);

    var best_move = movegen.Move.initInvalid();
    var best: i64 = std.math.minInt(i64);

    for (moves.items) |move| {
        const maybe_child_board = board.makeMove(move);
        if (maybe_child_board) |child_board| {
            const score = -eval.eval(child_board);
            if (score > best) {
                best = score;
                best_move = move;
            }
        }
    }

    return best_move;
}
