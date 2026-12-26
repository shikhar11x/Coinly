-- ========== F4: RECURRING BILLS ==========
create type bill_frequency as enum ('weekly', 'monthly', 'yearly');

create table recurring_bills (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 80),
  amount numeric(14,2) not null check (amount > 0),
  type txn_type not null default 'expense',
  category_id uuid references categories(id) on delete set null,
  account_id uuid not null references accounts(id) on delete cascade,
  frequency bill_frequency not null default 'monthly',
  start_date date not null,                       -- first due date (anchor)
  period_index int not null default 0 check (period_index >= 0),
  next_due date not null,
  auto_post boolean not null default false,
  remind_days int not null default 1 check (remind_days between 0 and 30),
  is_active boolean not null default true,
  last_paid_on date,
  created_at timestamptz not null default now()
);

create index recurring_bills_user_due_idx on recurring_bills (user_id, next_due);

alter table recurring_bills enable row level security;

create policy "own bills" on recurring_bills for all
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Pay (or skip) one due date, atomically. Returns the new next_due.
create or replace function settle_bill(
  p_bill uuid, p_due date, p_on date, p_post boolean
) returns date
language plpgsql
security invoker
set search_path = public
as $$
declare
  b recurring_bills%rowtype;
  k int;
  nxt date;
begin
  select * into b
  from recurring_bills
  where id = p_bill and user_id = auth.uid()
  for update;

  if not found then raise exception 'bill_not_found'; end if;
  if b.next_due <> p_due then raise exception 'bill_changed'; end if;

  if p_post then
    if not exists (
      select 1 from accounts where id = b.account_id and user_id = auth.uid()
    ) then
      raise exception 'bill_bad_account';
    end if;

    insert into transactions
      (account_id, category_id, type, amount, description, date, input_method)
    values
      (b.account_id, b.category_id, b.type, b.amount, b.title,
       (p_on + time '12:00') at time zone 'UTC', 'manual');
  end if;

  k := b.period_index + 1;
  nxt := (
    b.start_date + case b.frequency
      when 'weekly'  then k * interval '1 week'
      when 'monthly' then k * interval '1 month'
      else                k * interval '1 year'
    end
  )::date;

  update recurring_bills
  set period_index = k,
      next_due = nxt,
      last_paid_on = case when p_post then p_on else last_paid_on end
  where id = b.id;

  return nxt;
end $$;

revoke all on function settle_bill(uuid, date, date, boolean) from public, anon;
grant execute on function settle_bill(uuid, date, date, boolean) to authenticated;