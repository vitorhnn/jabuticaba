const std = @import("std");

pub const startingFen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
pub const Position = enum(u6) {
    a1,
    b1,
    c1,
    d1,
    e1,
    f1,
    g1,
    h1,
    a2,
    b2,
    c2,
    d2,
    e2,
    f2,
    g2,
    h2,
    a3,
    b3,
    c3,
    d3,
    e3,
    f3,
    g3,
    h3,
    a4,
    b4,
    c4,
    d4,
    e4,
    f4,
    g4,
    h4,
    a5,
    b5,
    c5,
    d5,
    e5,
    f5,
    g5,
    h5,
    a6,
    b6,
    c6,
    d6,
    e6,
    f6,
    g6,
    h6,
    a7,
    b7,
    c7,
    d7,
    e7,
    f7,
    g7,
    h7,
    a8,
    b8,
    c8,
    d8,
    e8,
    f8,
    g8,
    h8,

    pub fn getRank(self: Position) u6 {
        return @as(u6, @intFromEnum(self)) / 8;
    }

    pub fn getFile(self: Position) u6 {
        const numeric = @as(u6, @intFromEnum(self));
        return (numeric % 8);
    }

    pub fn fromFileRank(file: u6, rank: u6) Position {
        const conv = file + rank * 8;
        return @enumFromInt(conv);
    }

    pub fn tryOffset(self: Position, file_offset: i8, rank_offset: i8) ?Position {
        const new_file = @as(i8, self.getFile()) + file_offset;
        const new_rank = @as(i8, self.getRank()) + rank_offset;

        if (new_file < 0 or new_rank < 0 or new_file > 7 or new_rank > 7) {
            return null;
        }

        return Position.fromFileRank(@intCast(new_file), @intCast(new_rank));
    }
};

test "rank and file to position" {
    try std.testing.expectEqual(Position.a1, Position.fromFileRank(0, 0));
    try std.testing.expectEqual(Position.b1, Position.fromFileRank(1, 0));
    try std.testing.expectEqual(Position.b2, Position.fromFileRank(1, 1));
}

test "getRank" {
    try std.testing.expectEqual(0, Position.a1.getRank());
    try std.testing.expectEqual(1, Position.a2.getRank());
    try std.testing.expectEqual(7, Position.h8.getRank());
}

test "getFile" {
    try std.testing.expectEqual(0, Position.a1.getFile());
    try std.testing.expectEqual(0, Position.a2.getFile());
    try std.testing.expectEqual(1, Position.b1.getFile());
    try std.testing.expectEqual(7, Position.h1.getFile());
}

pub const Piece = enum {
    pawn,
    knight,
    bishop,
    rook,
    queen,
    king,
};

pub const Side = enum {
    white,
    black,

    pub fn opposite(self: Side) Side {
        return switch (self) {
            .white => .black,
            .black => .white,
        };
    }
};
