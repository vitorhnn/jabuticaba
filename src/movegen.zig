const std = @import("std");
const defs = @import("./defs.zig");
const Board = @import("./board.zig").Board;
const Position = defs.Position;
const Piece = defs.Piece;
const Side = defs.Side;
const Bitboard = @import("./bitboard.zig").Bitboard;

pub const Move = packed struct {
    from: Position,
    to: Position,
};

var knight_attacks: std.enums.EnumArray(Position, Bitboard) = .initFill(Bitboard.init());

pub fn movegen(board: Board, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    //const opponent = side.opposite();
    //
    const occupancy = board.side_boards.get(.black).union_(board.side_boards.get(.white));

    {
        var pawns = board.side_piece_boards.get(side).get(Piece.pawn);
        while (pawns.popLsb()) |result| {
            pawns = result.bitboard;
            const source_pos = result.position;
            const int_pos = @intFromEnum(source_pos);

            const forward: i32 = if (side == .white) -8 else 8;
            const target_pos: Position = @enumFromInt(int_pos + forward);

            if (!occupancy.get(target_pos)) {
                const source_rank = source_pos.getRank();
                const target_rank = target_pos.getRank();

                if (target_rank == 8 or target_rank == 1) {
                    @panic("TODO: pawn promotions");
                } else {
                    try move_list.append(Move{ .from = source_pos, .to = target_pos });

                    if (side == .white and source_rank == 2 or side == .black and source_rank == 7) {
                        const doublemove_pos: Position = @enumFromInt(int_pos + forward + forward);

                        if (!occupancy.get(doublemove_pos)) {
                            try move_list.append(Move{ .from = source_pos, .to = doublemove_pos });
                        }
                    }
                }
            }
        }
    }
}

test "dev tests" {
    var gpa = std.heap.GeneralPurposeAllocator(.{}).init;
    var list = std.ArrayList(Move).init(gpa.allocator());
    var board = try Board.fromFen(defs.startingFen);
    try movegen(board, &list);

    for (list.items) |move| {
        std.debug.print("{any}\n", .{move});
    }

    list.deinit();
    list = std.ArrayList(Move).init(gpa.allocator());

    board = try Board.fromFen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
    try movegen(board, &list);
    for (list.items) |move| {
        std.debug.print("{any}\n", .{move});
    }
    list.deinit();

    list = std.ArrayList(Move).init(gpa.allocator());

    board = try Board.fromFen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1");
    try movegen(board, &list);
    for (list.items) |move| {
        std.debug.print("{any}\n", .{move});
    }
    list.deinit();
}
