const std = @import("std");
const defs = @import("./defs.zig");
const Board = @import("./board.zig").Board;
const Position = defs.Position;
const Piece = defs.Piece;
const Side = defs.Side;
const Bitboard = @import("./bitboard.zig").Bitboard;
const EnumArray = std.EnumArray;

pub const Promotion = enum(u3) {
    none,
    knight,
    bishop,
    rook,
    queen,
};

pub const Move = packed struct {
    from: Position,
    to: Position,
    promote_to: Promotion,
};

fn genPawnAttacks() EnumArray(Side, EnumArray(Position, Bitboard)) {
    @setEvalBranchQuota(2000);
    var output = EnumArray(Side, EnumArray(Position, Bitboard)).initFill(.initFill(Bitboard.init()));
    for (std.enums.values(Position)) |position| {
        const file = position.getFile();
        const rank = position.getRank();
        var black_bitboard = Bitboard.init();
        var white_bitboard = Bitboard.init();

        // not 'A'
        if (file != 1) {
            if (rank != 8) {
                white_bitboard = white_bitboard.set(Position.fromRankFile(rank + 1, file - 1));
            }

            if (rank != 1) {
                black_bitboard = black_bitboard.set(Position.fromRankFile(rank - 1, file - 1));
            }
        }

        // not 'H'
        if (file != 8) {
            if (rank != 8) {
                white_bitboard = white_bitboard.set(Position.fromRankFile(rank + 1, file + 1));
            }

            if (rank != 1) {
                black_bitboard = black_bitboard.set(Position.fromRankFile(rank - 1, file + 1));
            }
        }

        output.getPtr(.white).set(position, white_bitboard);
        output.getPtr(.black).set(position, black_bitboard);
    }
    return output;
}

var knight_attacks: std.enums.EnumArray(Position, Bitboard) = .initFill(Bitboard.init());

const pawn_attacks = genPawnAttacks();

fn addPromotions(move_list: *std.ArrayList(Move), from: Position, to: Position) !void {
    try move_list.append(Move{ .from = from, .to = to, .promote_to = .knight });
    try move_list.append(Move{ .from = from, .to = to, .promote_to = .bishop });
    try move_list.append(Move{ .from = from, .to = to, .promote_to = .rook });
    try move_list.append(Move{ .from = from, .to = to, .promote_to = .queen });
}

fn pawnMovegen(board: *const Board, occupancy: Bitboard, opponent_board: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    var pawns = board.side_piece_boards.getPtrConst(side).getPtrConst(Piece.pawn).*;
    while (pawns.popLsb()) |result| {
        pawns = result.bitboard;
        const source_pos = result.position;
        const numeric_pos = @intFromEnum(source_pos);

        const forward: i32 = if (side == .white) -8 else 8;
        const forward_pos: Position = @enumFromInt(numeric_pos + forward);

        const source_rank = source_pos.getRank();

        const promoting = (side == .white and source_rank == 7) or (side == .black and source_rank == 2);

        if (!occupancy.get(forward_pos)) {
            if (promoting) {
                try addPromotions(move_list, source_pos, forward_pos);
            } else {
                try move_list.append(Move{ .from = source_pos, .to = forward_pos, .promote_to = .none });

                if (side == .white and source_rank == 2 or side == .black and source_rank == 7) {
                    const doublemove_pos: Position = @enumFromInt(numeric_pos + forward + forward);

                    if (!occupancy.get(doublemove_pos)) {
                        try move_list.append(Move{ .from = source_pos, .to = doublemove_pos, .promote_to = .none });
                    }
                }
            }
        }

        const attacks = pawn_attacks.getPtrConst(board.side_move).getPtrConst(source_pos).*;

        var attack_targets = opponent_board.intersect(attacks);
        while (attack_targets.popLsb()) |tgt| {
            attack_targets = tgt.bitboard;
            const attack_pos = tgt.position;
            if (promoting) {
                try addPromotions(move_list, source_pos, attack_pos);
            } else {
                try move_list.append(Move{ .from = source_pos, .to = attack_pos, .promote_to = .none });
            }
        }
    }

    // TODO: en passant
}

// Pseudo legal movegen
pub fn movegen(board: *const Board, move_list: *std.ArrayList(Move)) !void {
    const occupancy = board.side_boards.getPtrConst(.black).union_(board.side_boards.getPtrConst(.white).*);
    const opponent_board = board.side_boards.getPtrConst(board.side_move.opposite()).*;

    try pawnMovegen(board, occupancy, opponent_board, move_list);
}

test "pawn tests" {
    var gpa = std.heap.GeneralPurposeAllocator(.{}).init;
    var list = std.ArrayList(Move).init(gpa.allocator());
    var board = try Board.fromFen("4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 w - - 0 1");
    try movegen(&board, &list);
    try std.testing.expectEqual(16, list.items.len);

    list.deinit();
    list = std.ArrayList(Move).init(gpa.allocator());

    board = try Board.fromFen("4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 b - - 0 1");
    try movegen(&board, &list);
    try std.testing.expectEqual(16, list.items.len);

    list.deinit();
    list = std.ArrayList(Move).init(gpa.allocator());

    board = try Board.fromFen("2k5/4ppp1/5P2/8/8/8/8/2K5 w - - 0 1");
    try movegen(&board, &list);
    try std.testing.expectEqual(2, list.items.len);
    list.deinit();

    list = std.ArrayList(Move).init(gpa.allocator());
    board = try Board.fromFen("4k3/8/8/8/5p2/4PPP1/8/4K3 b - - 0 1");
    try movegen(&board, &list);
    try std.testing.expectEqual(2, list.items.len);
    list.deinit();
}
