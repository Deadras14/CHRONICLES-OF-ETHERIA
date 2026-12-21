-- 0034: Expand character_equipment slot_name constraint to all 12 slots (adding belt & cape)
-- and idempotently populate equipped Legendary (+10) loadout for verified GAME_MASTER / DEVELOPER characters only.

ALTER TABLE character_equipment DROP CONSTRAINT IF EXISTS character_equipment_slot_name_check;
ALTER TABLE character_equipment ADD CONSTRAINT character_equipment_slot_name_check CHECK (slot_name IN (
    'main_hand', 'off_hand', 'head', 'chest', 'legs',
    'hands', 'feet', 'belt', 'cape', 'necklace', 'ring_1', 'ring_2'
));

-- Idempotently ensure verified GAME_MASTER / DEVELOPER characters have their 12-slot Legendary (+10) equipment equipped
INSERT INTO character_equipment (character_id, slot_name, item_id, metadata)
SELECT c.id, v.slot_name, v.item_id, '{"enhancement_level": 10, "rarity": "legendary", "source": "gm_provision"}'::jsonb
FROM characters c
JOIN accounts a ON a.id = c.account_id
CROSS JOIN (VALUES
    ('main_hand', 'wpn_excalibur_legendary'),
    ('off_hand',  'off_aegis_shield_legendary'),
    ('head',      'arm_sovereign_helm_legendary'),
    ('chest',     'arm_sovereign_chest_legendary'),
    ('legs',      'arm_sovereign_legs_legendary'),
    ('hands',     'arm_sovereign_gloves_legendary'),
    ('feet',      'armor_golden_royal_boots'),
    ('belt',      'arm_sovereign_belt_legendary'),
    ('cape',      'arm_sovereign_cape_legendary'),
    ('necklace',  'acc_celestial_amulet'),
    ('ring_1',    'acc_sovereign_ring_l_legendary'),
    ('ring_2',    'acc_sovereign_ring_r_legendary')
) AS v(slot_name, item_id)
WHERE LOWER(a.role) IN ('game_master', 'developer')
  AND c.deleted_at IS NULL
  AND LOWER(c.class_id) = 'warrior'
ON CONFLICT (character_id, slot_name) DO NOTHING;
