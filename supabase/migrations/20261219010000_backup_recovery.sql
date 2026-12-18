-- The backup key, locked on the phone with the user's recovery code (AGENTS.md
-- 7.4). Null for accounts that have not made a code.
alter table public.backups
  add column recovery text check (octet_length(recovery) <= 500);
