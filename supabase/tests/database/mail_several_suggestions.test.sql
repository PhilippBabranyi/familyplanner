-- One mail can have several suggestions (pgTAP). All people and data are invented.
begin;
select plan(5);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test');
insert into public.families (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Test Family');
insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin');
insert into public.mailboxes (id, family_id, owner_id, label, token_hash) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000f1',
   '00000000-0000-0000-0000-0000000000a1', 'Alex', repeat('a', 64));

insert into public.inbox_items
  (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 'm1', 't1',
   'teacher@school.example', 'Weekly letter', now(), 'https://mail.google.com/mail/u/0/#all/t1');

select is((select position from public.inbox_items where gmail_message_id = 'm1'), 0::smallint,
  'a suggestion is position 0 by default');

select lives_ok(
  $$insert into public.inbox_items
      (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link, position)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 'm1', 't1',
      'teacher@school.example', 'Weekly letter', now(), 'https://mail.google.com/mail/u/0/#all/t1', 1)$$,
  'the same mail can have a second suggestion'
);

select throws_ok(
  $$insert into public.inbox_items
      (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link, position)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 'm1', 't1',
      'teacher@school.example', 'Weekly letter', now(), 'https://mail.google.com/mail/u/0/#all/t1', 1)$$,
  '23505', null, 'but not the same position twice'
);

select throws_ok(
  $$insert into public.inbox_items
      (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link, position)
    values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c1', 'm1', 't1',
      'teacher@school.example', 'Weekly letter', now(), 'https://mail.google.com/mail/u/0/#all/t1', 10)$$,
  '23514', null, 'and at most ten per mail'
);

select is((select count(*)::int from public.inbox_items where gmail_message_id = 'm1'), 2,
  'the two suggestions of the mail are there');

select * from finish();
rollback;
