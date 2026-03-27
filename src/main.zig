const std = @import("std");
const zaf = @import("zaf");

fn ShowUsage() void {
    std.debug.print(
        "Usage: \n" ++
            "Commands:\n" ++
            "  zaf help                 Show this help message\n" ++
            "  zaf info <input.zaf>     Display information about a ZAF image\n" ++
            "  zaf png2zaf <input.png>  Convert a PNG image to ZAF format\n",
        .{},
    );
}

fn ShowImageInfo(path: []const u8) !void {
    const file = try std.fs.cwd().openFile(path, .{});
    defer file.close();

    var buffer: [4096]u8 = undefined;
    const reader = file.reader(&buffer);
    const allocator = std.heap.smp_allocator;
    var decoded = try zaf.decode(reader, allocator);
    defer decoded.deinit();

    std.debug.print(
        "Image Information:\n" ++
            "  Dimensions: {d}x{d}\n" ++
            "  Pixel Format: {s}\n" ++
            "  Data Size: {d} bytes\n",
        .{ decoded.width, decoded.height, @tagName(decoded.pixel_format), decoded.data.len },
    );
}

pub fn main() !void {
    var args = try std.process.argsWithAllocator(std.heap.smp_allocator);
    defer args.deinit();
    _ = args.next();

    const cmd = args.next() orelse {
        ShowUsage();
        return;
    };

    if (std.mem.eql(u8, cmd, "help")) {
        ShowUsage();
        return;
    }

    if (std.mem.eql(u8, cmd, "info")) {
        const path = args.next() orelse {
            std.debug.print("Error: Missing input file path\n", .{});
            ShowUsage();
            return;
        };
        try ShowImageInfo(path);
        return;
    }

    if (std.mem.eql(u8, cmd, "png2zaf")) {
        const path = args.next() orelse {
            std.debug.print("Error: Missing input file path\n", .{});
            ShowUsage();
            return;
        };
        try zaf.png_to_zaf(path);
        return;
    }

    std.debug.print("Error: Unknown command '{s}'\n", .{cmd});
    ShowUsage();
}

test "invalid magic" {
    const bad = "NOPE";
    var stream = std.io.fixedBufferStream(bad);

    try std.testing.expectError(zaf.ZifError.InvalidMagic, zaf.decode(stream.reader(), std.testing.allocator));
}
