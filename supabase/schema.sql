-- ============================================================
-- Pradeep Gym — Supabase schema (starter)
--
-- How to run: Supabase dashboard -> SQL Editor -> New query ->
-- paste this whole file -> Run.
--
-- SECURITY NOTE (read before real use):
-- This is a STARTER schema so the public website can work with
-- only the anon key. The Row Level Security policies below are
-- intentionally permissive for anonymous visitors:
--   * anyone can INSERT a pending member and a pending payment
--   * nobody can SELECT members/payments directly with the anon
--     key (sign-in goes through the member_signin() function,
--     which only returns a row when phone + PIN match)
-- PINs are stored hashed with pgcrypto (bcrypt), never in plain
-- text. Even so, a 4-8 digit PIN is weak: before real members
-- rely on this, tighten things up — e.g. move to Supabase Auth
-- (email/phone OTP), add rate limiting, and review the policies.
-- The owner approves members and verifies payments in the
-- Supabase Table Editor (or a future owner dashboard) using an
-- account with full access — never the anon key.
-- ============================================================

create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;

-- ---------- Plans ----------
create table if not exists public.plans (
  id            text primary key,              -- 'monthly' | 'quarterly' | 'half_yearly'
  name          text not null,
  price_inr     integer not null,              -- rupees
  duration_days integer not null,
  admission_fee integer not null default 200,  -- one-time, new members
  created_at    timestamptz not null default now()
);

insert into public.plans (id, name, price_inr, duration_days, admission_fee) values
  ('monthly',     'Monthly',     700,  30,  200),
  ('quarterly',   'Quarterly',   1800, 90,  200),
  ('half_yearly', 'Half-yearly', 3300, 180, 200)
on conflict (id) do update
  set name = excluded.name,
      price_inr = excluded.price_inr,
      duration_days = excluded.duration_days,
      admission_fee = excluded.admission_fee;

-- ---------- Members ----------
create table if not exists public.members (
  id         uuid primary key default gen_random_uuid(),
  name       text not null,
  phone      text not null unique,             -- 10-digit mobile number
  email      text not null,
  pin_hash   text not null,                    -- bcrypt hash, set by trigger below
  plan       text not null references public.plans(id),
  status     text not null default 'pending'
             check (status in ('pending', 'active', 'expired')),
  start_date date,                             -- set on approval: day after owner confirms
  end_date   date,
  created_at timestamptz not null default now()
);

-- The website sends the PIN in a temporary column named "pin";
-- this trigger hashes it into pin_hash and clears the plain value
-- before the row is stored, so plain PINs are never saved.
alter table public.members add column if not exists pin text;

create or replace function public.hash_member_pin()
returns trigger
language plpgsql
as $$
begin
  if new.pin is not null and length(new.pin) > 0 then
    new.pin_hash := extensions.crypt(new.pin, extensions.gen_salt('bf'));
    new.pin := null;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_hash_member_pin on public.members;
create trigger trg_hash_member_pin
  before insert or update of pin on public.members
  for each row execute function public.hash_member_pin();

-- pin_hash must exist before insert completes; give it a placeholder
-- default that the trigger immediately overwrites.
alter table public.members alter column pin_hash set default '';

-- ---------- Payments ----------
create table if not exists public.payments (
  id             uuid primary key default gen_random_uuid(),
  member_id      uuid not null references public.members(id) on delete cascade,
  amount         integer not null,             -- rupees, plan price + admission fee
  method         text not null check (method in ('qr', 'cash')),
  transaction_id text,                         -- required for QR, null for cash
  status         text not null default 'pending'
                 check (status in ('pending', 'verified', 'rejected')),
  created_at     timestamptz not null default now(),
  check (method <> 'qr' or transaction_id is not null)
);

-- ---------- Check-ins ----------
create table if not exists public.checkins (
  id         uuid primary key default gen_random_uuid(),
  member_id  uuid not null references public.members(id) on delete cascade,
  date       date not null default current_date,
  created_at timestamptz not null default now(),
  unique (member_id, date)                     -- one check-in per member per day
);

-- ============================================================
-- Row Level Security — starter policies
-- ============================================================
alter table public.plans    enable row level security;
alter table public.members  enable row level security;
alter table public.payments enable row level security;
alter table public.checkins enable row level security;

-- Plans are public information: anyone may read them.
drop policy if exists "plans are readable by everyone" on public.plans;
create policy "plans are readable by everyone"
  on public.plans for select
  to anon, authenticated
  using (true);

-- Anyone may submit a joining request, but only as 'pending'.
-- (No select policy for anon: members cannot be listed or read
-- directly with the public key. Sign-in uses member_signin().)
drop policy if exists "anyone can request to join" on public.members;
create policy "anyone can request to join"
  on public.members for insert
  to anon, authenticated
  with check (status = 'pending');

-- Anyone may record a payment, but only as 'pending'.
-- The owner verifies/rejects it in the dashboard.
drop policy if exists "anyone can submit a pending payment" on public.payments;
create policy "anyone can submit a pending payment"
  on public.payments for insert
  to anon, authenticated
  with check (status = 'pending');

-- No anon policies on checkins yet: check-in recording will be
-- added with the owner dashboard / entrance QR flow. Until then
-- only the owner (dashboard / service role) can read or write
-- check-ins.

-- ============================================================
-- Member sign-in: phone + PIN
-- Returns the member's own basic record only when the PIN
-- matches. SECURITY DEFINER lets it read past RLS in this one
-- controlled way; it never returns pin_hash or other members.
-- ============================================================
create or replace function public.member_signin(p_phone text, p_pin text)
returns table (
  id uuid,
  name text,
  plan text,
  status text,
  start_date date,
  end_date date,
  total_checkins bigint
)
language sql
security definer
set search_path = public, extensions
as $$
  select m.id, m.name, m.plan, m.status, m.start_date, m.end_date,
         (select count(*) from public.checkins c where c.member_id = m.id)
  from public.members m
  where m.phone = p_phone
    and m.pin_hash = extensions.crypt(p_pin, m.pin_hash);
$$;

revoke all on function public.member_signin(text, text) from public;
grant execute on function public.member_signin(text, text) to anon, authenticated;

-- ============================================================
-- Owner workflow (for now, in the Supabase Table Editor):
--   1. New rows appear in members (status 'pending') and
--      payments (status 'pending').
--   2. Verify the QR transaction ID / collect the cash, then set
--      payments.status = 'verified'.
--   3. Approve the member: set members.status = 'active',
--      start_date = tomorrow's date, and end_date = start_date
--      + the plan's duration_days.
--   4. When end_date passes, set status = 'expired'
--      (records are kept; expired members cannot check in).
-- ============================================================
