-- A mail can hold several things (a weekly school letter): every suggestion gets its own row in inbox_items.
--
-- - `position` numbers the suggestions of one mail (0 = the first). Existing rows are position 0.
-- - The uniqueness is now per mail AND position, so the intake can save a second and third suggestion of the same
--   mail, and still skips suggestions it has saved before (the script may send a mail again).

alter table public.inbox_items
  add column position smallint not null default 0 check (position between 0 and 9);

alter table public.inbox_items drop constraint inbox_items_mailbox_id_gmail_message_id_key;
alter table public.inbox_items
  add constraint inbox_items_mail_position_key unique (mailbox_id, gmail_message_id, position);
