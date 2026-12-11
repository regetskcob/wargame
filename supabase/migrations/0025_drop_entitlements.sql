-- Purchases count per platform now: the store of the platform is the proof
-- and the device remembers what it bought (docs/purchases.md). The edge
-- function verify-purchase is gone, nothing writes or reads entitlements
-- any more, and the account keeps no record of purchases.

drop table if exists public.entitlements;
