-- Security fixes for the public schema. Run once in the Supabase SQL editor, after schema.sql.
-- Safe to run again. Changes rules only: no rows are changed or deleted.
begin;

-- 1. Signed-out visitors need no direct access. Client links go through the server.
revoke all on public.users, public.clients, public.projects, public.tokens,
  public.client_sessions, public.invoice_items, public.invoices from anon;

-- 2. Older rules that overrode the stricter ones (Postgres allows a row if ANY rule does).
drop policy if exists "Freelancers manage own clients"       on public.clients;
drop policy if exists "Freelancers manage own projects"      on public.projects;
drop policy if exists "Freelancers manage own tokens"        on public.tokens;
drop policy if exists "Freelancers manage own invoice items" on public.invoice_items;
drop policy if exists "Freelancers manage own invoices"      on public.invoices;
drop policy if exists "Users manage own profile"             on public.users;

-- The same access as before to your own approval links.
drop policy if exists "Freelancers manage own client sessions" on public.client_sessions;
drop policy if exists "own client sessions" on public.client_sessions;
create policy "own client sessions" on public.client_sessions for all to authenticated
  using (exists (select 1 from public.tokens t join public.projects p on p.id = t.project_id
                 where t.id = token_id and p.freelancer_id = auth.uid()));

-- 3. Only the server writes these. Browsers may still read and delete their own.
revoke insert, update, truncate on public.invoices, public.invoice_items, public.client_sessions from authenticated;
revoke update, truncate on public.tokens from authenticated;

-- 4. A browser can only create milestones that are still pending.
create or replace function public.guard_token_status()
returns trigger language plpgsql set search_path = '' as $$
begin
  if auth.uid() is not null and (
       (tg_op = 'INSERT' and new.status is distinct from 'pending')
    or (tg_op = 'UPDATE' and new.status is distinct from old.status)) then
    raise exception 'Only the client can approve a milestone';
  end if;
  return new;
end $$;
drop trigger if exists guard_token_status on public.tokens;
create trigger guard_token_status before insert or update on public.tokens
  for each row execute function public.guard_token_status();

-- 5. Functions visitors do not need.
revoke execute on function public.next_invoice_number() from public, anon;
grant execute on function public.next_invoice_number() to authenticated;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

commit;
