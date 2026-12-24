-- Makes the public demo account view-only. Run once, after security-fixes.sql. Safe to run again.
-- To edit the demo data yourself, use the Supabase dashboard: it is not affected.
-- To change the demo password, first run: drop trigger protect_demo_login on auth.users;
begin;

create or replace function public.block_demo_changes()
returns trigger language plpgsql set search_path = '' as $$
begin
  if lower(coalesce(auth.jwt() ->> 'email', '')) = 'demo@tokenpay.app' then
    raise exception 'This demo is view-only. Sign up free to try it yourself.';
  end if;
  return null;
end $$;
revoke execute on function public.block_demo_changes() from public, anon, authenticated;

do $$
declare t text;
begin
  foreach t in array array['users','clients','projects','tokens','client_sessions','invoice_items','invoices'] loop
    execute format('drop trigger if exists block_demo_changes on public.%I', t);
    execute format('create trigger block_demo_changes before insert or update or delete on public.%I
                    for each statement execute function public.block_demo_changes()', t);
  end loop;
end $$;

-- Nobody can lock other visitors out by changing the demo password or email.
create or replace function public.protect_demo_login()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.encrypted_password is distinct from old.encrypted_password
     or new.email is distinct from old.email
     or coalesce(new.email_change, '') <> coalesce(old.email_change, '') then
    raise exception 'The demo login cannot be changed';
  end if;
  return new;
end $$;
revoke execute on function public.protect_demo_login() from public, anon, authenticated;
drop trigger if exists protect_demo_login on auth.users;
create trigger protect_demo_login before update on auth.users
  for each row when (old.email = 'demo@tokenpay.app') execute function public.protect_demo_login();

commit;
