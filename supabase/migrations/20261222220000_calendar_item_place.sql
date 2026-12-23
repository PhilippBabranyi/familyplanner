-- Where an appointment takes place ("Schwimmbad Essen"). Empty text means no place. If the text is the name of a
-- place of the family (table family_places, e.g. "Schule"), the weather is asked for that place, otherwise the
-- text itself is looked up. Access is the same as for the rest of the appointment (admin and family only).

alter table public.calendar_items
  add column place text not null default '' check (char_length(place) <= 100);

notify pgrst, 'reload schema';
