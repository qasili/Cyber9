-- Rename the previous Cyber8 local operator identity to Cyber9.
-- Preserve the user row, password hash, relationships and assessment history.
UPDATE users AS old_user
SET username = 'Cyber9',
    display_name = CASE
        WHEN lower(btrim(old_user.display_name)) = 'cyber8' THEN 'Cyber9'
        ELSE old_user.display_name
    END,
    updated_at = now()
WHERE lower(old_user.username) = 'cyber8'
  AND NOT EXISTS (
      SELECT 1 FROM users AS new_user
      WHERE lower(new_user.username) = 'cyber9'
        AND new_user.id <> old_user.id
  );
