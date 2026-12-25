-- SOLO para probar en un Postgres local vacío. NO ejecutar en Supabase:
-- imita lo mínimo que Supabase ya trae (roles, auth.users y auth.uid()).
create role anon nologin;
create role authenticated nologin;
create schema auth;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
$$;
grant usage on schema auth, public to anon, authenticated;
insert into auth.users values
  ('00000000-0000-0000-0000-00000000000a', 'prueba@example.com'),
  ('00000000-0000-0000-0000-00000000000b', 'otra@example.com');
