//! By convention, root.zig is the root source file when making a library.
const std = @import("std");
const zigimg = @import("zigimg");
const ZigImage = zigimg.Image;


// BEGIN OF ZAF DEFINITIONS *********************
pub const MAGIC = "ZAF1";
pub const VERSION = 1;


pub const ZifError = error {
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

pub const ZafHeader =  struct {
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
    try writer.interface.writeAll(MAGIC);
    try writer.interface.writeByte(VERSION);
    try writer.interface.writeByte(@intFromEnum(image.pixel_format));
    try writer.interface.writeByte(@intFromEnum(Compression.none));
    try writer.interface.writeByte(0); // Reserved byte for future use

    // Write the data info
    try writer.interface.writeInt(u32, image.width);
    try writer.interface.writeInt(u32, image.height);

    try writer.interface.writeAll(image.data);
}
// END OF ZAF ENCODING *********************

// BEGIN OF ZAF DECODING *********************
const DecodeImage = struct{ 
    header: ZafHeader, 
    image: ZafImage
};

pub fn decode(reader: anytype, allocator: std.mem.Allocator) !ZafImage {
    // Verify the magic number
    var magic: [4]u8 = undefined;
    try reader.interface.readAlloc(allocator, &magic.len);
    if (!std.mem.eql(u8, magic, MAGIC)) {
        return error.InvalidMagic;
    }

    // Verify the version
    const version: u8 = try reader.interface.readByte();
    if (version != VERSION) {
        return error.UnsupportedVersion;
    }

    // Read the width and height
    // const width: u32 = try reader.interface.readAlloc(allocator, 4)[0];
    // const height: u32 = try reader.interface.readAlloc(allocator, 4)[0];
    // const pixel_type: PixelFormat = @enumFromInt(try reader.interface.readAlloc(allocator, 1)[0]);
    // const compression: Compression = @enumFromInt(try reader.interface.readAlloc(allocator, 1)[0]);

    const width: u32 = try reader.interface.readInt(u32);
    const height: u32 = try reader.interface.readInt(u32);
    const pixel_type: PixelFormat = @enumFromInt(try reader.interface.readByte());
    const compression: Compression = @enumFromInt(try reader.interface.readByte());

    if (compression != .none) {
        return error.UnsupportedCompression;
    }


    const channels = @intFromEnum(pixel_type);
    const pixel_count = @as(usize, width) * @as(usize, height) * channels;
    const pixels = try allocator.alloc(u8, pixel_count); 

    try reader.interface.readAlloc(allocator, pixels.len);
    errdefer allocator.free(pixels);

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
    var buffer: [zigimg.io.DEFAULT_BUFFER_SIZE]u8 = undefined;
    var img = try ZigImage.fromFilePath(allocator, file_path, buffer[0..]);
    defer img.deinit();

}
