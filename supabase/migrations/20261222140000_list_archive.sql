-- A finished list (for example the Christmas shopping list) can be put into the archive instead of being deleted.
-- Null: the list is in use. The access rules stay as they are: whoever may change a list may archive it.

alter table public.custom_lists add column archived_at timestamptz;

notify pgrst, 'reload schema';
