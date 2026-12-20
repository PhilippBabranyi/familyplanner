-- The kind of a list (shopping list, packing list, ...). It only decides the icon and a few details in the app
-- (the supermarket groups and the word "im Korb" for shopping lists). Existing lists stay ordinary lists.
-- The old shopping_items table stays as it is; nothing is moved or deleted.

alter table public.custom_lists
  add column kind text not null default 'general'
  check (kind in ('general', 'shopping', 'packing', 'tasks'));
