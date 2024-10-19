const std = @import("std");

const Position = enum {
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
};

const Side = enum {
    white,
    black,
};

const BitBoard = struct {
    bits: u64,

    fn init() BitBoard {
        return BitBoard{
            .bits = 0,
        };
    }

    fn clone(self: BitBoard) BitBoard {
        return BitBoard{ .bits = self.bits };
    }

    fn set(self: *BitBoard, position: Position) void {
        self.bits |= @as(u64, 1) << @intFromEnum(position);
    }

    fn get(self: BitBoard, position: Position) bool {
        return (self.bits & @as(u64, 1) << @intFromEnum(position)) != 0;
    }

    fn pop(self: BitBoard, position: Position) bool {
        self.bits &= ~(@as(u64, 1) << @enumFromInt(position));
    }

    fn negate(self: BitBoard) BitBoard {
        var other = self.clone();
        other.bits = ~other.bits;
        return other;
    }

    fn intersect(self: BitBoard, other: BitBoard) BitBoard {
        var result = self.clone();
        result.bits = self.bits & other.bits;
        return result;
    }

    fn union_(self: BitBoard, other: BitBoard) BitBoard {
        var result = self.clone();
        result.bits = self.bits | other.bits;
        return result;
    }

    fn print(self: BitBoard) void {
        for (0..8) |rank| {
            for (0..8) |file| {
                if (file == 0) {
                    std.debug.print(" {d} ", .{8 - rank});
                }
                const position: Position = @enumFromInt(rank * 8 + file);
                const isset: u32 = if (self.get(position)) 1 else 0;
                std.debug.print(" {d}", .{isset});
            }

            std.debug.print("\n", .{});
        }

        std.debug.print("\n    a b c d e f g h\n", .{});
    }
};

pub fn main() !void {
    var board = BitBoard.init();
    board.set(Position.e4);
    board.print();
    const inv_b = board.negate();
    inv_b.print();
}
