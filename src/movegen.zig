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

pub const PromoPiece = enum(u2) {
    knight,
    bishop,
    rook,
    queen,

    fn toPiece(self: PromoPiece) Piece {
        return switch (self) {
            .knight => Piece.knight,
            .bishop => Piece.bishop,
            .rook => Piece.rook,
            .queen => Piece.queen,
        };
    }
};

pub const Move = packed struct(u16) {
    from: Position,
    to: Position,
    flags: Flags,

    pub fn initInvalid() Move {
        return .{ .from = .a1, .to = .a1, .flags = @fromBackingInt(0) };
    }

    pub fn isInvalid(self: Move) bool {
        return self.from == self.to and self.from == .a1 and self.flags == .quiet;
    }

    pub fn toUci(self: Move, buf: *[5]u8) []const u8 {
        buf[0] = 'a' + @as(u8, self.from.getFile());
        buf[1] = '1' + @as(u8, self.from.getRank());
        buf[2] = 'a' + @as(u8, self.to.getFile());
        buf[3] = '1' + @as(u8, self.to.getRank());

        if (self.flags.isPromotion()) {
            buf[4] = switch (self.flags.promoPiece()) {
                .knight => 'n',
                .bishop => 'b',
                .rook => 'r',
                .queen => 'q',
                else => unreachable,
            };

            return buf[0..5];
        }

        return buf[0..4];
    }

    pub const Flags = enum(u4) {
        quiet = 0b0000,
        double_push = 0b0001,
        king_castle = 0b0010,
        queen_castle = 0b0011,
        capture = 0b0100,
        ep_capture = 0b0101,
        knight_promo = 0b1000,
        bishop_promo = 0b1001,
        rook_promo = 0b1010,
        queen_promo = 0b1011,
        knight_promo_capture = 0b1100,
        bishop_promo_capture = 0b1101,
        rook_promo_capture = 0b1110,
        queen_promo_capture = 0b1111,

        pub fn isCapture(self: Flags) bool {
            return (@backingInt(self) & 0b0100) != 0;
        }

        pub fn isPromotion(self: Flags) bool {
            return (@backingInt(self) & 0b1000) != 0;
        }

        pub fn promoPiece(self: Flags) Piece {
            const p: PromoPiece = @fromBackingInt(@intCast(@backingInt(self) & 0b0011));
            return p.toPiece();
        }

        pub fn makePromo(piece: PromoPiece, is_capture: bool) Flags {
            const cap_bit: u4 = if (is_capture) 0b0100 else 0;
            return @fromBackingInt(@intCast(0b1000 | cap_bit | @backingInt(piece)));
        }
    };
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

fn addPromotions(move_list: *std.ArrayList(Move), from: Position, to: Position, is_capture: bool) void {
    move_list.appendAssumeCapacity(Move{
        .from = from,
        .to = to,
        .flags = .makePromo(.knight, is_capture),
    });
    move_list.appendAssumeCapacity(Move{
        .from = from,
        .to = to,
        .flags = .makePromo(.bishop, is_capture),
    });
    move_list.appendAssumeCapacity(Move{
        .from = from,
        .to = to,
        .flags = .makePromo(.rook, is_capture),
    });
    move_list.appendAssumeCapacity(Move{
        .from = from,
        .to = to,
        .flags = .makePromo(.queen, is_capture),
    });
}

fn pawnMovegen(board: *const Board, occupancy: Bitboard, move_list: *std.ArrayList(Move)) void {
    const side = board.side_move;
    const pawns = board.sidePieceBitboard(side, .pawn);
    var pawns_iter = pawns.popLsbIter();
    while (pawns_iter.next()) |source_pos| {
        const forward: i8 = if (side == .white) 1 else -1;
        const forward_pos = source_pos.tryOffset(0, forward) orelse unreachable;

        const source_rank = source_pos.getRank();

        const promoting = (side == .white and source_rank == 6) or (side == .black and source_rank == 1);

        if (!occupancy.get(forward_pos)) {
            if (promoting) {
                addPromotions(move_list, source_pos, forward_pos, false);
            } else {
                move_list.appendAssumeCapacity(Move{
                    .from = source_pos,
                    .to = forward_pos,
                    .flags = .quiet,
                });

                if (side == .white and source_rank == 1 or side == .black and source_rank == 6) {
                    const doublemove_pos = forward_pos.tryOffset(0, forward) orelse unreachable;

                    if (!occupancy.get(doublemove_pos)) {
                        move_list.appendAssumeCapacity(Move{
                            .from = source_pos,
                            .to = doublemove_pos,
                            .flags = .double_push,
                        });
                    }
                }
            }
        }

        const attacks = pawn_attacks.getPtrConst(board.side_move).getPtrConst(source_pos).*;

        const attack_targets = attacks.intersect(board.side_boards.get(side.opposite()));
        var attack_targets_iter = attack_targets.popLsbIter();
        while (attack_targets_iter.next()) |attack_pos| {
            if (promoting) {
                addPromotions(move_list, source_pos, attack_pos, true);
            } else {
                move_list.appendAssumeCapacity(Move{
                    .from = source_pos,
                    .to = attack_pos,
                    .flags = .capture,
                });
            }
        }
    }

    if (board.en_passant) |en_passant| {
        const rank_offset: i8 = if (side == .white) -1 else 1;

        if (en_passant.tryOffset(-1, rank_offset)) |left| {
            if (pawns.get(left)) {
                move_list.appendAssumeCapacity(Move{
                    .from = left,
                    .to = en_passant,
                    .flags = .ep_capture,
                });
            }
        }

        if (en_passant.tryOffset(1, rank_offset)) |right| {
            if (pawns.get(right)) {
                move_list.appendAssumeCapacity(Move{
                    .from = right,
                    .to = en_passant,
                    .flags = .ep_capture,
                });
            }
        }
    }
}

fn pushMoves(enemy_bb: Bitboard, position: Position, attacks: Bitboard, move_list: *std.ArrayList(Move)) void {
    const captures = attacks.intersect(enemy_bb);
    var captures_iter = captures.popLsbIter();
    while (captures_iter.next()) |capture_position| {
        move_list.appendAssumeCapacity(Move{
            .from = position,
            .to = capture_position,
            .flags = .capture,
        });
    }

    const quiets = attacks.difference(captures);
    var quiets_iter = quiets.popLsbIter();
    while (quiets_iter.next()) |quiet_position| {
        move_list.appendAssumeCapacity(Move{
            .from = position,
            .to = quiet_position,
            .flags = .quiet,
        });
    }
}

fn knightMovegen(board: *const Board, not_us: Bitboard, move_list: *std.ArrayList(Move)) void {
    const side = board.side_move;
    const enemy_bb = board.side_boards.get(side.opposite());
    var knights_iter = board.sidePieceBitboard(side, .knight).popLsbIter();

    while (knights_iter.next()) |position| {
        const attacks = knight_attacks.get(position).intersect(not_us);
        pushMoves(enemy_bb, position, attacks, move_list);
    }
}

fn bishopMovegen(board: *const Board, occupancy: Bitboard, not_us: Bitboard, move_list: *std.ArrayList(Move)) void {
    const side = board.side_move;
    const enemy_bb = board.side_boards.get(side.opposite());
    var bishops_iter = board.sidePieceBitboard(side, .bishop).popLsbIter();

    while (bishops_iter.next()) |position| {
        const attacks = magics.attacks_heap[magics.getBishopMoveIndex(position, occupancy)].intersect(not_us);
        pushMoves(enemy_bb, position, attacks, move_list);
    }
}

fn rookMovegen(board: *const Board, occupancy: Bitboard, not_us: Bitboard, move_list: *std.ArrayList(Move)) void {
    const side = board.side_move;
    const enemy_bb = board.side_boards.get(side.opposite());
    var rooks_iter = board.sidePieceBitboard(side, .rook).popLsbIter();

    while (rooks_iter.next()) |position| {
        const attacks = magics.attacks_heap[magics.getRookMoveIndex(position, occupancy)].intersect(not_us);
        pushMoves(enemy_bb, position, attacks, move_list);
    }
}

fn queenMovegen(board: *const Board, occupancy: Bitboard, not_us: Bitboard, move_list: *std.ArrayList(Move)) void {
    const side = board.side_move;
    const enemy_bb = board.side_boards.get(side.opposite());
    var queens_iter = board.sidePieceBitboard(side, .queen).popLsbIter();

    while (queens_iter.next()) |position| {
        const bishop_attacks = magics.attacks_heap[magics.getBishopMoveIndex(position, occupancy)];
        const rook_attacks = magics.attacks_heap[magics.getRookMoveIndex(position, occupancy)];
        const attacks = bishop_attacks.union_(rook_attacks).intersect(not_us);
        pushMoves(enemy_bb, position, attacks, move_list);
    }
}

const wk_empty_mask = Bitboard.init().set(.f1).set(.g1);
const wq_empty_mask = Bitboard.init().set(.b1).set(.c1).set(.d1);
const bk_empty_mask = Bitboard.init().set(.f8).set(.g8);
const bq_empty_mask = Bitboard.init().set(.b8).set(.c8).set(.d8);

fn kingMovegen(board: *const Board, occupancy: Bitboard, not_us: Bitboard, move_list: *std.ArrayList(Move)) void {
    const side = board.side_move;
    const enemy_bb = board.side_boards.get(side.opposite());
    const position = board.sidePieceBitboard(side, .king).lsb() orelse unreachable;

    const attacks = king_attacks.get(position).intersect(not_us);
    pushMoves(enemy_bb, position, attacks, move_list);

    if (board.side_move == .white) {
        if (board.castling.white_kingside and occupancy.intersect(wk_empty_mask).isEmpty()) {
            move_list.appendAssumeCapacity(Move{
                .from = position,
                .to = .g1,
                .flags = .king_castle,
            });
        }
        if (board.castling.white_queenside and occupancy.intersect(wq_empty_mask).isEmpty()) {
            move_list.appendAssumeCapacity(Move{
                .from = position,
                .to = .c1,
                .flags = .queen_castle,
            });
        }
    } else {
        if (board.castling.black_kingside and occupancy.intersect(bk_empty_mask).isEmpty()) {
            move_list.appendAssumeCapacity(Move{
                .from = position,
                .to = .g8,
                .flags = .king_castle,
            });
        }
        if (board.castling.black_queenside and occupancy.intersect(bq_empty_mask).isEmpty()) {
            move_list.appendAssumeCapacity(Move{
                .from = position,
                .to = .c8,
                .flags = .queen_castle,
            });
        }
    }
}

// Pseudo legal movegen
pub fn movegen(board: *const Board, move_list: *std.ArrayList(Move)) void {
    std.debug.assert(move_list.items.len == 0);
    std.debug.assert(move_list.capacity >= 512);

    const occupancy = board.occupancy();
    const not_us = board.side_boards.getPtrConst(board.side_move).invert();

    pawnMovegen(board, occupancy, move_list);
    knightMovegen(board, not_us, move_list);
    bishopMovegen(board, occupancy, not_us, move_list);
    rookMovegen(board, occupancy, not_us, move_list);
    queenMovegen(board, occupancy, not_us, move_list);
    kingMovegen(board, occupancy, not_us, move_list);
}

pub fn isSquareAttacked(board: *const Board, square: Position, attacker: Side) bool {
    const occupancy = board.occupancy();
    const attacker_pawns = board.sidePieceBitboard(attacker, .pawn);
    if (!pawn_attacks.getPtrConst(attacker.opposite()).getPtrConst(square).intersect(attacker_pawns).isEmpty())
        return true;
    const attacker_knights = board.sidePieceBitboard(attacker, .knight);
    if (!knight_attacks.get(square).intersect(attacker_knights).isEmpty())
        return true;

    const attacker_queens = board.sidePieceBitboard(attacker, .queen);
    const attacker_bishops = board.sidePieceBitboard(attacker, .bishop);

    const bishop_attacks = magics.attacks_heap[magics.getBishopMoveIndex(square, occupancy)];
    if (!bishop_attacks.intersect(attacker_queens.union_(attacker_bishops)).isEmpty())
        return true;

    const attacker_rooks = board.sidePieceBitboard(attacker, .rook);

    const rook_attacks = magics.attacks_heap[magics.getRookMoveIndex(square, occupancy)];
    if (!rook_attacks.intersect(attacker_queens.union_(attacker_rooks)).isEmpty())
        return true;

    const attacker_kings = board.sidePieceBitboard(attacker, .king);
    if (!king_attacks.get(square).intersect(attacker_kings).isEmpty())
        return true;

    return false;
}

test "pawn tests" {
    var gpa = std.heap.DebugAllocator(.{}).init;
    var list = try std.ArrayList(Move).initCapacity(gpa.allocator(), 512);
    var board = try Board.fromFen("4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 w - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(18, list.items.len);

    list.clearRetainingCapacity();

    board = try Board.fromFen("4k3/pppppppp/8/8/8/8/PPPPPPPP/4K3 b - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(18, list.items.len);

    list.clearRetainingCapacity();

    board = try Board.fromFen("2k5/4ppp1/5P2/8/8/8/8/2K5 w - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(7, list.items.len);

    list.clearRetainingCapacity();
    board = try Board.fromFen("4k3/8/8/8/5p2/4PPP1/8/4K3 b - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(7, list.items.len);

    list.clearRetainingCapacity();
    board = try Board.fromFen("4k3/7P/8/8/8/8/8/4K3 w - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(9, list.items.len);
}

test "knight tests" {
    var gpa = std.heap.DebugAllocator(.{}).init;
    var list = try std.ArrayList(Move).initCapacity(gpa.allocator(), 512);

    var board = try Board.fromFen("7k/8/8/4n3/8/8/8/K7 b - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(11, list.items.len);

    list.clearRetainingCapacity();

    board = try Board.fromFen("7k/8/8/4n3/6p1/6P1/8/K7 b - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(10, list.items.len);

    list.clearRetainingCapacity();

    board = try Board.fromFen("n6k/8/8/8/8/8/8/K7 b - - 0 1");
    movegen(&board, &list);
    try std.testing.expectEqual(5, list.items.len);
}
