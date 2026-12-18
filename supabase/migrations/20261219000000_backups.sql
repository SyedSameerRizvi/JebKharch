-- One encrypted backup per user (AGENTS.md 7.4). `payload` is ciphertext made
-- on the phone; the server never has the key.
create table public.backups (
  user_id uuid primary key default auth.uid() references auth.users (id) on delete cascade,
  payload text not null check (octet_length(payload) <= 2000000),
  updated_at timestamptz not null default now()
);

alter table public.backups enable row level security;
revoke all on public.backups from anon, authenticated;
grant select, insert, update on public.backups to authenticated;

create policy "read own backup" on public.backups
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "create own backup" on public.backups
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "replace own backup" on public.backups
  for update to authenticated
  using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- Server time, so a wrong phone clock cannot confuse the "newer backup" check.
create function public.touch_backup() returns trigger
  language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;
create trigger touch_backup before insert or update on public.backups
  for each row execute function public.touch_backup();

-- A user can delete only their own login; the backup goes with it (cascade).
create function public.delete_account() returns void
  language sql security definer set search_path = '' as $$
  delete from auth.users where id = auth.uid();
$$;
revoke execute on function public.delete_account() from public, anon;
grant execute on function public.delete_account() to authenticated;
