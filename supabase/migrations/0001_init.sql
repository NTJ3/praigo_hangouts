-- PRAiGO "Join a hangout" initial schema & RPC contract.
-- Synthesized from the backend contract specification.

create extension if not exists pgcrypto;

create table if not exists public.hangouts (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  place text not null,
  start_time timestamptz not null,
  max_people int not null,
  creator_id uuid not null default auth.uid(),
  created_at timestamptz not null default now(),
  constraint hangouts_title_length check (char_length(btrim(title)) between 1 and 60),
  constraint hangouts_place_length check (char_length(btrim(place)) between 1 and 80),
  constraint hangouts_max_people_range check (max_people between 2 and 50)
);

create table if not exists public.hangout_attendees (
  hangout_id uuid not null references public.hangouts(id) on delete cascade,
  user_id uuid not null,
  joined_at timestamptz not null default now(),
  primary key (hangout_id, user_id)
);

create index if not exists hangouts_start_time_idx on public.hangouts (start_time);

create or replace function public.before_insert_hangout()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_now timestamptz := now();
begin
  if v_uid is null then
    raise exception 'not_authenticated';
  end if;

  new.creator_id := v_uid;
  new.title := btrim(new.title);
  new.place := btrim(new.place);

  if new.start_time <= v_now then
    raise exception 'start_time_in_past';
  end if;

  if new.start_time > v_now + interval '6 hours' then
    raise exception 'start_time_too_far';
  end if;

  return new;
end;
$$;

drop trigger if exists trg_before_insert_hangout on public.hangouts;
create trigger trg_before_insert_hangout
  before insert on public.hangouts
  for each row
  execute function public.before_insert_hangout();

create or replace function public.after_insert_hangout()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.hangout_attendees (hangout_id, user_id)
  values (new.id, new.creator_id)
  on conflict do nothing;
  return new;
end;
$$;

drop trigger if exists trg_after_insert_hangout on public.hangouts;
create trigger trg_after_insert_hangout
  after insert on public.hangouts
  for each row
  execute function public.after_insert_hangout();

create or replace function public.join_hangout(p_hangout_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_hangout public.hangouts%rowtype;
  v_count int;
begin
  if v_uid is null then
    raise exception 'not_authenticated';
  end if;

  select *
    into v_hangout
    from public.hangouts
   where id = p_hangout_id
   for update;

  if not found then
    raise exception 'not_found';
  end if;

  if v_hangout.start_time <= now() then
    raise exception 'already_started';
  end if;

  if exists (
    select 1
      from public.hangout_attendees
     where hangout_id = p_hangout_id
       and user_id = v_uid
  ) then
    raise exception 'already_joined';
  end if;

  select count(*)
    into v_count
    from public.hangout_attendees
   where hangout_id = p_hangout_id;

  if v_count >= v_hangout.max_people then
    raise exception 'hangout_full';
  end if;

  insert into public.hangout_attendees (hangout_id, user_id)
  values (p_hangout_id, v_uid);
end;
$$;

create or replace function public.leave_hangout(p_hangout_id uuid)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_hangout public.hangouts%rowtype;
begin
  if v_uid is null then
    raise exception 'not_authenticated';
  end if;

  select *
    into v_hangout
    from public.hangouts
   where id = p_hangout_id
   for update;

  if not found then
    raise exception 'not_found';
  end if;

  if v_hangout.creator_id = v_uid then
    raise exception 'creator_cannot_leave';
  end if;

  if v_hangout.start_time <= now() then
    raise exception 'already_started';
  end if;

  delete from public.hangout_attendees
   where hangout_id = p_hangout_id
     and user_id = v_uid;

  if not found then
    raise exception 'not_joined';
  end if;
end;
$$;

alter table public.hangouts enable row level security;
alter table public.hangout_attendees enable row level security;

drop policy if exists "Authenticated users can read hangouts" on public.hangouts;
create policy "Authenticated users can read hangouts"
  on public.hangouts
  for select
  to authenticated
  using (true);

drop policy if exists "Authenticated users can create hangouts" on public.hangouts;
create policy "Authenticated users can create hangouts"
  on public.hangouts
  for insert
  to authenticated
  with check (auth.uid() is not null);

drop policy if exists "Authenticated users can read attendees" on public.hangout_attendees;
create policy "Authenticated users can read attendees"
  on public.hangout_attendees
  for select
  to authenticated
  using (true);

revoke all on function public.join_hangout(uuid) from public;
grant execute on function public.join_hangout(uuid) to authenticated;

revoke all on function public.leave_hangout(uuid) from public;
grant execute on function public.leave_hangout(uuid) to authenticated;

alter publication supabase_realtime add table public.hangouts;
alter publication supabase_realtime add table public.hangout_attendees;
