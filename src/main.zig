const std = @import("std");
const defs = @import("./defs.zig");
const Bitboard = @import("./bitboard.zig").Bitboard;
const Board = @import("./board.zig").Board;
const movegen = @import("./movegen.zig");

pub fn main() !void {
    var gpa = std.heap.DebugAllocator(.{}).init;
    var board = try Board.fromFen(defs.startingFen);
    board.dump();

    var list = std.ArrayList(movegen.Move).empty;
    defer list.deinit(gpa.allocator());

    try movegen.movegen(&board, gpa.allocator(), &list);
    const b = board.makeMove(list.items[0]);
    std.debug.print("{}\n", .{list.items[0]});
    b.dump();
}
