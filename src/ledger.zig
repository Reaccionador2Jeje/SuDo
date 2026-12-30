const std = @import("std");
const core = @import("core.zig");
const Ed = std.crypto.sign.Ed25519;
pub const Address = [32]u8;
pub const Account = struct { balance: u64 = 0, nonce: u64 = 0 };
pub const Transaction = struct {
    sender: [32]u8,
    recipient: Address,
    amount: u64,
    nonce: u64,
    signature: [64]u8,
    pub fn message(self: Transaction) [88]u8 {
        var out: [88]u8 = undefined;
        @memcpy(out[0..8], "SUDOtest");
        @memcpy(out[8..40], &self.sender);
        @memcpy(out[40..72], &self.recipient);
        std.mem.writeInt(u64, out[72..80], self.amount, .little);
        std.mem.writeInt(u64, out[80..88], self.nonce, .little);
        return out;
    }
    pub fn address(self: Transaction) Address {
        var out: Address = undefined;
        std.crypto.hash.sha2.Sha256.hash(&self.sender, &out, .{});
        return out;
    }
    pub fn verify(self: Transaction) !void {
        const pk = try Ed.PublicKey.fromBytes(self.sender);
        try Ed.Signature.fromBytes(self.signature).verify(&self.message(), pk);
    }
};
pub const Ledger = struct {
    accounts: std.AutoHashMap(Address, Account),
    issued: u64 = 0,
    pub fn init(a: std.mem.Allocator) Ledger {
        return .{ .accounts = std.AutoHashMap(Address, Account).init(a) };
    }
    pub fn deinit(self: *Ledger) void { self.accounts.deinit(); }
    pub fn balance(self: *const Ledger, address: Address) u64 {
        return (self.accounts.get(address) orelse Account{}).balance;
    }
    // Local test fixture only. Not a network-authorized mining reward.
    pub fn creditTest(self: *Ledger, address: Address, amount: u64) !void {
        if (amount > core.cap - self.issued) return error.SupplyLimit;
        const a = try self.accounts.getOrPut(address);
        if (!a.found_existing) a.value_ptr.* = .{};
        a.value_ptr.balance += amount;
        self.issued += amount;
    }
    pub fn apply(self: *Ledger, tx: Transaction) !void {
        try tx.verify();
        const sender = tx.address();
        if (tx.amount == 0 or std.mem.eql(u8, &sender, &tx.recipient)) return error.InvalidTransfer;
        const old = self.accounts.get(sender) orelse return error.InsufficientFunds;
        if (old.nonce != tx.nonce or old.nonce == std.math.maxInt(u64)) return error.InvalidNonce;
        if (old.balance < tx.amount) return error.InsufficientFunds;
        const dest = try self.accounts.getOrPut(tx.recipient);
        if (!dest.found_existing) dest.value_ptr.* = .{};
        dest.value_ptr.balance += tx.amount;
        const source = self.accounts.getPtr(sender).?;
        source.balance -= tx.amount;
        source.nonce += 1;
    }
};
test "signed transfer and replay rejection" {
    const w = try @import("wallet.zig").Wallet.fromSeed(@splat(42));
    var ledger = Ledger.init(std.testing.allocator);
    defer ledger.deinit();
    try ledger.creditTest(w.address(), 100);
    var tx = Transaction{ .sender = w.keys.public_key.toBytes(), .recipient = @splat(7), .amount = 30, .nonce = 0, .signature = @splat(0) };
    tx.signature = (try w.sign(&tx.message())).toBytes();
    try ledger.apply(tx);
    try std.testing.expectEqual(@as(u64, 70), ledger.balance(w.address()));
    try ledger.apply(tx) catch |err| { try std.testing.expectEqual(error.InvalidNonce, err); return; };
    return error.ReplayAccepted;
}
