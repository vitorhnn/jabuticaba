const std = @import("std");
const Board = @import("./board.zig").Board;
const eval = @import("./eval.zig");
const movegen = @import("./movegen.zig");

const SearchContext = struct {
    nodes: u64 = 0,
    best_move: movegen.Move = movegen.Move.initInvalid(),
};

const MATE: i64 = 100_000;

fn move_prev_best_to_front(moves: *std.ArrayList(movegen.Move), ctx: *SearchContext) void {
    for (moves.items[1..], 1..) |move, idx| {
        if (move == ctx.best_move) {
            std.mem.swap(movegen.Move, &moves.items[0], &moves.items[idx]);
            return;
        }
    }
}

fn negamax(
    comptime is_root: bool,
    board: Board,
    alpha_in: i64,
    beta: i64,
    depth: u8,
    ply: u8,
    ctx: *SearchContext,
) i64 {
    ctx.nodes += 1;
    if (depth == 0)
        return eval.eval(board);

    var alpha = alpha_in;
    var backing_buf: [512]movegen.Move = undefined;
    var moves = std.ArrayList(movegen.Move).initBuffer(&backing_buf);

    movegen.movegen(&board, &moves);

    if (is_root and !ctx.best_move.isInvalid()) {
        move_prev_best_to_front(&moves, ctx);
    }

    var legal_moves: u32 = 0;
    var best: i64 = -MATE;

    for (moves.items) |move| {
        if (board.makeMove(move)) |child_board| {
            legal_moves += 1;
            const score = -negamax(false, child_board, -beta, -alpha, depth - 1, ply + 1, ctx);
            if (score > best) {
                best = score;
                if (is_root)
                    ctx.best_move = move;

                if (score > alpha)
                    alpha = score;
            }

            if (score >= beta)
                return best;
        }
    }

    if (legal_moves == 0) {
        const king_sq = board.sidePieceBitboard(board.side_move, .king).lsb() orelse unreachable;
        return if (movegen.isSquareAttacked(&board, king_sq, board.side_move.opposite())) -MATE + ply else 0;
    }

    return best;
}

pub const SearchParams = struct {
    max_depth: u8 = 5,
    wtime: u64 = 0,
    btime: u64 = 0,
    winc: u64 = 0,
    binc: u64 = 0,
    infinite: bool = true,
};

pub fn search(out: *std.Io.Writer, board: Board, params: *const SearchParams) !movegen.Move {
    const depth = params.max_depth;
    var ucibuf: [5]u8 = undefined;
    var ctx = SearchContext{};
    var best_score: i64 = 0;
    var i: u8 = 1;

    while (i <= depth) : (i += 1) {
        best_score = negamax(true, board, -MATE, MATE, i, 0, &ctx);

        const uci = ctx.best_move.toUci(&ucibuf);
        try out.print("info depth {} nodes {} score cp {} pv {s}\n", .{ i, ctx.nodes, best_score, uci });
        try out.flush();
    }

    return ctx.best_move;
}
