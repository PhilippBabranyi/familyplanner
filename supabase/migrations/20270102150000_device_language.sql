-- The language of each phone for push messages (German or English).
--
-- The app keeps its language per device. It now tells the backend when it registers its push address, so that the
-- Edge Function can write each push in the language of the phone that receives it. Phones that do not tell (older
-- app builds) stay German, as before. Nothing is translated yet by this migration; it only stores the choice.

alter table public.device_tokens
  add column language text not null default 'de' check (language in ('de', 'en'));

-- The new way to register: with the language. The old one-argument function stays for older app builds; it does
-- not touch the language of a token that is already known.
create function public.register_device(device_token text, device_language text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  member_family uuid;
  chosen text := case when device_language = 'en' then 'en' else 'de' end;
begin
  select m.family_id into member_family
  from public.family_members m
  where m.user_id = auth.uid() and m.role in ('admin', 'family')
  limit 1;

  if member_family is null then
    raise exception 'not allowed' using errcode = '42501';
  end if;

  insert into public.device_tokens (token, family_id, user_id, language)
  values (device_token, member_family, auth.uid(), chosen)
  on conflict (token) do update
    set family_id = excluded.family_id, user_id = excluded.user_id, language = excluded.language;
end;
$$;

revoke all on function public.register_device(text, text) from public, anon;
grant execute on function public.register_device(text, text) to authenticated;

notify pgrst, 'reload schema';
