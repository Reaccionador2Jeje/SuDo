const std = @import("std");
const Ed = std.crypto.sign.Ed25519;
pub const Wallet = struct {
    keys: Ed.KeyPair,
    pub fn fromSeed(seed: [32]u8) !Wallet {
        return .{ .keys = try Ed.KeyPair.generateDeterministic(seed) };
    }
    pub fn address(self: Wallet) [32]u8 {
        var result: [32]u8 = undefined;
        std.crypto.hash.sha2.Sha256.hash(&self.keys.public_key.toBytes(), &result, .{});
        return result;
    }
    pub fn sign(self: Wallet, message: []const u8) !Ed.Signature {
        return self.keys.sign(message, null);
    }
};
test "wallet signs and rejects modified message" {
    const w = try Wallet.fromSeed(@splat(42));
    const sig = try w.sign("testnet");
    try sig.verify("testnet", w.keys.public_key);
    try std.testing.expectError(error.SignatureVerificationFailed, sig.verify("modified", w.keys.public_key));
}
