-- Bilas POS Cloud: skema staging. HANYA untuk proyek Supabase khusus laundry.
-- Semua tabel public memakai RLS dan role staf ditetapkan oleh admin DB.
create table if not exists public.laundry_workspaces (
 id uuid primary key default gen_random_uuid(),
 name text not null check(length(trim(name)) between 1 and 120),
 created_at timestamptz not null default now()
);
create table if not exists public.laundry_staff (
 workspace_id uuid not null references public.laundry_workspaces(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 role text not null check(role in ('admin','kasir')),
 enabled boolean not null default true,
 created_at timestamptz not null default now(),
 primary key(workspace_id,user_id)
);
create index if not exists laundry_staff_user_idx on public.laundry_staff(user_id) where enabled;
create table if not exists public.laundry_state (
 workspace_id uuid primary key references public.laundry_workspaces(id) on delete cascade,
 revision bigint not null default 0 check(revision>=0),
 state jsonb not null,
 modified_at timestamptz not null default now()
);
alter table public.laundry_workspaces enable row level security;
alter table public.laundry_staff enable row level security;
alter table public.laundry_state enable row level security;
drop policy if exists staff_own_read on public.laundry_staff;
create policy staff_own_read on public.laundry_staff for select to authenticated
 using (user_id=(select auth.uid()));
drop policy if exists workspace_staff_read on public.laundry_workspaces;
create policy workspace_staff_read on public.laundry_workspaces for select to authenticated
 using(exists(select 1 from public.laundry_staff s where s.workspace_id=id and s.user_id=(select auth.uid()) and s.enabled));
drop policy if exists state_staff_read on public.laundry_state;
create policy state_staff_read on public.laundry_state for select to authenticated
 using(exists(select 1 from public.laundry_staff s where s.workspace_id=laundry_state.workspace_id and s.user_id=(select auth.uid()) and s.enabled));
drop policy if exists state_staff_write on public.laundry_state;
create policy state_staff_write on public.laundry_state for update to authenticated
 using(exists(select 1 from public.laundry_staff s where s.workspace_id=laundry_state.workspace_id and s.user_id=(select auth.uid()) and s.enabled))
 with check(exists(select 1 from public.laundry_staff s where s.workspace_id=laundry_state.workspace_id and s.user_id=(select auth.uid()) and s.enabled));
-- Trigger memakai hak pemanggil, tidak menggunakan SECURITY DEFINER.
create schema if not exists private;
create or replace function private.laundry_guard_state_update()
 returns trigger language plpgsql security invoker set search_path='' as $$
declare staff_role text; old_order jsonb; new_order jsonb;
begin
 if new.workspace_id is distinct from old.workspace_id then raise exception 'Workspace immutable'; end if;
 if new.revision <> old.revision+1 then raise exception 'Revision mismatch'; end if;
 if jsonb_typeof(new.state)<>'object' or jsonb_typeof(new.state->'orders')<>'array'
  or jsonb_typeof(new.state->'customers')<>'array' or jsonb_typeof(new.state->'services')<>'array'
  or jsonb_typeof(new.state->'expenses')<>'array' or jsonb_typeof(new.state->'settings')<>'object'
 then raise exception 'Invalid state'; end if;
 select s.role into staff_role from public.laundry_staff s
   where s.workspace_id=old.workspace_id and s.user_id=(select auth.uid()) and s.enabled;
 if staff_role is null then raise exception 'Membership required'; end if;
 if staff_role='kasir' then
  if new.state->'settings' is distinct from old.state->'settings'
   or new.state->'services' is distinct from old.state->'services'
   or new.state->'expenses' is distinct from old.state->'expenses'
  then raise exception 'Admin-only data changed'; end if;
  for old_order in select value from jsonb_array_elements(old.state->'orders') loop
   new_order:=null;
   select value into new_order from jsonb_array_elements(new.state->'orders')
     where value->>'id'=old_order->>'id' limit 1;
   if new_order is null then raise exception 'Kasir cannot delete previous order'; end if;
   if (new_order-'status'-'history'-'payments') is distinct from
      (old_order-'status'-'history'-'payments')
   then raise exception 'Kasir cannot edit order pricing'; end if;
   if not coalesce((new_order->'payments') @> (old_order->'payments'),false)
   then raise exception 'Kasir cannot remove a payment'; end if;
  end loop;
 end if;
 new.modified_at=now();
 return new;
end;
$$;
drop trigger if exists laundry_validate_state on public.laundry_state;
create trigger laundry_validate_state before update on public.laundry_state
 for each row execute function private.laundry_guard_state_update();
revoke all on public.laundry_workspaces,public.laundry_staff,public.laundry_state from anon,authenticated;
grant select on public.laundry_workspaces,public.laundry_staff,public.laundry_state to authenticated;
grant update (state,revision) on public.laundry_state to authenticated;
-- No client-side INSERT/DELETE/role assignment; admin provisions users manually.
