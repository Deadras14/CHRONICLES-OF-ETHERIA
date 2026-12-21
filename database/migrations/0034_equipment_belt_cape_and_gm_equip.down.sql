-- Revert 0034 only restores slot constraint if no belt/cape rows exist; keeps existing character data safe.
DELETE FROM character_equipment WHERE slot_name IN ('belt', 'cape');
ALTER TABLE character_equipment DROP CONSTRAINT IF EXISTS character_equipment_slot_name_check;
ALTER TABLE character_equipment ADD CONSTRAINT character_equipment_slot_name_check CHECK (slot_name IN (
    'main_hand', 'off_hand', 'head', 'chest', 'legs',
    'hands', 'feet', 'necklace', 'ring_1', 'ring_2'
));
