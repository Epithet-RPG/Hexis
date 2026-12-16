-- Hexis: só o dono revisa, esconde, altera ou apaga personagens e técnicas alpha.
-- Visitantes continuam podendo CRIAR alpha novos e ler tudo.
-- Rode no SQL Editor do Supabase. Troque SEU_EMAIL pelo e-mail da sua conta no site (só aqui, não salve no GitHub).

create table if not exists public.hx_dono(uid uuid primary key);
alter table public.hx_dono enable row level security; -- sem políticas: ninguém lê nem mexe pela API

create or replace function public.hx_eh_dono() returns boolean
language sql stable security definer set search_path = public as
$$ select exists(select 1 from public.hx_dono where uid = auth.uid()) $$;

-- revisão (root) ou esconder (oculto) só pelo dono
create or replace function public.hx_trava_alpha() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if (new.data ? 'root' or new.data ? 'oculto') and not public.hx_eh_dono() then
    raise exception 'Só o dono do site pode revisar ou esconder personagens alpha.' using errcode = '42501';
  end if;
  return new;
end $$;
drop trigger if exists hx_trava_alpha on public.personagens;
create trigger hx_trava_alpha before insert on public.personagens
  for each row execute function public.hx_trava_alpha();

-- alterar e apagar linhas: só o dono (política restritiva vale por cima de qualquer outra)
alter table public.personagens enable row level security;
drop policy if exists "so dono altera" on public.personagens;
create policy "so dono altera" on public.personagens as restrictive for update using (public.hx_eh_dono()) with check (public.hx_eh_dono());
drop policy if exists "so dono apaga" on public.personagens;
create policy "so dono apaga" on public.personagens as restrictive for delete using (public.hx_eh_dono());

-- marque sua conta como dono (troque o e-mail antes de rodar)
insert into public.hx_dono(uid)
select id from auth.users where email = 'SEU_EMAIL'
on conflict do nothing;

-- confira: deve mostrar 1 linha
select count(*) as donos from public.hx_dono;
