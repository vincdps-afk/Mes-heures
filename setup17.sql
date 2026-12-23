-- ============================================================
--  Mes heures : date de dernière mise à jour sur chaque fiche client
--  À coller dans SQL Editor > New query, puis "Run". Une seule fois.
--  (à lancer APRÈS setup15.sql et setup16.sql)
--  Rien ne change pour les chauffeurs tant que la nouvelle version
--  de l'appli n'est pas installée.
-- ============================================================

alter table public.clients add column if not exists updated_at timestamptz not null default now();

create or replace function public.cl_list()
returns jsonb
language plpgsql
security definer
set search_path = public
stable
as $$
declare
  me uuid := auth.uid();
  g text;
  adm boolean;
begin
  select grp, admin into g, adm from public.profiles where id = me;
  if g is null then raise exception 'non connecté'; end if;
  return jsonb_build_object(
    'me', me,
    'grp', g,
    'admin', coalesce(adm, false),
    'clients', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', c.id, 'name', c.name, 'city', c.city,
        'address', c.address, 'gps', c.gps,
        'uid', c.author_id, 'author', c.author_name, 'date', c.created_at, 'upd', c.updated_at,
        'sleep', c.sleep, 'park', c.park, 'shower', c.shower, 'meal', c.meal,
        'gear', c.gear, 'note', c.note, 'photos', to_jsonb(c.photos),
        'likes', (select count(*) from public.client_fiche_likes l where l.client_id = c.id),
        'liked', exists (select 1 from public.client_fiche_likes l where l.client_id = c.id and l.user_id = me),
        'comments', coalesce((
          select jsonb_agg(jsonb_build_object(
            'id', m.id, 'uid', m.author_id, 'author', m.author_name,
            'date', m.created_at, 'body', m.body, 'photo', m.photo,
            'pinned', m.pinned) order by m.created_at)
          from public.client_comments m where m.client_id = c.id
        ), '[]'::jsonb)
      ) order by lower(c.name))
      from public.clients c where c.grp = g
    ), '[]'::jsonb)
  );
end;
$$;
revoke all on function public.cl_list() from public, anon;
grant execute on function public.cl_list() to authenticated;
