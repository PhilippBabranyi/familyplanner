-- Suggestions from pasted text (pgTAP). All people and data are invented.
begin;
select plan(6);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000a1', 'alex@example.test');
insert into public.families (id, name) values ('00000000-0000-0000-0000-0000000000f1', 'Test Family');
insert into public.family_members (family_id, user_id, display_name, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000a1', 'Alex', 'admin');

select lives_ok(
  $$insert into public.inbox_items
      (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link) values
      ('00000000-0000-0000-0000-0000000000f1', null, 'paste-1', 'paste-1', 'Eingefügter Text',
       'Sports day on Friday', now(), '')$$,
  'a suggestion from pasted text needs no mailbox and no mail link'
);

select throws_ok(
  $$insert into public.inbox_items
      (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link) values
      ('00000000-0000-0000-0000-0000000000f1', null, 'paste-2', 'paste-2', 'Eingefügter Text',
       'Bad link', now(), 'https://evil.example/')$$,
  '23514', null, 'but a link that is not a Gmail link is still refused'
);

select throws_ok(
  $$insert into public.inbox_items
      (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link) values
      ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000c9', 'm9', 't9',
       'x', 'Unknown mailbox', now(), 'https://mail.google.com/mail/u/0/#all/t9')$$,
  '23503', null, 'a mailbox that does not exist is still refused'
);

select is((select count(*)::int from public.inbox_items where mailbox_id is null), 1,
  'the pasted-text suggestion is stored');

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', true);
set local role authenticated;

select is((select count(*)::int from public.inbox_items), 1,
  'the family sees the suggestion like any other');

select throws_ok(
  $$insert into public.inbox_items
      (family_id, mailbox_id, gmail_message_id, gmail_thread_id, sender, subject, received_at, link) values
      ('00000000-0000-0000-0000-0000000000f1', null, 'paste-3', 'paste-3', 'Eingefügter Text',
       'Written from the app', now(), '')$$,
  '42501', null, 'the app cannot write suggestions itself, only the function can'
);

select * from finish();
rollback;
