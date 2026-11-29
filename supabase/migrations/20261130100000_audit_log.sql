-- Change log: who changed or deleted which entry, and what it looked like before.
-- Written only by triggers; family admins can read it. No client can write to it.

create table public.audit_log (
  id bigint generated always as identity primary key,
  -- No foreign key on purpose: the log must survive when a family is removed.
  family_id uuid not null,
  table_name text not null,
  record_id text,
  action text not null check (action in ('insert', 'update', 'delete')),
  changed_by uuid,
  changed_at timestamptz not null default now(),
  old_data jsonb,
  new_data jsonb
);

create index audit_log_family_time_idx on public.audit_log (family_id, changed_at desc);

alter table public.audit_log enable row level security;

revoke all on public.audit_log from anon, authenticated;
grant select on public.audit_log to authenticated;

create policy audit_log_admin_read on public.audit_log
  for select to authenticated
  using (private.family_role(family_id) = 'admin');

-- Runs with the rights of its owner so that clients never need write access to the log.
create function private.log_change() returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  row_data jsonb := to_jsonb(case when tg_op = 'DELETE' then old else new end);
begin
  insert into public.audit_log (family_id, table_name, record_id, action, changed_by, old_data, new_data)
  values (
    (row_data ->> 'family_id')::uuid,
    tg_table_name,
    row_data ->> 'id',
    lower(tg_op),
    auth.uid(),
    case when tg_op in ('UPDATE', 'DELETE') then to_jsonb(old) end,
    case when tg_op in ('INSERT', 'UPDATE') then to_jsonb(new) end
  );
  return null;
end;
$$;

revoke all on function private.log_change() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array[
    'calendar_items', 'tasks', 'shopping_items', 'holidays', 'pickup_times', 'pickup_drivers',
    'pickup_overrides', 'pickup_notes', 'pickup_note_overrides', 'household_people',
    'mail_filters', 'family_members'
  ] loop
    execute format(
      'create trigger %I after insert or update or delete on public.%I
         for each row execute function private.log_change()',
      t || '_audit', t
    );
  end loop;
end;
$$;

notify pgrst, 'reload schema';
