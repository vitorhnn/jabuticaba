const std = @import("std");

pub const startingFen = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";
pub const Position = enum(u6) {
    a8,
    b8,
    c8,
    d8,
    e8,
    f8,
    g8,
    h8,
    a7,
    b7,
    c7,
    d7,
    e7,
    f7,
    g7,
    h7,
    a6,
    b6,
    c6,
    d6,
    e6,
    f6,
    g6,
    h6,
    a5,
    b5,
    c5,
    d5,
    e5,
    f5,
    g5,
    h5,
    a4,
    b4,
    c4,
    d4,
    e4,
    f4,
    g4,
    h4,
    a3,
    b3,
    c3,
    d3,
    e3,
    f3,
    g3,
    h3,
    a2,
    b2,
    c2,
    d2,
    e2,
    f2,
    g2,
    h2,
    a1,
    b1,
    c1,
    d1,
    e1,
    f1,
    g1,
    h1,

    pub fn getRank(self: Position) u32 {
        return 8 - (@as(u32, @intFromEnum(self)) / 8);
    }

    pub fn getFile(self: Position) u32 {
        const numeric = @as(u32, @intFromEnum(self));
        return (numeric % 8) + 1;
    }

    pub fn fromRankFile(rank: u32, file: u32) Position {
        const conv = (7 - (rank - 1)) * 8 + (file - 1);
        return @enumFromInt(conv);
    }
};

test "rank and file to position" {
    try std.testing.expectEqual(Position.a1, Position.fromRankFile(1, 1));
}

test "getRank" {
    try std.testing.expectEqual(Position.a1.getRank(), 1);
    try std.testing.expectEqual(Position.a2.getRank(), 2);
    try std.testing.expectEqual(Position.h8.getRank(), 8);
}

test "getFile" {
    try std.testing.expectEqual(Position.a1.getFile(), 1);
    try std.testing.expectEqual(Position.a2.getFile(), 1);
    try std.testing.expectEqual(Position.b1.getFile(), 2);
    try std.testing.expectEqual(Position.h1.getFile(), 8);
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
