const std = @import("std");
const zaf = @import("zaf");
const clap = @import("clap");

fn ShowUsage() void {
    std.debug.print(
        "Usage: zig build run -- [command]\n" ++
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
    const f_reader: std.fs.File.Reader = file.reader(&buffer);
    const reader = &f_reader.interface;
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
    // Initialize a general-purpose allocator for the entire program
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    // Obetain command-line arguments
    var args = try std.process.argsWithAllocator(allocator);
    defer args.deinit();

    if ( !args.skip() ) {
        std.debug.print("Argument list is empty. No command provided.\n", .{});
        ShowUsage();
        return;
    }

    // Skip the first argument which is the program name and get the current command
    const command = args.next() orelse {
        ShowUsage();
        return;
    };

    if (std.mem.eql(u8, command, "zaf")) {
        while (args.next()) |arg| {
            const subCommand: []const u8 = arg;

            if (std.mem.eql(u8, subCommand, "help")) {
                ShowUsage();
            } else if (std.mem.eql(u8, subCommand, "info")) {
                const input_path = args.next() orelse {
                    std.debug.print("Error: Missing input file path\n", .{});
                    return;
                };
                
                try ShowImageInfo(input_path);
            } else if (std.mem.eql(u8, subCommand, "png2zaf")) {
                const input_path = args.next() orelse {
                    std.debug.print("Error: Missing input file path\n", .{});
                    return;
                };
                
                // std.debug.print("Implemention is in progress...\n", .{});
                std.debug.print("Converting {s} to ZAF format...\n", .{input_path});
                try zaf.png_to_zaf(input_path);
            } else {
                std.debug.print("Error: Unknown subcommand '{s}'\n", .{subCommand});
                ShowUsage();
            }
        }
    }
    else {
        std.debug.print("Error: Unknown command '{s}'\n", .{command});
        ShowUsage();
    }
    
}

test "invalid magic" {
    const bad = "NOPE";
    var stream = std.io.fixedBufferStream(bad);

    try std.testing.expectError(zaf.ZifError.InvalidMagic, zaf.decode(stream.reader(), std.testing.allocator));
}
