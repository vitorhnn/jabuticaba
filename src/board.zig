const std = @import("std");
const EnumArray = std.enums.EnumArray;
const Bitboard = @import("./bitboard.zig").Bitboard;
const movegen = @import("./movegen.zig");
const defs = @import("./defs.zig");

const Piece = defs.Piece;
const Side = defs.Side;
const Position = defs.Position;
const Move = movegen.Move;

const InvalidFenError = error{
    InvalidPiece,
    IncompleteRank,
    MissingRanks,
    InvalidSide,
    Incomplete,
    InvalidCastlingRights,
};

fn parse_fen_square(board: *Board, x: u8, rank: *u6, file: *u6) !void {
    const side = if (std.ascii.isUpper(x)) Side.white else Side.black;

    const piece = try switch (x) {
        '0'...'8' => {
            file.* += @intCast(x - '0');
            return;
        },
        '/' => {
            if (file.* != 8)
                return InvalidFenError.IncompleteRank;

            rank.* += 1;
            file.* = 0;

            return;
        },
        'p', 'P' => Piece.pawn,
        'r', 'R' => Piece.rook,
        'n', 'N' => Piece.knight,
        'b', 'B' => Piece.bishop,
        'q', 'Q' => Piece.queen,
        'k', 'K' => Piece.king,
        else => InvalidFenError.InvalidPiece,
    };
    const position = Position.fromFileRank(file.*, 7 - rank.*);
    const side_board = board.side_boards.getPtr(side);
    side_board.* = side_board.set(position);
    const piece_board = board.piece_boards.getPtr(piece);
    piece_board.* = piece_board.set(position);
    file.* += 1;
}

pub const CastlingRights = packed struct(u4) {
    white_kingside: bool,
    white_queenside: bool,
    black_kingside: bool,
    black_queenside: bool,
};

fn buildCastlingRightsUpdateTable() EnumArray(Position, u4) {
    var out = EnumArray(Position, u4).initFill(0b1111);

    out.set(.h1, 0b1110);
    out.set(.a1, 0b1101);
    out.set(.e1, 0b1100);

    out.set(.h8, 0b1011);
    out.set(.a8, 0b0111);
    out.set(.e8, 0b0011);

    return out;
}

const castling_rights_update_table = buildCastlingRightsUpdateTable();

pub const Board = struct {
    side_boards: EnumArray(Side, Bitboard),
    piece_boards: EnumArray(Piece, Bitboard),
    side_move: Side,
    castling: CastlingRights,
    en_passant: ?Position,
    halfmove_clock: u8,
    fullmove_clock: u32,

    pub fn init() Board {
        const side_boards = EnumArray(Side, Bitboard).initFill(Bitboard.init());
        const piece_boards = EnumArray(Piece, Bitboard).initFill(Bitboard.init());
        const side_move = Side.white;
        const castling = std.mem.zeroInit(CastlingRights, .{});

        return Board{
            .side_boards = side_boards,
            .piece_boards = piece_boards,
            .side_move = side_move,
            .castling = castling,
            .en_passant = null,
            .halfmove_clock = 0,
            .fullmove_clock = 0,
        };
    }

    pub fn fromFen(fen: []const u8) !Board {
        var rank: u6 = 0;
        var file: u6 = 0;
        var board = Board.init();

        var it = std.mem.splitScalar(u8, fen, ' ');

        const pieces = it.first();

        for (pieces) |piece| {
            try parse_fen_square(&board, piece, &rank, &file);

            if (rank == 7 and file == 8)
                break;
        }

        if (file != 8)
            return InvalidFenError.IncompleteRank;

        if (rank != 7)
            return InvalidFenError.MissingRanks;

        const side = try (it.next() orelse InvalidFenError.Incomplete);

        board.side_move = switch (side[0]) {
            'w' => Side.white,
            'b' => Side.black,
            else => return InvalidFenError.InvalidSide,
        };

        const castling = try (it.next() orelse InvalidFenError.Incomplete);

        for (castling) |castling_info| {
            switch (castling_info) {
                'K' => board.castling.white_kingside = true,
                'Q' => board.castling.white_queenside = true,
                'k' => board.castling.black_kingside = true,
                'q' => board.castling.black_queenside = true,
                '-', ' ' => break,
                else => return InvalidFenError.InvalidCastlingRights,
            }
        }

        const en_passant = try (it.next() orelse InvalidFenError.Incomplete);

        if (en_passant[0] != '-') {
            const ep_file: u6 = @intCast(en_passant[0] - 'a');
            const ep_rank: u6 = @intCast(en_passant[1] - '1');

            board.en_passant = Position.fromFileRank(ep_file, ep_rank);
        }

        const halfmove_clock = try (it.next() orelse InvalidFenError.Incomplete);

        board.halfmove_clock = try std.fmt.parseInt(u8, halfmove_clock, 10);

        const fullmove_clock = try (it.next() orelse InvalidFenError.Incomplete);

        board.fullmove_clock = try std.fmt.parseInt(u32, fullmove_clock, 10);
        return board;
    }

    pub fn dump(self: *const Board) void {
        for (std.enums.values(Side)) |side| {
            std.debug.print("{}\n", .{side});

            self.side_boards.get(side).print();
        }

        for (std.enums.values(Piece)) |piece| {
            std.debug.print("{}\n", .{piece});
            self.piece_boards.getPtrConst(piece).print();
        }

        std.debug.print("to move: {}\n", .{self.side_move});
        std.debug.print("white castle: k {} q {}, black castle: k {} q {}\n", .{ self.castling.white_kingside, self.castling.white_queenside, self.castling.black_kingside, self.castling.black_queenside });
        std.debug.print("en passant: {?}\n", .{self.en_passant});
        std.debug.print("half clock: {}, full clock: {}\n", .{ self.halfmove_clock, self.fullmove_clock });
    }

    pub fn sidePieceBitboard(self: *const Board, side: Side, piece: Piece) Bitboard {
        const side_bb = self.side_boards.get(side);
        const piece_bb = self.piece_boards.get(piece);
        return side_bb.intersect(piece_bb);
    }

    pub fn pieceOn(self: *const Board, position: Position) ?Piece {
        for (std.enums.values(Piece)) |piece| {
            const bb = self.piece_boards.get(piece);
            if (bb.get(position))
                return piece;
        }

        return null;
    }

    pub fn occupancy(self: *const Board) Bitboard {
        return self.side_boards.get(.black).union_(self.side_boards.get(.white));
    }

    pub fn makeMove(self: Board, move: Move) ?Board {
        var next = self;
        const opponent = next.side_move.opposite();
        const piece = next.pieceOn(move.from).?;
        const board = next.side_boards.getPtr(next.side_move);

        next.halfmove_clock += 1;

        const raw_castling = @backingInt(next.castling) &
            castling_rights_update_table.get(move.from) & castling_rights_update_table.get(move.to);

        next.castling = @fromBackingInt(raw_castling);

        if (piece == .pawn) {
            next.halfmove_clock = 0;
        }

        if (move.flags.isCapture()) {
            next.halfmove_clock = 0;
            const op_board = next.side_boards.getPtr(opponent);
            if (move.flags != .ep_capture) {
                const captured_piece = next.pieceOn(move.to).?;
                const to_bb = next.piece_boards.getPtr(captured_piece);
                op_board.* = op_board.unset(move.to);
                to_bb.* = to_bb.unset(move.to);
            } else {
                const backwards: i8 = if (next.side_move == .white) -1 else 1;
                const remove_pos = next.en_passant.?.tryOffset(0, backwards).?;

                const to_bb = next.piece_boards.getPtr(Piece.pawn);
                to_bb.* = to_bb.unset(remove_pos);
                op_board.* = op_board.unset(remove_pos);
            }
        }

        board.* = board.unset(move.from).set(move.to);

        if (move.flags.isPromotion()) {
            const promo = move.flags.promoPiece();

            const from_bb = next.piece_boards.getPtr(Piece.pawn);
            const to_bb = next.piece_boards.getPtr(promo);

            from_bb.* = from_bb.unset(move.from);
            to_bb.* = to_bb.set(move.to);
        } else {
            const bb = next.piece_boards.getPtr(piece);

            bb.* = bb.unset(move.from).set(move.to);
        }

        if (move.flags == .king_castle) {
            if (next.side_move == .white) {
                if (movegen.isSquareAttacked(&next, .e1, opponent) or
                    movegen.isSquareAttacked(&next, .f1, opponent))
                    return null;
            } else {
                if (movegen.isSquareAttacked(&next, .e8, opponent) or
                    movegen.isSquareAttacked(&next, .f8, opponent))
                    return null;
            }

            const from = if (next.side_move == .black) Position.h8 else Position.h1;
            const to = if (next.side_move == .black) Position.f8 else Position.f1;

            board.* = board.unset(from).set(to);
            const piece_bb = next.piece_boards.getPtr(.rook);
            piece_bb.* = piece_bb.unset(from).set(to);
        } else if (move.flags == .queen_castle) {
            if (next.side_move == .white) {
                if (movegen.isSquareAttacked(&next, .e1, opponent) or
                    movegen.isSquareAttacked(&next, .d1, opponent))
                    return null;
            } else {
                if (movegen.isSquareAttacked(&next, .e8, opponent) or
                    movegen.isSquareAttacked(&next, .d8, opponent))
                    return null;
            }

            const from = if (next.side_move == .black) Position.a8 else Position.a1;
            const to = if (next.side_move == .black) Position.d8 else Position.d1;

            board.* = board.unset(from).set(to);
            const piece_bb = next.piece_boards.getPtr(.rook);
            piece_bb.* = piece_bb.unset(from).set(to);
        }

        if (move.flags == .double_push) {
            const backwards: i8 = if (next.side_move == .white) -1 else 1;
            next.en_passant = move.to.tryOffset(0, backwards);
        } else {
            next.en_passant = null;
        }

        if (next.side_move == .black) {
            next.fullmove_clock += 1;
        }

        const king_sq = next.sidePieceBitboard(next.side_move, .king).lsb() orelse unreachable;
        if (movegen.isSquareAttacked(&next, king_sq, opponent))
            return null;

        next.side_move = next.side_move.opposite();

        return next;
    }
};

test "starting FEN parsing" {
    const board = try Board.fromFen(defs.startingFen);
    try std.testing.expectEqual(board.sidePieceBitboard(.white, .pawn).get(Position.a2), true);
    try std.testing.expectEqual(@popCount(board.side_boards.get(Side.white).bits), 16);
    try std.testing.expectEqual(board.side_move, Side.white);
}

test "en passant" {
    const board = try Board.fromFen("r1bqkbnr/2p2ppp/p1n5/1pPpp3/3PP3/5N2/PP3PPP/RNBQKB1R w KQkq b6 0 6");
    try std.testing.expectEqual(board.en_passant, Position.b6);
    try std.testing.expectEqual(board.fullmove_clock, 6);
}
