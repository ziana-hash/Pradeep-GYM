-- Pradeep Gym owner dashboard setup.
-- IMPORTANT: change 1234 below to your own secret owner PIN before running.
create table if not exists public.owner_settings (id int primary key, pin_hash text not null);
insert into public.owner_settings (id, pin_hash)
values (1, extensions.crypt('1234', extensions.gen_salt('bf')))
on conflict (id) do update set pin_hash = excluded.pin_hash;
alter table public.owner_settings enable row level security;

create or replace function public.owner_pending(p_pin text)
returns table(member_id uuid, name text, phone text, plan text, method text, amount integer, transaction_id text)
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not exists (select 1 from owner_settings where pin_hash = extensions.crypt(p_pin, pin_hash)) then
    raise exception 'Wrong owner PIN';
  end if;
  return query
    select m.id, m.name, m.phone, m.plan, pay.method, pay.amount, pay.transaction_id
    from members m join payments pay on pay.member_id = m.id
    where m.status = 'pending' order by m.created_at;
end $$;

create or replace function public.owner_approve(p_pin text, p_member uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare months int;
begin
  if not exists (select 1 from owner_settings where pin_hash = extensions.crypt(p_pin, pin_hash)) then
    raise exception 'Wrong owner PIN';
  end if;
  select case plan when 'monthly' then 1 when 'quarterly' then 3 else 6 end into months
  from members where id = p_member;
  update payments set status = 'verified' where member_id = p_member and status = 'pending';
  update members set status = 'active',
    start_date = current_date + 1,
    end_date = (current_date + 1) + (months || ' months')::interval - interval '1 day'
  where id = p_member;
end $$;
grant execute on function public.owner_pending(text) to anon;
grant execute on function public.owner_approve(text, uuid) to anon;
