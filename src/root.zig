//! By convention, root.zig is the root source file when making a library.
const std = @import("std");
const zigimg = @import("zigimg");
const ZigImage = zigimg.Image;

// BEGIN OF ZAF DEFINITIONS *********************
pub const MAGIC: []const u8 = "ZAF1";
pub const VERSION = 1;

pub const ZifError = error{
    InvalidMagic,
    UnsupportedVersion,
    UnsupportedPixelFormat,
    UnsupportedCompression,
    InvalidDimensions,
    SizeOverflow,
    CorruptData,
    UnexpectedEof,
};

pub const PixelFormat = enum(u8) {
    rgba32 = 0,
};

pub const Compression = enum(u8) {
    none = 0,
    rle = 1,
};

pub const ZafHeader = struct {
    magic: [4]u8,
    version: u8,
    width: u32,
    height: u32,
    pixel_format: PixelFormat,
    compression: Compression,
};

pub const ZafImage = struct {
    width: u32,
    height: u32,
    pixel_format: PixelFormat,
    data: []u8,
    allocator: std.mem.Allocator,

    pub fn deinit(self: *ZafImage) void {
        self.allocator.free(self.data);
    }

    pub fn expectedDataLen(width: u32, height: u32, pixel_format: PixelFormat) !usize {
        const pixel_size: usize = switch (pixel_format) {
            .rgba32 => 4,
        };

        const pixels = try std.math.mul(usize, width, height);
        return try std.math.mul(usize, pixels, pixel_size);
    }
};
// END OF ZAF DEFINITIONS *********************

fn readExactCompat(reader: anytype, buf: []u8) !void {
    const ReaderT = @TypeOf(reader);
    const t_info = @typeInfo(ReaderT);

    if (comptime t_info == .pointer
        and @typeInfo(t_info.pointer.child) == .@"struct"
        and @hasField(t_info.pointer.child, "interface")) {
        var r = &reader.interface;
        try r.readSliceAll(buf);
    } else if (comptime hasInterfaceField(ReaderT)) {
        try reader.interface.readSliceAll(buf);
    } else {
        try reader.readNoEof(buf);
    }   
}

fn readByteCompat(reader: anytype) !u8 {
    const ReaderT = @TypeOf(reader);
    const t_info = @typeInfo(ReaderT);

    if (comptime t_info == .pointer
        and @typeInfo(t_info.pointer.child) == .@"struct"
        and @hasField(t_info.pointer.child, "interface")) {
        var r = &reader.interface;
        return try r.takeByte();
    } else if (comptime hasInterfaceField(ReaderT)) {
        var r = &reader.interface;
        return try r.takeByte();
    }
    return try reader.readByte();
}

fn readIntLeCompat(reader: anytype, comptime T: type) !T {
    const ReaderT = @TypeOf(reader);
    const t_info = @typeInfo(ReaderT);

    if (comptime t_info == .pointer
        and @typeInfo(t_info.pointer.child) == .@"struct"
        and @hasField(t_info.pointer.child, "interface")) {
        var r = &reader.interface;
        return try r.takeByte();
    } else if (comptime hasInterfaceField(ReaderT)) {
        var r = &reader.interface;
        return try r.takeInt(T, .little);
    }
    return try reader.readInt(T, .little);
}

fn writeAllCompat(writer: anytype, bytes: []const u8) !void {
    const WriterT = @TypeOf(writer);
    const t_info = @typeInfo(WriterT);

    if (comptime t_info == .pointer
        and @typeInfo(t_info.pointer.child) == .@"struct"
        and @hasField(t_info.pointer.child, "interface")) {
        var w = writer.*;
        return try w.interface.writeAll(bytes);
    } else if (comptime hasInterfaceField(WriterT)) {
        var w = writer;
        try w.interface.writeAll(bytes);
    } else {
        try writer.writeAll(bytes);
    }
}

fn writeByteCompat(writer: anytype, b: u8) !void {
    const WriterT = @TypeOf(writer);
    const t_info = @typeInfo(WriterT);

    if (comptime t_info == .pointer
        and @typeInfo(t_info.pointer.child) == .@"struct"
        and @hasField(t_info.pointer.child, "interface")) {
        var w = writer.*;
        return try w.interface.writeByte(b);
    } else if (comptime hasInterfaceField(WriterT)) {
        var w = writer;
        try w.interface.writeByte(b);
    } else {
        try writer.writeByte(b);
    }
}

fn writeIntLeCompat(writer: anytype, comptime T: type, value: T) !void {
    const WriterT = @TypeOf(writer);
    const t_info = @typeInfo(WriterT);

    if (comptime t_info == .pointer
        and @typeInfo(t_info.pointer.child) == .@"struct"
        and @hasField(t_info.pointer.child, "interface")) {
        var w = writer.*;
        return try w.interface.writeInt(T, value, .little);
    } else if (comptime hasInterfaceField(WriterT)) {
        var w = writer;
        try w.interface.writeInt(T, value, .little);
    } else {
        try writer.writeInt(T, value, .little);
    }
}

fn hasInterfaceField(comptime T: type) bool {
    return switch (@typeInfo(T)) {
        .@"struct" => @hasField(T, "interface"),
        .pointer => |p| switch (@typeInfo(p.child)) {
            .@"struct" => @hasField(p.child, "interface"),
            else => false,
        },
        else => false,
    };
}

// BEGIN OF ZAF ENCODING *********************
pub fn encode(writer: anytype, image: ZafImage) !void {
    if (image.width == 0 or image.height == 0) {
        return error.InvalidDimensions;
    }

    if (image.pixel_format != .rgba32) {
        return error.UnsupportedPixelFormat;
    }

    const expected_len = try ZafImage.expectedDataLen(image.width, image.height, image.pixel_format);
    if (image.data.len != expected_len) {
        return error.CorruptData;
    }

    // 1. Write the header
    const allocator = std.heap.page_allocator;
    const magic = try allocator.dupe(u8, MAGIC);
    defer allocator.free(magic);
    try writeAllCompat(writer, magic);
    try writeByteCompat(writer, VERSION);
    try writeByteCompat(writer, @intFromEnum(image.pixel_format));
    try writeByteCompat(writer, @intFromEnum(Compression.none));
    try writeByteCompat(writer, 0); // Reserved byte for future use

    // Write the data info
    try writeIntLeCompat(writer, u32, image.width);
    try writeIntLeCompat(writer, u32, image.height);

    try writeAllCompat(writer, image.data);
}
// END OF ZAF ENCODING *********************

// BEGIN OF ZAF DECODING *********************
const DecodeImage = struct { header: ZafHeader, image: ZafImage };

pub fn decode(reader: anytype, allocator: std.mem.Allocator) !ZafImage {
    // Verify the magic number
    var magic: [4]u8 = undefined;
    
    // Read the magic number and handle potential EOF or other read errors
    readExactCompat(reader, &magic) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    };
    std.debug.print("magic: \"{s}\"\n", .{magic});
    std.debug.print("MAGIC: \"{s}\"\n", .{MAGIC});

    if (!std.mem.eql(u8, &magic, MAGIC)) {
        return error.InvalidMagic;
    }

    // Verify the version
    const version: u8 = readByteCompat(reader) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    };
    if (version != VERSION) {
        return error.UnsupportedVersion;
    }

    const pixel_type_raw = readByteCompat(reader) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    };
    const pixel_type: PixelFormat = switch (pixel_type_raw) {
        @intFromEnum(PixelFormat.rgba32) => .rgba32,
        else => return error.UnsupportedPixelFormat,
    };

    const compression_raw = readByteCompat(reader) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    };
    const compression: Compression = switch (compression_raw) {
        @intFromEnum(Compression.none) => .none,
        @intFromEnum(Compression.rle) => .rle,
        else => return error.UnsupportedCompression,
    };

    _ = readByteCompat(reader) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    }; // reserved

    const width: u32 = readIntLeCompat(reader, u32) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    };
    const height: u32 = readIntLeCompat(reader, u32) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    };

    if (width == 0 or height == 0) {
        return error.InvalidDimensions;
    }

    if (compression != .none) {
        return error.UnsupportedCompression;
    }

    const pixel_count = try ZafImage.expectedDataLen(width, height, pixel_type);
    const pixels = try allocator.alloc(u8, pixel_count);
    errdefer allocator.free(pixels);

    readExactCompat(reader, pixels) catch |err| switch (err) {
        error.EndOfStream => return error.UnexpectedEof,
        else => return err,
    };

    // const header = ZafHeader{
    //     .magic = MAGIC,
    //     .version = .{ .major = VERSION },
    //     .width = width,
    //     .height = height,
    //     .pixel_format = pixel_type,
    //     .compression = compression,
    // };

    // const image = ZafImage{
    //     .width = width,
    //     .height = height,
    //     .pixel_format = pixel_type,
    //     .data = pixels,
    //     .allocator = allocator,
    // };

    // return DecodeImage{
    //     .header = header,
    //     .image = image,
    // };

    return ZafImage{
        .width = width,
        .height = height,
        .pixel_format = pixel_type,
        .data = pixels,
        .allocator = allocator,
    };
}
// END OF ZAF DECODING ***********************

pub fn png_to_zaf(file_path: []const u8) !void {
    const allocator = std.heap.smp_allocator;
    var read_buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var img = try ZigImage.fromFilePath(allocator, file_path, read_buffer[0..]);
    defer img.deinit(allocator);

    if (img.pixelFormat() != .rgba32) {
        try img.convert(allocator, .rgba32);
    }

    if (img.width > std.math.maxInt(u32) or img.height > std.math.maxInt(u32)) {
        return error.SizeOverflow;
    }

    const ext = std.fs.path.extension(file_path);
    const output_stem = file_path[0 .. file_path.len - ext.len];
    const out_path = try std.fmt.allocPrint(allocator, "{s}.zaf", .{output_stem});
    defer allocator.free(out_path);

    const out_data = try allocator.dupe(u8, img.rawBytes());
    var out_image = ZafImage{
        .width = @intCast(img.width),
        .height = @intCast(img.height),
        .pixel_format = .rgba32,
        .data = out_data,
        .allocator = allocator,
    };
    defer out_image.deinit();

    const out_file = try std.fs.cwd().createFile(out_path, .{ .truncate = true });
    defer out_file.close();

    var write_buffer: [4096]u8 = undefined;
    var writer = out_file.writer(&write_buffer);
    try encode(&writer, out_image);
    try writer.interface.flush();

    std.debug.print("Wrote {s}\n", .{out_path});
}

test "roundtrip rgba32 2x2" {
    const allocator = std.testing.allocator;
    const input_bytes = [_]u8{
        255, 0,   0,   255,
        0,   255, 0,   255,
        0,   0,   255, 255,
        255, 255, 255, 255,
    };

    const owned = try allocator.dupe(u8, &input_bytes);
    var image = ZafImage{
        .width = 2,
        .height = 2,
        .pixel_format = .rgba32,
        .data = owned,
        .allocator = allocator,
    };
    defer image.deinit();

    var out = std.ArrayList(u8).empty;
    defer out.deinit(allocator);

    var writer = out.writer(allocator);
    try encode(&writer, image);

    var fbs = std.io.fixedBufferStream(out.items);
    var decoded = try decode(fbs.reader(), allocator);
    defer decoded.deinit();

    try std.testing.expectEqual(@as(u32, 2), decoded.width);
    try std.testing.expectEqual(@as(u32, 2), decoded.height);
    try std.testing.expectEqual(PixelFormat.rgba32, decoded.pixel_format);
    try std.testing.expectEqualSlices(u8, &input_bytes, decoded.data);
}


test "invalid magic" {
    const bad = "NOPE";
    var stream = std.io.fixedBufferStream(bad);
    try std.testing.expectError(ZifError.InvalidMagic, decode(stream.reader(), std.testing.allocator));
}

test "empty magic" {
    const empty = "";
    var stream = std.io.fixedBufferStream(empty);

    try std.testing.expectError(ZifError.InvalidMagic, decode(stream.reader(), std.testing.allocator));
}

test "valid magic" {
    const valid = "ZAF1";
    var stream = std.io.fixedBufferStream(valid);
    try std.testing.expectError(ZifError.UnexpectedEof, decode(stream.reader(), std.testing.allocator));
}