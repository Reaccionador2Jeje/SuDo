const std = @import("std");
const core = @import("core.zig");
pub fn main() !void {
    const args = try std.process.argsAlloc(std.heap.page_allocator);
    defer std.process.argsFree(std.heap.page_allocator, args);
    const out = std.io.getStdOut().writer();
    if (args.len == 2 and std.mem.eql(u8, args[1], "mine-demo")) {
        const g = core.genesis();
        var b = core.Block{ .height = 1, .previous = g.hash(), .payload = @splat(0) };
        if (!b.mine(10_000_000)) return error.MiningLimit;
        try out.print("Testnet demo block {d}, nonce {d}, hash {s}\n", .{b.height,b.nonce,std.fmt.fmtSliceHexLower(&b.hash())});
    } else {
        try out.writeAll("SuDo 0.1.0-dev | experimental testnet\nUsage: sudochain mine-demo\nNo monetary value.\n");
    }
}
