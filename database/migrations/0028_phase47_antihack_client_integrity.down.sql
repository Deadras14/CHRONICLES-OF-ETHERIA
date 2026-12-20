ALTER TABLE admin_review_logs DROP COLUMN IF EXISTS entry_hash;
ALTER TABLE admin_review_logs DROP COLUMN IF EXISTS prev_hash;
DROP INDEX IF EXISTS idx_security_nonces_expires;
DROP INDEX IF EXISTS idx_client_integrity_account;
DROP TABLE IF EXISTS security_request_nonces;
DROP TABLE IF EXISTS client_integrity_reports;
