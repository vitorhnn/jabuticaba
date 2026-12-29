const std = @import("std");
const Board = @import("./board.zig").Board;
const eval = @import("./eval.zig");
const movegen = @import("./movegen.zig");

const SearchContext = struct {
    nodes: u64,
};

const MATE: i64 = 100_000;

fn negamax(board: Board, depth: u8, ply: u8, ctx: *SearchContext) i64 {
    ctx.nodes += 1;
    if (depth == 0)
        return eval.eval(board);

    var backing_buf: [512]movegen.Move = undefined;
    var moves = std.ArrayList(movegen.Move).initBuffer(&backing_buf);

    movegen.movegen(&board, &moves);

    var legal_moves: u32 = 0;
    var best: i64 = -MATE;

    for (moves.items) |move| {
        if (board.makeMove(move)) |child_board| {
            legal_moves += 1;
            const score = -negamax(child_board, depth - 1, ply + 1, ctx);
            if (score > best) {
                best = score;
            }
        }
    }

    if (legal_moves == 0) {
        const king_sq = board.sidePieceBitboard(board.side_move, .king).lsb() orelse unreachable;
        return if (movegen.isSquareAttacked(&board, king_sq, board.side_move.opposite())) -MATE + ply else 0;
    }

    return best;
}

pub fn search(out: *std.Io.Writer, board: Board, depth: u8) !movegen.Move {
    var ctx = SearchContext{ .nodes = 0 };
    var backing_buf: [512]movegen.Move = undefined;
    var moves = std.ArrayList(movegen.Move).initBuffer(&backing_buf);

    movegen.movegen(&board, &moves);

    var best_move = movegen.Move.initInvalid();
    var best: i64 = -MATE;

    for (moves.items) |move| {
        if (board.makeMove(move)) |child_board| {
            const score = -negamax(child_board, depth - 1, 1, &ctx);
            if (score > best) {
                best = score;
                best_move = move;
            }
        }
    }

    var ucibuf: [5]u8 = undefined;
    const uci = best_move.toUci(&ucibuf);
    try out.print("info depth {} nodes {} score cp {} pv {s}\n", .{ depth, ctx.nodes, best, uci });
    try out.flush();

    return best_move;
}
