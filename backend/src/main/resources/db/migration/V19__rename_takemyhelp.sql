-- Rename the product in seeded shop copy (HerCare is now TakeMyHelp). Only touches the untouched seed text.
UPDATE shop_items SET about = 'Soft cotton in TakeMyHelp lavender.'
 WHERE id = 'tunic' AND about = 'Soft cotton in HerCare lavender.';
