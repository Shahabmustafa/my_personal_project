-- RET-000003 (Peshawar 1, Counter 1, invoice ke bina): article discount 20%
-- (Rs. 1200) refund mein minus nahi hua tha — 6000 refund hua, sale 4800 thi.
-- PRODUCTION mein 2027-01-02 ko apply ho chuka. Payment UPDATE par trigger
-- cash counter (return_sale / total_amount) khud theek kar deta hai.
BEGIN;
UPDATE sale_return_items SET discount_pct=20, discount=1200, total_price=4800
 WHERE id='b145628b-f32c-49e2-9971-1d9011393e1c';
UPDATE sale_return_payments SET amount=4800
 WHERE id='589b4a21-30cf-4f1b-b0e4-2b86486ab012';
UPDATE sale_returns SET total_discount=1200, total_amount=4800
 WHERE id='6f3a4e4c-59f1-4583-850b-04c23b640dc9';
COMMIT;
