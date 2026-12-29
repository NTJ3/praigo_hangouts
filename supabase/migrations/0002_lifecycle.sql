-- PRAiGO Hangout lifecycle migration: duration, cancellation, attendee display names, and cancel RPC.

alter table public.hangouts
  add column if not exists duration_minutes int not null default 60
  check (duration_minutes between 15 and 240);

alter table public.hangouts
  add column if not exists cancelled_at timestamptz;

alter table public.hangout_attendees
  add column if not exists display_name text not null default 'Guest';

create or replace function public.resolve_display_name(p_uid uuid)
returns text
language sql
stable
security definer
set search_path = public, auth
as $$
  select coalesce(
    nullif(u.email, ''),
    'Guest · ' || right(p_uid::text, 4)
  )
  from auth.users u
  where u.id = p_uid;
$$;

create or replace function public.after_insert_hangout()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.hangout_attendees (hangout_id, user_id, display_name)
  values (
    new.id,
    new.creator_id,
    coalesce(public.resolve_display_name(new.creator_id), 'Host')
  )
  on conflict do nothing;
  return new;
end;
$$;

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

  if v_hangout.cancelled_at is not null then
    raise exception 'hangout_cancelled';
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

  if v_hangout.cancelled_at is not null then
    raise exception 'hangout_cancelled';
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

  if v_hangout.cancelled_at is not null then
    raise exception 'already_cancelled';
  end if;

  if v_hangout.start_time <= now() then
    raise exception 'already_started';
  end if;

  update public.hangouts
     set cancelled_at = now()
   where id = p_hangout_id;
end;
$$;

revoke all on function public.cancel_hangout(uuid) from public;
grant execute on function public.cancel_hangout(uuid) to authenticated;
