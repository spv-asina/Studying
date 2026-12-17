const std = @import("std");

const Entry = struct {
    name: []const u8,
    data: []const u8,
};

fn allZero(bytes: []const u8) bool {
    for (bytes) |value| {
        if (value != 0) return false;
    }
    return true;
}

fn parseOctal(field: []const u8) !u64 {
    const digits = std.mem.trim(u8, field, " \x00");
    var value: u64 = 0;
    for (digits) |digit| {
        if (digit < '0' or digit > '7') return error.InvalidOctal;
        const next: u64 = digit - '0';
        if (value > (std.math.maxInt(u64) - next) / 8) return error.NumberTooLarge;
        value = value * 8 + next;
    }
    return value;
}

fn validName(name: []const u8) bool {
    if (name.len == 0 or name.len > 15) return false;
    if (std.mem.eql(u8, name, ".") or std.mem.eql(u8, name, "..")) return false;
    for (name) |value| {
        const allowed = (value >= 'a' and value <= 'z') or
            (value >= 'A' and value <= 'Z') or
            (value >= '0' and value <= '9') or
            value == '.' or value == '-' or value == '_';
        if (!allowed) return false;
    }
    return true;
}

fn readUstar(allocator: std.mem.Allocator, data: []const u8) !std.ArrayList(Entry) {
    if (data.len % 512 != 0) return error.TruncatedArchive;
    var entries = std.ArrayList(Entry).init(allocator);
    errdefer entries.deinit();
    var names = std.StringHashMap(void).init(allocator);
    defer names.deinit();
    var offset: usize = 0;
    while (offset + 512 <= data.len) {
        const header = data[offset .. offset + 512];
        if (allZero(header)) {
            if (data.len - offset < 1024) return error.MissingTerminator;
            if (!allZero(data[offset..])) return error.DataAfterTerminator;
            return entries;
        }
        if (!std.mem.eql(u8, header[257..263], "ustar\x00") or
            !std.mem.eql(u8, header[263..265], "00")) return error.NotUstar;
        const expected_checksum = try parseOctal(header[148..156]);
        var checksum: u64 = 0;
        for (header, 0..) |value, index| {
            checksum += if (index >= 148 and index < 156) 32 else value;
        }
        if (checksum != expected_checksum) return error.InvalidChecksum;
        if (header[156] != '0' and header[156] != 0) return error.UnsupportedEntry;
        if (!allZero(header[345..500])) return error.InvalidName;
        const name_end = std.mem.indexOfScalar(u8, header[0..100], 0) orelse 100;
        const name = header[0..name_end];
        if (!validName(name)) return error.InvalidName;
        const seen = try names.getOrPut(name);
        if (seen.found_existing) return error.DuplicateName;
        const size_value = try parseOctal(header[124..136]);
        const size = std.math.cast(usize, size_value) orelse return error.NumberTooLarge;
        const payload = offset + 512;
        if (size > data.len - payload) return error.TruncatedArchive;
        const padding = (512 - size % 512) % 512;
        if (padding > data.len - payload - size) return error.TruncatedArchive;
        try entries.append(.{ .name = name, .data = data[payload .. payload + size] });
        offset = payload + size + padding;
    }
    return error.MissingTerminator;
}

fn writeField(target: []u8, value: []const u8) !void {
    if (value.len > target.len) return error.NumberTooLarge;
    @memset(target, ' ');
    @memcpy(target[0..value.len], value);
}

fn writeAr(path: []const u8, entries: []const Entry) !void {
    const file = try std.fs.cwd().createFile(path, .{});
    defer file.close();
    const writer = file.writer();
    try writer.writeAll("!<arch>\n");
    for (entries) |entry| {
        var header: [60]u8 = undefined;
        @memset(&header, ' ');
        @memcpy(header[0..entry.name.len], entry.name);
        header[entry.name.len] = '/';
        try writeField(header[16..28], "0");
        try writeField(header[28..34], "0");
        try writeField(header[34..40], "0");
        try writeField(header[40..48], "644");
        var size_buffer: [20]u8 = undefined;
        const size_text = try std.fmt.bufPrint(&size_buffer, "{d}", .{entry.data.len});
        try writeField(header[48..58], size_text);
        header[58] = '`';
        header[59] = '\n';
        try writer.writeAll(&header);
        try writer.writeAll(entry.data);
        if (entry.data.len % 2 == 1) try writer.writeByte('\n');
    }
}

fn errorText(err: anyerror) []const u8 {
    return switch (err) {
        error.NotUstar => "Ожидается несжатый архив POSIX USTAR",
        error.TruncatedArchive => "Архив обрезан или его размер не кратен 512",
        error.MissingTerminator => "Не найдены два завершающих нулевых блока",
        error.DataAfterTerminator => "После начала завершения архива есть ненулевые данные",
        error.InvalidChecksum => "Контрольная сумма заголовка USTAR не совпала",
        error.InvalidOctal => "Некорректное восьмеричное поле USTAR",
        error.NumberTooLarge => "Число не помещается в поддерживаемый формат",
        error.UnsupportedEntry => "Поддерживаются только обычные файлы",
        error.InvalidName => "Нужно имя в корне из 1–15 латинских букв, цифр, точек, дефисов или подчёркиваний",
        error.DuplicateName => "Имя файла в архиве повторяется",
        error.SameFile => "Входной и выходной файлы должны различаться",
        error.FileTooBig => "Учебная программа принимает архивы до 64 МиБ",
        else => @errorName(err),
    };
}

fn convert(allocator: std.mem.Allocator, input: []const u8, output: []const u8) !void {
    const input_path = try std.fs.cwd().realpathAlloc(allocator, input);
    defer allocator.free(input_path);
    const output_path = std.fs.cwd().realpathAlloc(allocator, output) catch null;
    defer if (output_path) |path| allocator.free(path);
    if (output_path) |path| {
        if (std.mem.eql(u8, input_path, path)) return error.SameFile;
    }
    const data = try std.fs.cwd().readFileAlloc(allocator, input, 64 * 1024 * 1024);
    defer allocator.free(data);
    var entries = try readUstar(allocator, data);
    defer entries.deinit();
    try writeAr(output, entries.items);
    const writer = std.io.getStdOut().writer();
    try writer.print("Файлов: {d}\n", .{entries.items.len});
    for (entries.items) |entry| {
        try writer.print("  {s}: {d} байт\n", .{ entry.name, entry.data.len });
    }
    try writer.print("Порядок и содержимое сохранены; права 0644, время/UID/GID 0\nСохранено: {s}\n", .{output});
}

pub fn main() void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();
    const args = std.process.argsAlloc(allocator) catch {
        std.process.exit(1);
    };
    defer std.process.argsFree(allocator, args);
    if (args.len != 3) {
        std.io.getStdErr().writer().writeAll("Запуск: zig run main.zig -- input.tar output.ar\n") catch {};
        std.process.exit(2);
    }
    convert(allocator, args[1], args[2]) catch |err| {
        std.io.getStdErr().writer().print("Ошибка: {s}\n", .{errorText(err)}) catch {};
        std.process.exit(1);
    };
}
