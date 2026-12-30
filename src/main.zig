const std = @import("std");
const defs = @import("./defs.zig");
const Piece = defs.Piece;
const Position = defs.Position;
const Bitboard = @import("./bitboard.zig").Bitboard;
const Board = @import("./board.zig").Board;
const movegen = @import("./movegen.zig");
const search = @import("./search.zig");

const Command = enum {
    uci,
    quit,
    isready,
    position,
    go,
};

pub fn main(init: std.process.Init) !void {
    var stdin_buffer: [16384]u8 = undefined;
    var stdout_buffer: [16384]u8 = undefined;
    var stdin_reader = std.Io.File.stdin().reader(init.io, &stdin_buffer);
    var stdout_writer = std.Io.File.stdout().writer(init.io, &stdout_buffer);

    const stdin = &stdin_reader.interface;
    const stdout = &stdout_writer.interface;

    var quit = false;
    var board = Board.init();

    while (!quit) {
        const line = try stdin.takeDelimiter('\n') orelse break;
        const trimmed = std.mem.trimEnd(u8, line, &std.ascii.whitespace);
        var it = std.mem.tokenizeScalar(u8, trimmed, ' ');

        const cmd = std.meta.stringToEnum(Command, it.next() orelse continue) orelse continue;

        switch (cmd) {
            .uci => {
                try stdout.writeAll("id name jabuticaba\n");
                try stdout.writeAll("id author Victor Chiletto\n");
                try stdout.writeAll("uciok\n");
                try stdout.flush();
            },
            .quit => {
                quit = true;
            },
            .isready => {
                try stdout.writeAll("readyok\n");
                try stdout.flush();
            },
            .position => {
                const next = it.next() orelse continue;

                if (std.mem.eql(u8, next, "startpos")) {
                    board = try Board.fromFen(defs.startingFen);
                    if (it.next()) |tok| {
                        if (!std.mem.eql(u8, tok, "moves"))
                            continue;
                    }
                } else if (std.mem.eql(u8, next, "fen")) {
                    const rest = it.rest();
                    if (std.mem.indexOf(u8, rest, "moves")) |moves_idx| {
                        const fen = std.mem.trimEnd(u8, rest[0..moves_idx], " \t");
                        board = try Board.fromFen(fen);

                        const moves_start = rest[moves_idx + "moves".len ..];
                        it = std.mem.tokenizeScalar(u8, moves_start, ' ');
                    } else {
                        board = try Board.fromFen(rest);
                        continue;
                    }
                } else {
                    continue;
                }

                while (it.next()) |move_str| {
                    board = applyUciMove(board, move_str) orelse break;
                }
            },
            .go => {
                var search_params = search.SearchParams{};
                while (it.next()) |subcommand| {
                    if (std.mem.eql(u8, subcommand, "depth")) {
                        search_params.max_depth = readFromUciLine(u8, &it) orelse continue;
                    } else if (std.mem.eql(u8, subcommand, "wtime")) {
                        search_params.wtime = readFromUciLine(u8, &it) orelse continue;
                    } else if (std.mem.eql(u8, subcommand, "btime")) {
                        search_params.btime = readFromUciLine(u8, &it) orelse continue;
                    } else if (std.mem.eql(u8, subcommand, "winc")) {
                        search_params.winc = readFromUciLine(u8, &it) orelse continue;
                    } else if (std.mem.eql(u8, subcommand, "binc")) {
                        search_params.binc = readFromUciLine(u8, &it) orelse continue;
                    }
                }

                const best_move = try search.search(stdout, board, &search_params);
                var ucibuf: [5]u8 = undefined;
                const uci = best_move.toUci(&ucibuf);
                try stdout.print("bestmove {s}\n", .{uci});
                try stdout.flush();
            },
        }
    }
}

fn readFromUciLine(comptime T: type, it: *std.mem.TokenIterator(u8, .scalar)) ?T {
    const next = it.next() orelse return null;
    return std.fmt.parseInt(u8, next, 10) catch null;
}

fn applyUciMove(board: Board, move: []const u8) ?Board {
    var backing_buf: [512]movegen.Move = undefined;
    var list = std.ArrayList(movegen.Move).initBuffer(&backing_buf);

    const from_file = move[0] - 'a';
    const from_rank = move[1] - '1';
    const to_file = move[2] - 'a';
    const to_rank = move[3] - '1';
    const from = Position.fromFileRank(@intCast(from_file), @intCast(from_rank));
    const to = Position.fromFileRank(@intCast(to_file), @intCast(to_rank));

    const maybe_promo_byte = if (move.len == 5) move[4] else null;

    const maybe_promo: ?Piece = if (maybe_promo_byte) |promo_byte|
        switch (promo_byte) {
            'q' => Piece.queen,
            'r' => Piece.rook,
            'b' => Piece.bishop,
            'n' => Piece.knight,
            else => null,
        }
    else
        null;

    movegen.movegen(&board, &list);

    for (list.items) |candidate| {
        if (candidate.from == from and candidate.to == to) {
            if (maybe_promo) |promo| {
                if (!candidate.flags.isPromotion() or candidate.flags.promoPiece() != promo) {
                    continue;
                }
            } else if (candidate.flags.isPromotion()) {
                continue;
            }

            if (board.makeMove(candidate)) |next_board|
                return next_board;
        }
    }

    return null;
}
