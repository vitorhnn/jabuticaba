const std = @import("std");
const defs = @import("./defs.zig");
const Bitboard = @import("./bitboard.zig").Bitboard;
const Board = @import("./board.zig").Board;
const movegen = @import("./movegen.zig");

// perft
fn perft(board: Board, depth: u8) u64 {
    var backing_buf: [512]movegen.Move = undefined;
    var list = std.ArrayList(movegen.Move).initBuffer(&backing_buf);
    var nodes: u64 = 0;

    if (depth == 0)
        return 1;

    movegen.movegen(&board, &list);

    for (list.items) |move| {
        const maybe_next = board.makeMove(move);

        if (maybe_next) |next| {
            nodes += perft(next, depth - 1);
        }
    }

    return nodes;
}

test "kiwipete" {
    const board = try Board.fromFen("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1");
    try std.testing.expectEqual(193690690, perft(board, 5));
}

test "starting pos" {
    const board = try Board.fromFen(defs.startingFen);
    try std.testing.expectEqual(4865609, perft(board, 5));
}

test "cpw pos 3" {
    const board = try Board.fromFen("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1");
    try std.testing.expectEqual(674624, perft(board, 5));
}

test "cpw pos 4" {
    const board = try Board.fromFen("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1");
    try std.testing.expectEqual(15833292, perft(board, 5));
}

test "cpw pos 5" {
    const board = try Board.fromFen("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8");
    try std.testing.expectEqual(89941194, perft(board, 5));
}

test "cpw pos 6" {
    const board = try Board.fromFen("r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10");
    try std.testing.expectEqual(164075551, perft(board, 5));
}

// pub fn main(init: std.process.Init) !void {
//     var stdin_buffer: [1024]u8 = undefined;
//     //var stdout_buffer: [1024]u8 = undefined;
//     var stdin_reader = std.Io.File.stdin().reader(init.io, &stdin_buffer);
//     //var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);

//     const stdin = &stdin_reader.interface;
//     //const stdout = &stdout_writer.interface;

//     const fen = (try stdin.takeDelimiter('\n')) orelse unreachable;
//     const depth = try std.fmt.parseInt(u8, try stdin.takeDelimiterExclusive('\n'), 10);

//     const board = try Board.fromFen(fen);

//     const pt_out = perft(board, depth);
//     std.debug.print("perft({}) = {}\n", .{ depth, pt_out });
// }

// // unused
// pub fn dump() !void {
//     var backing_buf: [512]movegen.Move = undefined;
//     var list = std.ArrayList(movegen.Move).initBuffer(&backing_buf);
//     var board = try Board.fromFen(defs.startingFen);
//     board.dump();

//     try movegen.movegen(&board, &list);
//     const b = board.makeMove(list.items[0]).?;
//     std.debug.print("{}\n", .{list.items[0]});
//     b.dump();
// }
