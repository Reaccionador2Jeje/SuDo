const std = @import("std");
pub const Hash = [32]u8;
pub const unit: u64 = 100_000_000;
pub const cap: u64 = 21_000_000 * unit;
pub const reward: u64 = 50 * unit;
pub const Block = struct {
    height: u64,
    previous: Hash,
    payload: Hash,
    nonce: u64 = 0,
    pub fn hash(self: Block) Hash {
        var bytes: [80]u8 = undefined;
        std.mem.writeInt(u64, bytes[0..8], self.height, .little);
        @memcpy(bytes[8..40], &self.previous);
        @memcpy(bytes[40..72], &self.payload);
        std.mem.writeInt(u64, bytes[72..80], self.nonce, .little);
        var out: Hash = undefined;
        std.crypto.hash.sha2.Sha256.hash(&bytes, &out, .{});
        return out;
    }
    pub fn valid(self: Block) bool {
        const h = self.hash();
        return h[0] == 0 and h[1] == 0;
    }
    pub fn mine(self: *Block, limit: u64) bool {
        var i: u64 = 0;
        while (i < limit) : (i += 1) {
            if (self.valid()) return true;
            if (self.nonce == std.math.maxInt(u64)) return false;
            self.nonce += 1;
        }
        return false;
    }
};
pub fn genesis() Block {
    return .{ .height = 0, .previous = @splat(0), .payload = @splat(0) };
}
pub fn follows(parent: Block, child: Block) bool {
    if (parent.height == std.math.maxInt(u64)) return false;
    return child.height == parent.height + 1 and std.mem.eql(u8, &child.previous, &parent.hash()) and child.valid();
}
test "mine and validate successor" {
    const g = genesis();
    var b = Block{ .height = 1, .previous = g.hash(), .payload = @splat(1) };
    try std.testing.expect(b.mine(2_000_000));
    try std.testing.expect(follows(g, b));
    b.previous[0] ^= 1;
    try std.testing.expect(!follows(g, b));
}
test "monetary constants" {
    try std.testing.expectEqual(@as(u64, 2_100_000_000_000_000), cap);
}
