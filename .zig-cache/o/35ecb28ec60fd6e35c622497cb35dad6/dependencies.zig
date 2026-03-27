pub const packages = struct {
    pub const @"zigimg-0.1.0-8_eo2qWHFwA-S24SH7x7NplPii0EbIQiUfDrimgA6rzN" = struct {
        pub const build_root = "C:\\Users\\user\\AppData\\Local\\zig\\p\\zigimg-0.1.0-8_eo2qWHFwA-S24SH7x7NplPii0EbIQiUfDrimgA6rzN";
        pub const build_zig = @import("zigimg-0.1.0-8_eo2qWHFwA-S24SH7x7NplPii0EbIQiUfDrimgA6rzN");
        pub const deps: []const struct { []const u8, []const u8 } = &.{
        };
    };
    pub const @"zignal-0.9.1-OrZ3s_DkJQB57FETICFzcUo7ox9P9IW2be7HsNHvWhi6" = struct {
        pub const build_root = "C:\\Users\\user\\AppData\\Local\\zig\\p\\zignal-0.9.1-OrZ3s_DkJQB57FETICFzcUo7ox9P9IW2be7HsNHvWhi6";
        pub const build_zig = @import("zignal-0.9.1-OrZ3s_DkJQB57FETICFzcUo7ox9P9IW2be7HsNHvWhi6");
        pub const deps: []const struct { []const u8, []const u8 } = &.{
        };
    };
};

pub const root_deps: []const struct { []const u8, []const u8 } = &.{
    .{ "zignal", "zignal-0.9.1-OrZ3s_DkJQB57FETICFzcUo7ox9P9IW2be7HsNHvWhi6" },
    .{ "zigimg", "zigimg-0.1.0-8_eo2qWHFwA-S24SH7x7NplPii0EbIQiUfDrimgA6rzN" },
};
