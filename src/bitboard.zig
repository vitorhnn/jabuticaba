const std = @import("std");
const defs = @import("./defs.zig");

const Position = defs.Position;

pub const Bitboard = packed struct {
    bits: u64,

    pub fn init() Bitboard {
        return Bitboard{
            .bits = 0,
        };
    }

    pub fn fromBits(bits: u64) Bitboard {
        return Bitboard{
            .bits = bits,
        };
    }

    pub fn set(self: Bitboard, position: Position) Bitboard {
        var other = self;
        other.bits |= @as(u64, 1) << @intFromEnum(position);
        return other;
    }

    pub fn unset(self: Bitboard, position: Position) Bitboard {
        var other = self;
        other.bits &= ~(@as(u64, 1) << @intFromEnum(position));
        return other;
    }

    pub fn get(self: Bitboard, position: Position) bool {
        return (self.bits & @as(u64, 1) << @intFromEnum(position)) != 0;
    }

    pub fn invert(self: Bitboard) Bitboard {
        var other = self;
        other.bits = ~other.bits;
        return other;
    }

    pub fn intersect(self: Bitboard, other: Bitboard) Bitboard {
        var result = self;
        result.bits = self.bits & other.bits;
        return result;
    }

    pub fn union_(self: Bitboard, other: Bitboard) Bitboard {
        var result = self;
        result.bits = self.bits | other.bits;
        return result;
    }

    pub fn count(self: Bitboard) u8 {
        return @popCount(self.bits);
    }

    pub fn isEmpty(self: Bitboard) bool {
        return self.bits == 0;
    }

    pub fn lsb(self: Bitboard) ?Position {
        if (self.isEmpty())
            return null;
        return @enumFromInt(@ctz(self.bits));
    }

    pub fn popLsb(self: Bitboard) ?struct { bitboard: Bitboard, position: Position } {
        if (self.isEmpty())
            return null;

        var result = self;

        const pos: Position = @enumFromInt(@ctz(result.bits));
        result.bits &= result.bits - 1;
        return .{
            .bitboard = result,
            .position = pos,
        };
    }

    pub fn popLsbIter(self: Bitboard) LsbIterator {
        return LsbIterator{ .value = self };
    }

    pub const LsbIterator = struct {
        value: Bitboard,

        pub fn next(self: *LsbIterator) ?Position {
            if (self.value.isEmpty())
                return null;

            const pos: Position = @enumFromInt(@ctz(self.value.bits));
            self.value.bits &= self.value.bits - 1;

            return pos;
        }
    };

    pub fn fileBitboard(file: u6) Bitboard {
        const file1Bits: u64 = 0x101010101010101;

        return Bitboard.fromBits(file1Bits << (file));
    }

    pub fn rankBitboard(rank: u6) Bitboard {
        const rank1Bitboard: u64 = 0xff;

        return Bitboard.fromBits(rank1Bitboard << (rank * 8));
    }

    pub fn print(self: Bitboard) void {
        var rank: usize = 8;
        while (rank > 0) {
            rank -= 1;
            for (0..8) |file| {
                if (file == 0) {
                    std.debug.print(" {d} ", .{rank + 1});
                }
                const position = Position.fromFileRank(@intCast(file), @intCast(rank));
                const isset: u32 = if (self.get(position)) 1 else 0;
                std.debug.print(" {d}", .{isset});
            }

            std.debug.print("\n", .{});
        }

        std.debug.print("\n    a b c d e f g h\n", .{});
    }
};

test "set pop get" {
    var board = Bitboard.init();
    board = board.set(Position.a1);
    try std.testing.expectEqual(board.get(Position.a1), true);
    board = board.unset(Position.a1);
    try std.testing.expectEqual(board.get(Position.a1), false);
}

test "rank and file bitboard helpers" {
    var board = Bitboard.fileBitboard(1);
    try std.testing.expectEqual(true, board.get(Position.b3));

    board = Bitboard.rankBitboard(1);
    try std.testing.expectEqual(true, board.get(Position.b2));
}
