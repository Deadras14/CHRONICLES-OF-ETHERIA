-- 0035: Idempotently equip cosmetic_devil_wings for verified GAME_MASTER / DEVELOPER characters who own it
INSERT INTO equipped_cosmetics (character_id, slot, product_id)
SELECT c.id, 'wings', 'cosmetic_devil_wings'
FROM characters c
JOIN accounts a ON a.id = c.account_id
JOIN cosmetic_ownership co ON co.account_id = a.id AND co.product_id = 'cosmetic_devil_wings'
WHERE LOWER(a.role) IN ('game_master', 'developer')
  AND c.deleted_at IS NULL
ON CONFLICT (character_id, slot) DO NOTHING;
