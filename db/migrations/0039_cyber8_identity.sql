-- Rename the former single local operator account to Cyber8 without changing
-- its row id, password, approvals, audit relationships or assessment history.
-- This is a no-op on fresh installations where migration 0029 already seeds Cyber8.
UPDATE users AS old_user
SET username = 'Cyber8',
    display_name = CASE
        WHEN lower(btrim(old_user.display_name)) = 'artex' THEN 'Cyber8'
        ELSE old_user.display_name
    END,
    updated_at = now()
WHERE lower(old_user.username) = 'artex'
  AND NOT EXISTS (
      SELECT 1 FROM users AS new_user
      WHERE lower(new_user.username) = 'cyber8'
        AND new_user.id <> old_user.id
  );
