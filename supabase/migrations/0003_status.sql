-- PRAiGO stored hangout status, transitions, end_hangout RPC, and pg_cron advancement.

alter table public.hangouts
  drop constraint if exists hangouts_duration_minutes_check;

alter table public.hangouts
  add constraint hangouts_duration_minutes_check
  check (duration_minutes between 15 and 480);

alter table public.hangouts
  add column if not exists status text not null default 'upcoming'
  check (status in ('upcoming', 'ongoing', 'completed', 'ended', 'cancelled'));

alter table public.hangouts
  add column if not exists ended_at timestamptz;

create index if not exists hangouts_status_start_time_idx
  on public.hangouts (status, start_time);

create or replace function public.enforce_hangout_status_transition()
returns trigger
language plpgsql
as $$
begin
  if new.status = old.status then
    return new;
  end if;

  if (old.status = 'upcoming' and new.status in ('ongoing', 'cancelled')) or
     (old.status = 'ongoing' and new.status in ('completed', 'ended')) then
    return new;
  end if;

  raise exception 'invalid_status_transition';
end;
$$;

drop trigger if exists trg_hangouts_status_transition on public.hangouts;
create trigger trg_hangouts_status_transition
  before update of status on public.hangouts
  for each row
  execute function public.enforce_hangout_status_transition();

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

  if v_hangout.status = 'cancelled' or v_hangout.cancelled_at is not null then
    raise exception 'hangout_cancelled';
  end if;

  if v_hangout.status <> 'upcoming' or v_hangout.start_time <= now() then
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

  insert into public.hangout_attendees (hangout_id, user_id, display_name)
  values (
    p_hangout_id,
    v_uid,
    coalesce(public.resolve_display_name(v_uid), 'Guest')
  );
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

  if v_hangout.status = 'cancelled' or v_hangout.cancelled_at is not null then
    raise exception 'hangout_cancelled';
  end if;

  if v_hangout.status <> 'upcoming' or v_hangout.start_time <= now() then
    raise exception 'already_started';
  end if;

  if v_hangout.creator_id = v_uid then
    raise exception 'creator_cannot_leave';
  end if;

  delete from public.hangout_attendees
   where hangout_id = p_hangout_id
     and user_id = v_uid;

  if not found then
    raise exception 'not_joined';
  end if;
end;
$$;

create or replace function public.cancel_hangout(p_hangout_id uuid)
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

  if v_hangout.creator_id <> v_uid then
    raise exception 'not_host';
  end if;

  if v_hangout.status = 'cancelled' or v_hangout.cancelled_at is not null then
    raise exception 'already_cancelled';
  end if;

  if v_hangout.status <> 'upcoming' or v_hangout.start_time <= now() then
    raise exception 'already_started';
  end if;

  update public.hangouts
     set status = 'cancelled',
         cancelled_at = now()
   where id = p_hangout_id;
end;
$$;

create or replace function public.end_hangout(p_hangout_id uuid)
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

  if v_hangout.creator_id <> v_uid then
    raise exception 'not_host';
  end if;

  if not (
    v_hangout.status = 'ongoing' or
    (v_hangout.status = 'upcoming' and v_hangout.start_time <= now())
  ) then
    raise exception 'not_ongoing';
  end if;

  update public.hangouts
     set status = 'ended',
         ended_at = now()
   where id = p_hangout_id;
end;
$$;

revoke all on function public.end_hangout(uuid) from public;
grant execute on function public.end_hangout(uuid) to authenticated;

create or replace function public.advance_hangout_statuses()
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  update public.hangouts
     set status = 'ongoing'
   where status = 'upcoming'
     and start_time <= now();

  update public.hangouts
     set status = 'completed'
   where status = 'ongoing'
     and start_time + make_interval(mins => duration_minutes) <= now();
end;
$$;

create extension if not exists pg_cron;

select cron.schedule(
  'advance-hangout-statuses',
  '* * * * *',
  $$select public.advance_hangout_statuses();$$
);
