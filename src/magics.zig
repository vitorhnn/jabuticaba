const std = @import("std");
const defs = @import("./defs.zig");
const Bitboard = @import("./bitboard.zig").Bitboard;
const Position = defs.Position;

const MagicEntry = struct {
    mask: Bitboard,
    magic: u64,
    offset: u32,
};

fn getRookBlockers(position: Position) Bitboard {
    @setEvalBranchQuota(2000);
    const fileBitboard = Bitboard.fileBitboard(position.getFile());
    const rankBitboard = Bitboard.rankBitboard(position.getRank());

    const notEdgesBitboard = (Bitboard.fileBitboard(0).union_(Bitboard.fileBitboard(7)).union_(Bitboard.rankBitboard(0)).union_(Bitboard.rankBitboard(7))).invert();

    const notPositionBitboard = Bitboard.init().set(position).invert();

    const moves = fileBitboard.union_(rankBitboard);

    return moves.intersect(notEdgesBitboard).intersect(notPositionBitboard);
}

// Black magics by Volker Annuss and Niklas Fiekas
// http://talkchess.com/forum/viewtopic.php?t=64790
fn genRookMagics() std.EnumArray(Position, MagicEntry) {
    var output = std.EnumArray(Position, MagicEntry).initUndefined();

    const magics = .{
        .{ 0x80280013ff84ffff, 10890 },
        .{ 0x5ffbfefdfef67fff, 50579 },
        .{ 0xffeffaffeffdffff, 62020 },
        .{ 0x003000900300008a, 67322 },
        .{ 0x0050028010500023, 80251 },
        .{ 0x0020012120a00020, 58503 },
        .{ 0x0030006000c00030, 51175 },
        .{ 0x0058005806b00002, 83130 },
        .{ 0x7fbff7fbfbeafffc, 50430 },
        .{ 0x0000140081050002, 21613 },
        .{ 0x0000180043800048, 72625 },
        .{ 0x7fffe800021fffb8, 80755 },
        .{ 0xffffcffe7fcfffaf, 69753 },
        .{ 0x00001800c0180060, 26973 },
        .{ 0x4f8018005fd00018, 84972 },
        .{ 0x0000180030620018, 31958 },
        .{ 0x00300018010c0003, 69272 },
        .{ 0x0003000c0085ffff, 48372 },
        .{ 0xfffdfff7fbfefff7, 65477 },
        .{ 0x7fc1ffdffc001fff, 43972 },
        .{ 0xfffeffdffdffdfff, 57154 },
        .{ 0x7c108007befff81f, 53521 },
        .{ 0x20408007bfe00810, 30534 },
        .{ 0x0400800558604100, 16548 },
        .{ 0x0040200010080008, 46407 },
        .{ 0x0010020008040004, 11841 },
        .{ 0xfffdfefff7fbfff7, 21112 },
        .{ 0xfebf7dfff8fefff9, 44214 },
        .{ 0xc00000ffe001ffe0, 57925 },
        .{ 0x4af01f00078007c3, 29574 },
        .{ 0xbffbfafffb683f7f, 17309 },
        .{ 0x0807f67ffa102040, 40143 },
        .{ 0x200008e800300030, 64659 },
        .{ 0x0000008780180018, 70469 },
        .{ 0x0000010300180018, 62917 },
        .{ 0x4000008180180018, 60997 },
        .{ 0x008080310005fffa, 18554 },
        .{ 0x4000188100060006, 14385 },
        .{ 0xffffff7fffbfbfff, 0 },
        .{ 0x0000802000200040, 38091 },
        .{ 0x20000202ec002800, 25122 },
        .{ 0xfffff9ff7cfff3ff, 60083 },
        .{ 0x000000404b801800, 72209 },
        .{ 0x2000002fe03fd000, 67875 },
        .{ 0xffffff6ffe7fcffd, 56290 },
        .{ 0xbff7efffbfc00fff, 43807 },
        .{ 0x000000100800a804, 73365 },
        .{ 0x6054000a58005805, 76398 },
        .{ 0x0829000101150028, 20024 },
        .{ 0x00000085008a0014, 9513 },
        .{ 0x8000002b00408028, 24324 },
        .{ 0x4000002040790028, 22996 },
        .{ 0x7800002010288028, 23213 },
        .{ 0x0000001800e08018, 56002 },
        .{ 0xa3a80003f3a40048, 22809 },
        .{ 0x2003d80000500028, 44545 },
        .{ 0xfffff37eefefdfbe, 36072 },
        .{ 0x40000280090013c1, 4750 },
        .{ 0xbf7ffeffbffaf71f, 6014 },
        .{ 0xfffdffff777b7d6e, 36054 },
        .{ 0x48300007e8080c02, 78538 },
        .{ 0xafe0000fff780402, 28745 },
        .{ 0xee73fffbffbb77fe, 8555 },
        .{ 0x0002000308482882, 1009 },
    };

    for (std.enums.values(Position), 0..) |position, i| {
        output.set(position, MagicEntry{
            .mask = getRookBlockers(position).invert(),
            .magic = magics[i][0],
            .offset = magics[i][1],
        });
    }

    return output;
}

const rook_magics = genRookMagics();

test "dog" {
    for (std.enums.values(Position)) |position| {
        std.debug.print("{any}\n", .{rook_magics.get(position)});
    }
}
