const std = @import("std");
const EnumArray = std.enums.EnumArray;
const Bitboard = @import("./bitboard.zig").Bitboard;
const defs = @import("./defs.zig");

const Piece = defs.Piece;
const Side = defs.Side;
const Position = defs.Position;

const PieceCount = @typeInfo(Piece).@"enum".fields.len;
const SideCount = @typeInfo(Side).@"enum".fields.len;

const InvalidFenError = error{
    InvalidPiece,
    IncompleteRank,
    MissingRanks,
    InvalidSide,
    Incomplete,
    InvalidCastlingRights,
};

fn parse_fen_square(board: *Board, x: u8, rank: *u32, file: *u32) !void {
    const side = if (std.ascii.isUpper(x)) Side.white else Side.black;

    const piece = try switch (x) {
        '0'...'8' => {
            file.* += x - '0';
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
    const position = Position.fromRankFile(7 - rank.*, file.*);
    const side_board = board.side_boards.getPtr(side);
    side_board.* = side_board.set(position);
    const side_piece_board = board.side_piece_boards.getPtr(side).getPtr(piece);
    side_piece_board.* = side_piece_board.set(position);
    file.* += 1;
}

pub const CastlingRights = packed struct {
    white_kingside: bool,
    white_queenside: bool,
    black_kingside: bool,
    black_queenside: bool,
};

pub const Board = struct {
    const PieceBitboards = EnumArray(Piece, Bitboard);
    const SidePieceBitboards = EnumArray(Side, PieceBitboards);

    side_boards: EnumArray(Side, Bitboard),
    side_piece_boards: SidePieceBitboards,
    side_move: Side,
    castling: CastlingRights,
    en_passant: ?Position,
    halfmove_clock: u8,
    fullmove_clock: u32,

    pub fn init() Board {
        const side_boards = EnumArray(Side, Bitboard).initFill(Bitboard.init());
        const side_piece_boards = SidePieceBitboards.initFill(PieceBitboards.initFill(Bitboard.init()));
        const side_move = Side.white;
        const castling = std.mem.zeroInit(CastlingRights, .{});

        return Board{
            .side_boards = side_boards,
            .side_piece_boards = side_piece_boards,
            .side_move = side_move,
            .castling = castling,
            .en_passant = null,
            .halfmove_clock = 0,
            .fullmove_clock = 0,
        };
    }

    pub fn fromFen(fen: []const u8) !Board {
        var rank: u32 = 0;
        var file: u32 = 0;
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
            const ep_file = en_passant[0] - 'a';
            const ep_rank = en_passant[1] - '1';

            board.en_passant = Position.fromRankFile(ep_rank, ep_file);
        }

        const halfmove_clock = try (it.next() orelse InvalidFenError.Incomplete);

        board.halfmove_clock = try std.fmt.parseInt(u8, halfmove_clock, 10);

        const fullmove_clock = try (it.next() orelse InvalidFenError.Incomplete);

        board.fullmove_clock = try std.fmt.parseInt(u32, fullmove_clock, 10);
        return board;
    }

    pub fn dump(self: Board) void {
        for (self.side_boards.values) |board| {
            board.print();
        }

        for (self.side_piece_boards.get(Side.white).values) |board| {
            board.print();
        }

        for (self.side_piece_boards.get(Side.black).values) |board| {
            board.print();
        }

        std.debug.print("to move: {}\n", .{self.side_move});
        std.debug.print("white castle: k {} q {}, black castle: k {} q {}\n", .{ self.castling.white_kingside, self.castling.white_queenside, self.castling.black_kingside, self.castling.black_queenside });
        std.debug.print("en passant: {?}\n", .{self.en_passant});
        std.debug.print("half clock: {}, full clock: {}\n", .{ self.halfmove_clock, self.fullmove_clock });
    }
};

test "starting FEN parsing" {
    const board = try Board.fromFen(defs.startingFen);
    try std.testing.expectEqual(board.side_piece_boards.get(Side.white).get(Piece.pawn).get(Position.a2), true);
    try std.testing.expectEqual(@popCount(board.side_boards.get(Side.white).bits), 16);
    try std.testing.expectEqual(board.side_move, Side.white);
}

test "en passant" {
    const board = try Board.fromFen("r1bqkbnr/2p2ppp/p1n5/1pPpp3/3PP3/5N2/PP3PPP/RNBQKB1R w KQkq b6 0 6");
    try std.testing.expectEqual(board.en_passant, Position.b6);
    try std.testing.expectEqual(board.fullmove_clock, 6);
}
