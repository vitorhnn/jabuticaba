const std = @import("std");
const defs = @import("./defs.zig");
const Board = @import("./board.zig").Board;
const magics = @import("./magics.zig");
const Position = defs.Position;
const Piece = defs.Piece;
const Side = defs.Side;
const Bitboard = @import("./bitboard.zig").Bitboard;
const EnumArray = std.EnumArray;
const Allocator = std.mem.Allocator;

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
    @setEvalBranchQuota(4000);
    var output = EnumArray(Side, EnumArray(Position, Bitboard)).initFill(.initFill(Bitboard.init()));

    const white_offsets = .{
        .{ -1, 1 },
        .{ 1, 1 },
    };

    const black_offsets = .{
        .{ -1, -1 },
        .{ 1, -1 },
    };

    for (std.enums.values(Position)) |position| {
        var black_bitboard = Bitboard.init();
        var white_bitboard = Bitboard.init();

        for (white_offsets) |offset| {
            if (position.tryOffset(offset[0], offset[1])) |new_pos| {
                white_bitboard = white_bitboard.set(new_pos);
            }
        }

        for (black_offsets) |offset| {
            if (position.tryOffset(offset[0], offset[1])) |new_pos| {
                black_bitboard = black_bitboard.set(new_pos);
            }
        }

        output.getPtr(.white).set(position, white_bitboard);
        output.getPtr(.black).set(position, black_bitboard);
    }

    return output;
}

fn genKnightAttacks() EnumArray(Position, Bitboard) {
    @setEvalBranchQuota(4000);
    var output = EnumArray(Position, Bitboard).initFill(Bitboard.init());

    const offsets = .{
        .{ -2, -1 },
        .{ -2, 1 },
        .{ -1, -2 },
        .{ -1, 2 },
        .{ 1, -2 },
        .{ 1, 2 },
        .{ 2, -1 },
        .{ 2, 1 },
    };

    for (std.enums.values(Position)) |position| {
        var bitboard = Bitboard.init();
        for (offsets) |offset| {
            if (position.tryOffset(offset[0], offset[1])) |new_pos| {
                bitboard = bitboard.set(new_pos);
            }
        }
        output.set(position, bitboard);
    }

    return output;
}

fn genKingAttacks() EnumArray(Position, Bitboard) {
    @setEvalBranchQuota(4000);
    var output = EnumArray(Position, Bitboard).initFill(Bitboard.init());

    const offsets = .{
        .{ -1, -1 },
        .{ -1, 0 },
        .{ -1, 1 },
        .{ 0, -1 },
        .{ 0, 1 },
        .{ 1, -1 },
        .{ 1, 0 },
        .{ 1, 1 },
    };

    for (std.enums.values(Position)) |position| {
        var bitboard = Bitboard.init();
        for (offsets) |offset| {
            if (position.tryOffset(offset[0], offset[1])) |new_pos| {
                bitboard = bitboard.set(new_pos);
            }
        }
        output.set(position, bitboard);
    }

    return output;
}

const knight_attacks = genKnightAttacks();
const pawn_attacks = genPawnAttacks();
const king_attacks = genKingAttacks();

fn addPromotions(move_list: *std.ArrayList(Move), from: Position, to: Position) void {
    move_list.appendAssumeCapacity(Move{ .from = from, .to = to, .promote_to = .knight });
    move_list.appendAssumeCapacity(Move{ .from = from, .to = to, .promote_to = .bishop });
    move_list.appendAssumeCapacity(Move{ .from = from, .to = to, .promote_to = .rook });
    move_list.appendAssumeCapacity(Move{ .from = from, .to = to, .promote_to = .queen });
}

fn pawnMovegen(board: *const Board, occupancy: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    const pawns = board.side_piece_boards.getPtrConst(side).getPtrConst(Piece.pawn).*;
    var pawns_iter = pawns.popLsbIter();
    while (pawns_iter.next()) |source_pos| {
        const forward: i8 = if (side == .white) 1 else -1;
        const forward_pos = source_pos.tryOffset(0, forward) orelse unreachable;

        const source_rank = source_pos.getRank();

        const promoting = (side == .white and source_rank == 6) or (side == .black and source_rank == 1);

        if (!occupancy.get(forward_pos)) {
            if (promoting) {
                addPromotions(move_list, source_pos, forward_pos);
            } else {
                move_list.appendAssumeCapacity(Move{ .from = source_pos, .to = forward_pos, .promote_to = .none });

                if (side == .white and source_rank == 1 or side == .black and source_rank == 6) {
                    const doublemove_pos = forward_pos.tryOffset(0, forward) orelse unreachable;

                    if (!occupancy.get(doublemove_pos)) {
                        move_list.appendAssumeCapacity(Move{ .from = source_pos, .to = doublemove_pos, .promote_to = .none });
                    }
                }
            }
        }

        const attacks = pawn_attacks.getPtrConst(board.side_move).getPtrConst(source_pos).*;

        const attack_targets = attacks.intersect(board.side_boards.get(side.opposite()));
        var attack_targets_iter = attack_targets.popLsbIter();
        while (attack_targets_iter.next()) |attack_pos| {
            if (promoting) {
                addPromotions(move_list, source_pos, attack_pos);
            } else {
                move_list.appendAssumeCapacity(Move{ .from = source_pos, .to = attack_pos, .promote_to = .none });
            }
        }
    }

    if (board.en_passant) |en_passant| {
        const rank_offset: i8 = if (side == .white) -1 else 1;

        if (en_passant.tryOffset(-1, rank_offset)) |left| {
            if (pawns.get(left)) {
                move_list.appendAssumeCapacity(Move{ .from = left, .to = en_passant, .promote_to = .none });
            }
        }

        if (en_passant.tryOffset(1, rank_offset)) |right| {
            if (pawns.get(right)) {
                move_list.appendAssumeCapacity(Move{ .from = right, .to = en_passant, .promote_to = .none });
            }
        }
    }
}

fn knightMovegen(board: *const Board, not_us: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    var knights_iter = board.side_piece_boards.getPtrConst(side).getPtrConst(.knight).popLsbIter();

    while (knights_iter.next()) |position| {
        const attacks = knight_attacks.get(position).intersect(not_us);
        var attacks_iter = attacks.popLsbIter();
        while (attacks_iter.next()) |attack_pos| {
            move_list.appendAssumeCapacity(Move{ .from = position, .to = attack_pos, .promote_to = .none });
        }
    }
}

fn bishopMovegen(board: *const Board, occupancy: Bitboard, not_us: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    var bishops_iter = board.side_piece_boards.getPtrConst(side).getPtrConst(.bishop).popLsbIter();

    while (bishops_iter.next()) |position| {
        const attacks = magics.attacks_heap[magics.getBishopMoveIndex(position, occupancy)].intersect(not_us);
        var attacks_iter = attacks.popLsbIter();

        while (attacks_iter.next()) |attack_position| {
            move_list.appendAssumeCapacity(Move{ .from = position, .to = attack_position, .promote_to = .none });
        }
    }
}

fn rookMovegen(board: *const Board, occupancy: Bitboard, not_us: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    var rooks_iter = board.side_piece_boards.getPtrConst(side).getPtrConst(.rook).popLsbIter();

    while (rooks_iter.next()) |position| {
        const attacks = magics.attacks_heap[magics.getRookMoveIndex(position, occupancy)].intersect(not_us);
        var attacks_iter = attacks.popLsbIter();

        while (attacks_iter.next()) |attack_position| {
            move_list.appendAssumeCapacity(Move{ .from = position, .to = attack_position, .promote_to = .none });
        }
    }
}

fn queenMovegen(board: *const Board, occupancy: Bitboard, not_us: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    var queens_iter = board.side_piece_boards.getPtrConst(side).getPtrConst(.queen).popLsbIter();

    while (queens_iter.next()) |position| {
        const bishop_attacks = magics.attacks_heap[magics.getBishopMoveIndex(position, occupancy)];
        const rook_attacks = magics.attacks_heap[magics.getRookMoveIndex(position, occupancy)];
        var attacks_iter = bishop_attacks.union_(rook_attacks).intersect(not_us).popLsbIter();

        while (attacks_iter.next()) |attack_position| {
            move_list.appendAssumeCapacity(Move{ .from = position, .to = attack_position, .promote_to = .none });
        }
    }
}

fn kingMovegen(board: *const Board, not_us: Bitboard, move_list: *std.ArrayList(Move)) !void {
    const side = board.side_move;
    const position = board.side_piece_boards.getPtrConst(side).getPtrConst(.king).lsb() orelse unreachable;

    var attacks_iter = king_attacks.get(position).intersect(not_us).popLsbIter();

    while (attacks_iter.next()) |attack| {
        move_list.appendAssumeCapacity(Move{ .from = position, .to = attack, .promote_to = .none });
    }

    // TODO: castling
}

// Pseudo legal movegen
pub fn movegen(board: *const Board, allocator: Allocator, move_list: *std.ArrayList(Move)) !void {
    const occupancy = board.side_boards.getPtrConst(.black).union_(board.side_boards.getPtrConst(.white).*);
    const not_us = board.side_boards.getPtrConst(board.side_move).invert();

    try move_list.ensureTotalCapacityPrecise(allocator, 218);

    try pawnMovegen(board, occupancy, move_list);
    try knightMovegen(board, not_us, move_list);
    try bishopMovegen(board, occupancy, not_us, move_list);
    try rookMovegen(board, occupancy, not_us, move_list);
    try queenMovegen(board, occupancy, not_us, move_list);
    try kingMovegen(board, not_us, move_list);
}

test "pawn tests" {
    var gpa = std.heap.GeneralPurposeAllocator(.{}).init;
    var list = std.ArrayList(Move).empty;
    var board = try Board.fromFen("4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 w - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(18, list.items.len);

    list.deinit(gpa.allocator());
    list = std.ArrayList(Move).empty;

    board = try Board.fromFen("4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 b - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(18, list.items.len);

    list.deinit(gpa.allocator());
    list = std.ArrayList(Move).empty;

    board = try Board.fromFen("2k5/4ppp1/5P2/8/8/8/8/2K5 w - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(7, list.items.len);
    list.deinit(gpa.allocator());

    list = std.ArrayList(Move).empty;
    board = try Board.fromFen("4k3/8/8/8/5p2/4PPP1/8/4K3 b - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(7, list.items.len);
    list.deinit(gpa.allocator());

    list = std.ArrayList(Move).empty;
    board = try Board.fromFen("4k3/7P/8/8/8/8/8/4K3 w - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(9, list.items.len);
    list.deinit(gpa.allocator());
}

test "knight tests" {
    var gpa = std.heap.GeneralPurposeAllocator(.{}).init;
    var list = std.ArrayList(Move).empty;

    var board = try Board.fromFen("7k/8/8/4n3/8/8/8/K7 b - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(11, list.items.len);

    list.deinit(gpa.allocator());
    list = std.ArrayList(Move).empty;

    board = try Board.fromFen("7k/8/8/4n3/6p1/6P1/8/K7 b - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(10, list.items.len);

    list.deinit(gpa.allocator());
    list = std.ArrayList(Move).empty;

    board = try Board.fromFen("n6k/8/8/8/8/8/8/K7 b - - 0 1");
    try movegen(&board, gpa.allocator(), &list);
    try std.testing.expectEqual(5, list.items.len);

    list.deinit(gpa.allocator());
}
