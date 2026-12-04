-- Suggestions from pasted text (for example a WhatsApp message).
--
-- The Edge Function `text-intake` analyzes a text that a signed-in family member pastes into the app and saves
-- the suggestion in `inbox_items` like a mail suggestion. Such a row has no mailbox and no mail link.
-- Everything else stays as it was: only the Edge Function (service role) can write to inbox_items.

alter table public.inbox_items alter column mailbox_id drop not null;

-- The link may now be empty (nothing to open); anything else must still be a Gmail link.
alter table public.inbox_items drop constraint if exists inbox_items_link_check;
alter table public.inbox_items
  add constraint inbox_items_link_check check (link = '' or link like 'https://mail.google.com/%');

notify pgrst, 'reload schema';
