-- Pradeep Gym dashboard: check-in, streak history, owner tables.
create or replace function public.member_checkin(p_phone text, p_pin text)
returns text language plpgsql security definer set search_path = public, extensions as $$
declare m members%rowtype;
begin
  select * into m from members where phone = p_phone
    and pin_hash = extensions.crypt(p_pin, pin_hash);
  if not found then raise exception 'Phone number or PIN is incorrect'; end if;
  if extract(dow from current_date) = 0 then return 'Sunday: gym is closed. Your streak is safe.'; end if;
  if m.status <> 'active' or current_date < m.start_date or current_date > m.end_date then
    raise exception 'Membership is not active today. Please contact the gym.';
  end if;
  insert into checkins(member_id, date) values (m.id, current_date)
  on conflict (member_id, date) do nothing;
  return 'Checked in for today. Well done, ' || m.name || '!';
end $$;

create or replace function public.member_history(p_phone text, p_pin text)
returns table(checkin_date date) language plpgsql security definer set search_path = public, extensions as $$
declare mid uuid;
begin
  select id into mid from members where phone = p_phone
    and pin_hash = extensions.crypt(p_pin, pin_hash);
  if mid is null then raise exception 'Phone number or PIN is incorrect'; end if;
  return query select date from checkins where member_id = mid order by date desc limit 90;
end $$;

create or replace function public.owner_members(p_pin text)
returns table(name text, phone text, plan text, status text, start_date date, end_date date, total_checkins bigint)
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not exists (select 1 from owner_settings where pin_hash = extensions.crypt(p_pin, pin_hash)) then
    raise exception 'Wrong owner PIN'; end if;
  return query select m.name, m.phone, m.plan, m.status, m.start_date, m.end_date,
    (select count(*) from checkins c where c.member_id = m.id)
    from members m order by m.created_at desc;
end $$;

create or replace function public.owner_payments(p_pin text)
returns table(member_name text, phone text, amount integer, method text, transaction_id text, status text, paid_on timestamptz)
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not exists (select 1 from owner_settings where pin_hash = extensions.crypt(p_pin, pin_hash)) then
    raise exception 'Wrong owner PIN'; end if;
  return query select m.name, m.phone, p.amount, p.method, p.transaction_id, p.status, p.created_at
    from payments p join members m on m.id = p.member_id order by p.created_at desc limit 100;
end $$;

create or replace function public.owner_today(p_pin text)
returns table(name text, phone text, checkin_date date)
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not exists (select 1 from owner_settings where pin_hash = extensions.crypt(p_pin, pin_hash)) then
    raise exception 'Wrong owner PIN'; end if;
  return query select m.name, m.phone, c.date from checkins c
    join members m on m.id = c.member_id where c.date = current_date order by c.created_at;
end $$;

grant execute on function public.member_checkin(text,text) to anon;
grant execute on function public.member_history(text,text) to anon;
grant execute on function public.owner_members(text) to anon;
grant execute on function public.owner_payments(text) to anon;
grant execute on function public.owner_today(text) to anon;
