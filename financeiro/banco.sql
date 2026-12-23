create table if not exists docs (col text not null, id text not null, data jsonb not null, primary key (col, id));
create table if not exists grupos (id uuid primary key default gen_random_uuid(), nome text not null, codigo text unique not null default substr(md5(random()::text || clock_timestamp()::text), 1, 8));
create table if not exists membros (gid uuid references grupos on delete cascade, uid uuid default auth.uid() unique, nome text, primary key (gid, uid));
alter table docs enable row level security; alter table grupos enable row level security; alter table membros enable row level security;
drop policy if exists acesso on docs;
drop table if exists equipe;
create or replace function is_membro(g text) returns boolean language sql security definer stable set search_path = public
  as $$ select exists (select 1 from membros where gid::text = g and uid = auth.uid()) $$;
create policy acesso on docs for all to authenticated
  using (col = 'data/users/' || auth.uid() or col = 'solo/' || auth.uid() or (col like 'g/%' and is_membro(substr(col, 3))))
  with check (col = 'data/users/' || auth.uid() or col = 'solo/' || auth.uid() or (col like 'g/%' and is_membro(substr(col, 3))));
create policy ver_membros on membros for select to authenticated using (is_membro(gid::text));
create policy ver_grupo on grupos for select to authenticated using (is_membro(id::text));
create or replace function criar_grupo(n text, eu text) returns void language plpgsql security definer set search_path = public as $$
declare v uuid; begin insert into grupos (nome) values (n) returning id into v; insert into membros (gid, nome) values (v, eu); end $$;
create or replace function entrar_grupo(c text, eu text) returns void language plpgsql security definer set search_path = public as $$
declare v uuid; begin select id into v from grupos where codigo = lower(trim(c));
if v is null then raise exception 'Código inválido'; end if; insert into membros (gid, nome) values (v, eu); end $$;
create or replace function sair_grupo() returns void language sql security definer set search_path = public as $$ delete from membros where uid = auth.uid() $$;
alter publication supabase_realtime add table docs;
