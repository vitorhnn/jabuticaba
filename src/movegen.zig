const std = @import("std");
const defs = @import("./defs.zig");
const Board = @import("./board.zig").Board;
const Position = defs.Position;
const Piece = defs.Piece;
const Side = defs.Side;
const Bitboard = @import("./bitboard.zig").Bitboard;
const EnumArray = std.EnumArray;

pub const Move = packed struct {
    from: Position,
    to: Position,
};

fn genPawnAttacks() EnumArray(Side, EnumArray(Position, Bitboard)) {
    return EnumArray(Side, EnumArray(Position, Bitboard)).initFill(.initFill(Bitboard.init()));
}

var knight_attacks: std.enums.EnumArray(Position, Bitboard) = .initFill(Bitboard.init());

const pawn_attacks = genPawnAttacks();

fn pawnMovegen(board: *const Board, occupancy: Bitboard, opponent_board: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    var pawns = board.side_piece_boards.getPtrConst(side).getPtrConst(Piece.pawn).*;
    while (pawns.popLsb()) |result| {
        pawns = result.bitboard;
        const source_pos = result.position;
        const int_pos = @intFromEnum(source_pos);

        const forward: i32 = if (side == .white) -8 else 8;
        const forward_pos: Position = @enumFromInt(int_pos + forward);

        const source_rank = source_pos.getRank();

        if (!occupancy.get(forward_pos)) {
            if ((side == .white and source_rank == 7) or (side == .black and source_rank == 2)) {
                @panic("TODO: pawn promotions");
            } else {
                try move_list.append(Move{ .from = source_pos, .to = forward_pos });

                if (side == .white and source_rank == 2 or side == .black and source_rank == 7) {
                    const doublemove_pos: Position = @enumFromInt(int_pos + forward + forward);

                    if (!occupancy.get(doublemove_pos)) {
                        try move_list.append(Move{ .from = source_pos, .to = doublemove_pos });
                    }
                }
            }
        }

        const attacks = pawn_attacks.getPtrConst(board.side_move).getPtrConst(source_pos).*;

        var attack_targets = opponent_board.intersect(attacks);
        while (attack_targets.popLsb()) |tgt| {
            attack_targets = tgt.bitboard;
            const attack_pos = tgt.position;
            if ((side == .white and source_rank == 7) or (side == .black and source_rank == 2)) {
                @panic("TODO: pawn attack promotions");
            } else {
                try move_list.append(Move{ .from = source_pos, .to = attack_pos });
            }
        }
    }
}

pub fn movegen(board: *const Board, move_list: *std.ArrayList(Move)) !void {
    const occupancy = board.side_boards.getPtrConst(.black).union_(board.side_boards.getPtrConst(.white).*);
    const opponent_board = board.side_boards.getPtrConst(board.side_move.opposite()).*;

    try pawnMovegen(board, occupancy, opponent_board, move_list);
}

test "dev tests" {
    var gpa = std.heap.GeneralPurposeAllocator(.{}).init;
    var list = std.ArrayList(Move).init(gpa.allocator());
    var board = try Board.fromFen(defs.startingFen);
    try movegen(&board, &list);

    for (list.items) |move| {
        std.debug.print("{any}\n", .{move});
    }

    list.deinit();
    list = std.ArrayList(Move).init(gpa.allocator());

    board = try Board.fromFen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1");
    try movegen(&board, &list);
    for (list.items) |move| {
        std.debug.print("{any}\n", .{move});
    }
    list.deinit();

    list = std.ArrayList(Move).init(gpa.allocator());

    board = try Board.fromFen("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR b KQkq - 0 1");
    try movegen(&board, &list);
    for (list.items) |move| {
        std.debug.print("{any}\n", .{move});
    }
    list.deinit();
}
