-- Tests for free-form lists (pgTAP). All people and data are invented.
begin;
select plan(30);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test'),
  ('00000000-0000-0000-0000-0000000000a2', 'sam@example.test'),
  ('00000000-0000-0000-0000-0000000000a3', 'helper@example.test'),
  ('00000000-0000-0000-0000-0000000000a4', 'stranger@example.test'),
  ('00000000-0000-0000-0000-0000000000a5', 'both@example.test');

insert into public.families (id, name) values
  ('00000000-0000-0000-0000-0000000000f1', 'Test Family'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other Family');

insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a2', 'Sam', 'family'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a3', 'Helper', 'guest'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a4', 'Stranger', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a5', 'Both', 'family'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000a5', 'Both', 'family');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$insert into public.custom_lists (id, family_id, name)
    values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000f1', 'Packing list')$$,
  'a family member can create a list'
);
select lives_ok(
  $$insert into public.custom_list_items (family_id, list_id, name, section, quantity, assignee)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1',
            'T-shirts', 'Clothes', '5', 'person:test-grandma')$$,
  'a family member can add an item with section, quantity and person'
);
-- Even a person who belongs to both families cannot put an item of one family into the list of the other.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a5","role":"authenticated"}', true);
select throws_ok(
  $$insert into public.custom_list_items (family_id, list_id, name)
    values ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-0000000000c1', 'Sneaky')$$,
  '23503', null, 'an item cannot name another family than its list'
);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
select throws_ok(
  $$insert into public.custom_list_items (family_id, list_id, name)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', '   ')$$,
  '23514', null, 'an item needs a name'
);
select lives_ok(
  $$update public.custom_list_items set done = true where name = 'T-shirts'$$,
  'an item can be ticked off'
);
select throws_ok(
  $$insert into public.custom_lists (family_id, name)
    values ('00000000-0000-0000-0000-0000000000f2', 'Not mine')$$,
  '42501', null, 'nobody can create a list in another family'
);

-- Kind of list: ordinary by default, shopping/packing/tasks allowed, anything else refused.
select is(
  (select kind from public.custom_lists where id = '00000000-0000-0000-0000-0000000000c1'),
  'general', 'a list made without a kind is an ordinary list'
);
select lives_ok(
  $$insert into public.custom_lists (family_id, name, kind)
    values ('00000000-0000-0000-0000-0000000000f1', 'Groceries', 'shopping')$$,
  'a shopping list can be created'
);
select throws_ok(
  $$insert into public.custom_lists (family_id, name, kind)
    values ('00000000-0000-0000-0000-0000000000f1', 'Odd', 'bogus')$$,
  '23514', null, 'an unknown kind is refused'
);

-- A single item can be deleted, and it is really gone (not only hidden).
insert into public.custom_list_items (id, list_id, family_id, name)
select '00000000-0000-0000-0000-0000000000d9', list_id, family_id, 'Extra'
from public.custom_list_items limit 1;
delete from public.custom_list_items where id = '00000000-0000-0000-0000-0000000000d9';
select is(
  (select count(*)::int from public.custom_list_items where id = '00000000-0000-0000-0000-0000000000d9'),
  0, 'a single item can be deleted'
);
select is((select count(*)::int from public.custom_list_items), 1, 'deleting one item leaves the others');

-- Alex sees both, and deleting the list takes its items along.
select is((select count(*)::int from public.custom_list_items), 1, 'a family member sees the items');
delete from public.custom_lists where id = '00000000-0000-0000-0000-0000000000c1';
select is((select count(*)::int from public.custom_list_items), 0, 'deleting a list deletes its items');

-- A guest sees nothing and cannot create.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select is((select count(*)::int from public.custom_lists), 0, 'a guest sees no lists');
select throws_ok(
  $$insert into public.custom_lists (family_id, name)
    values ('00000000-0000-0000-0000-0000000000f1', 'Guest list')$$,
  '42501', null, 'a guest cannot create a list'
);

-- The order of the items (Sam is a family member, the guest and the stranger are not).
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
insert into public.custom_lists (id, family_id, name)
values ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000f1', 'Order list');
insert into public.custom_list_items (id, family_id, list_id, name) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000f1',
   '00000000-0000-0000-0000-0000000000c2', 'First'),
  ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000f1',
   '00000000-0000-0000-0000-0000000000c2', 'Second'),
  ('00000000-0000-0000-0000-0000000000e3', '00000000-0000-0000-0000-0000000000f1',
   '00000000-0000-0000-0000-0000000000c2', 'Third');
select is(
  (select array_agg(name order by position) from public.custom_list_items
   where list_id = '00000000-0000-0000-0000-0000000000c2'),
  array['First', 'Second', 'Third'], 'a new item goes to the end of its list'
);
select is(
  (select count(distinct position)::int from public.custom_list_items
   where list_id = '00000000-0000-0000-0000-0000000000c2'),
  3, 'every item has its own place'
);
select lives_ok(
  $$select public.place_list_items('[{"id":"00000000-0000-0000-0000-0000000000e3"},{"id":"00000000-0000-0000-0000-0000000000e1"},{"id":"00000000-0000-0000-0000-0000000000e2"}]'::jsonb)$$,
  'a family member can reorder the items'
);
select is(
  (select array_agg(name order by position) from public.custom_list_items
   where list_id = '00000000-0000-0000-0000-0000000000c2'),
  array['Third', 'First', 'Second'], 'the items come in the new order'
);
select lives_ok(
  $$select public.place_list_items('[
    {"id":"00000000-0000-0000-0000-0000000000e3"},
    {"id":"00000000-0000-0000-0000-0000000000e1","section":"Moved"},
    {"id":"00000000-0000-0000-0000-0000000000e2"}]'::jsonb)$$,
  'a family member can put an item under another heading'
);
select is(
  (select section from public.custom_list_items where id = '00000000-0000-0000-0000-0000000000e1'),
  'Moved', 'the heading is changed together with the place'
);
-- Somebody from another family changes nothing.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}', true);
select lives_ok(
  $$select public.place_list_items('[{"id":"00000000-0000-0000-0000-0000000000e1"},{"id":"00000000-0000-0000-0000-0000000000e2"},{"id":"00000000-0000-0000-0000-0000000000e3"}]'::jsonb)$$,
  'a person of another family may call it, and changes nothing'
);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
select is(
  (select array_agg(name order by position) from public.custom_list_items
   where list_id = '00000000-0000-0000-0000-0000000000c2'),
  array['Third', 'First', 'Second'], 'a person of another family cannot reorder the items'
);
-- A guest sees no item, so cannot move one either.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a3","role":"authenticated"}', true);
select lives_ok(
  $$select public.place_list_items('[{"id":"00000000-0000-0000-0000-0000000000e2"}]'::jsonb)$$,
  'a guest may call it, and changes nothing'
);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
select is(
  (select position from public.custom_list_items where id = '00000000-0000-0000-0000-0000000000e2'),
  3, 'a guest cannot reorder the items'
);

-- Archiving a list
select is(
  (select archived_at from public.custom_lists where id = '00000000-0000-0000-0000-0000000000c2'),
  null, 'a new list is not archived'
);
select lives_ok(
  $$update public.custom_lists set archived_at = now() where id = '00000000-0000-0000-0000-0000000000c2'$$,
  'a family member can archive a list'
);
select isnt(
  (select archived_at from public.custom_lists where id = '00000000-0000-0000-0000-0000000000c2'),
  null, 'the list is archived'
);
select lives_ok(
  $$update public.custom_lists set archived_at = null where id = '00000000-0000-0000-0000-0000000000c2'$$,
  'a family member can open it again'
);
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a4","role":"authenticated"}', true);
update public.custom_lists set archived_at = now() where id = '00000000-0000-0000-0000-0000000000c2';
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a2","role":"authenticated"}', true);
select is(
  (select archived_at from public.custom_lists where id = '00000000-0000-0000-0000-0000000000c2'),
  null, 'a person of another family cannot archive the list'
);

select * from finish();
rollback;
