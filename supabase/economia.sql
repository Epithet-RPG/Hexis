-- Hexis · Economia (etapa 1): perfis, carteira, bônus diário e Arena Relâmpago
-- Rode este arquivo inteiro no Supabase: SQL Editor > New query > colar > Run.
-- Pode rodar de novo sem problema (é idempotente).

-- ===== tabelas =====
create table if not exists public.perfis(
  id uuid primary key references auth.users(id) on delete cascade,
  apelido text not null default 'Jogador',
  saldo integer not null default 500 check (saldo >= 0),
  sequencia integer not null default 0,
  ultimo_diario date,
  pontos numeric not null default 0,       -- pontuação de palpites (temporada)
  acertos integer not null default 0,
  erros integer not null default 0,
  criado_em timestamptz not null default now()
);
create table if not exists public.transacoes(
  id bigserial primary key,
  uid uuid not null references public.perfis(id) on delete cascade,
  valor integer not null,
  motivo text not null,
  ref bigint,
  em timestamptz not null default now()
);
create index if not exists transacoes_uid on public.transacoes(uid, em desc);
create table if not exists public.hx_base(
  id text primary key, nome text not null, tel numeric not null, aet numeric not null, hexis numeric not null
);
create table if not exists public.rodadas(
  id bigint primary key,                 -- número do bloco de 5 minutos
  a text not null references public.hx_base(id),
  b text not null references public.hx_base(id),
  cond smallint not null,
  forma_a numeric not null, forma_b numeric not null,
  p_a numeric not null,
  odd_a numeric not null, odd_b numeric not null,
  abre timestamptz not null, fecha timestamptz not null, fim timestamptz not null,
  vencedor smallint,                     -- 0 = a, 1 = b; nulo até o fim
  semente integer,
  total_a integer not null default 0, total_b integer not null default 0
);
create table if not exists public.palpites(
  id bigserial primary key,
  uid uuid not null references public.perfis(id) on delete cascade,
  rodada bigint not null references public.rodadas(id),
  lado smallint not null check (lado in (0,1)),
  valor integer not null check (valor > 0),
  odd numeric not null,
  pago integer,
  em timestamptz not null default now(),
  unique(uid, rodada)
);
create index if not exists palpites_rodada on public.palpites(rodada) where pago is null;

-- ===== segurança: o site só lê; tudo que mexe em Fragmentos passa pelas funções =====
alter table public.perfis enable row level security;
alter table public.transacoes enable row level security;
alter table public.hx_base enable row level security;
alter table public.rodadas enable row level security;
alter table public.palpites enable row level security;
drop policy if exists perfis_ler on public.perfis;
create policy perfis_ler on public.perfis for select using (true);          -- apelido/pontos públicos (ranking)
drop policy if exists trans_ler on public.transacoes;
create policy trans_ler on public.transacoes for select using (uid = auth.uid());
drop policy if exists base_ler on public.hx_base;
create policy base_ler on public.hx_base for select using (true);
drop policy if exists rod_ler on public.rodadas;
create policy rod_ler on public.rodadas for select using (true);
drop policy if exists pal_ler on public.palpites;
create policy pal_ler on public.palpites for select using (uid = auth.uid());
revoke insert, update, delete on public.perfis, public.transacoes, public.hx_base, public.rodadas, public.palpites from anon, authenticated;

-- perfil criado junto com a conta
create or replace function public.hx_novo_usuario() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.perfis(id, apelido)
  values (new.id, left(coalesce(nullif(trim(new.raw_user_meta_data->>'apelido'),''), split_part(new.email,'@',1)), 20))
  on conflict do nothing;
  insert into public.transacoes(uid, valor, motivo) values (new.id, 500, 'Saldo inicial');
  return new;
end $$;
drop trigger if exists hx_novo_usuario on auth.users;
create trigger hx_novo_usuario after insert on auth.users for each row execute function public.hx_novo_usuario();

-- ===== Arena Relâmpago =====
-- Condições: 0 Campo aberto · 1 Supressão de energia (Aether −6%) · 2 Terreno brutal (Tellus +4%)
--            3 Tempestade de Aether (Aether +6%) · 4 Gravidade intensa (Tellus −4%)
create or replace function public.hx_forca(t numeric, ae numeric, hx numeric, cond int, forma numeric) returns numeric
language sql immutable as $$
  select hx + forma + ((case cond when 2 then .04 when 4 then -.04 else 0 end) * t
                     + (case cond when 1 then -.06 when 3 then .06 else 0 end) * ae) / 2
$$;

-- Arena Relâmpago: 3 lutas por rodada (igual a relampago-3.sql)
alter table public.rodadas add column if not exists modo smallint not null default 1;
alter table public.rodadas add column if not exists aj_a numeric not null default 0;
alter table public.rodadas add column if not exists aj_b numeric not null default 0;

create or replace function public.hx_rodada3() returns jsonb language plpgsql security definer set search_path = public as $$
declare slot bigint := floor(extract(epoch from now()) / 300); r record; p record; c int; fa numeric; fb numeric;
        A record; B record; pa numeric; w int; ganho int; atuais jsonb; ants jsonb; m int; rid bigint; n int; gap numeric; xa numeric; xb numeric;
begin
  -- resolve rodadas vencidas
  for r in select * from rodadas where vencedor is null and fim <= now() order by id for update skip locked loop
    w := case when random() < r.p_a then 0 else 1 end;
    update rodadas set vencedor = w, semente = floor(random() * 2000000000)::int where id = r.id;
    for p in select * from palpites where rodada = r.id and pago is null for update loop
      ganho := case when p.lado = w then floor(p.valor * p.odd)::int else 0 end;
      update palpites set pago = ganho where id = p.id;
      if ganho > 0 then
        update perfis set saldo = saldo + ganho, acertos = acertos + 1,
          pontos = pontos + round((1 - case when w = 0 then r.p_a else 1 - r.p_a end) * 100, 1) where id = p.uid;
        insert into transacoes(uid, valor, motivo, ref) values (p.uid, ganho, 'Palpite certo', r.id);
      else
        update perfis set erros = erros + 1 where id = p.uid;
      end if;
    end loop;
  end loop;

  -- cria as 3 lutas da rodada atual (id = bloco*10 + modo)
  select count(*) into n from hx_base;
  for m in 0..2 loop
    rid := slot * 10 + m;
    if not exists (select 1 from rodadas where id = rid) then
      xa := 0; xb := 0;
      if m = 0 then
        select * into A from hx_base order by random() limit 1;
        select * into B from (select * from hx_base where id <> A.id order by abs(hexis - A.hexis) limit 6) z order by random() limit 1;
      elsif m = 1 then
        select * into A from hx_base order by random() limit 1;
        select * into B from hx_base where id <> A.id order by random() limit 1;
      else
        select * into A from (select * from hx_base order by hexis asc limit greatest(3, n * 35 / 100)) z order by random() limit 1;
        select * into B from (select * from hx_base order by hexis desc limit greatest(3, n * 35 / 100)) z where id <> A.id order by random() limit 1;
        gap := B.hexis - A.hexis;
        xa := round((gap * (.33 + random() * .12))::numeric, 1);   -- buff no mais fraco
        xb := -round((gap * (.33 + random() * .12))::numeric, 1);  -- nerf no mais forte
      end if;
      c := floor(random() * 5)::int;
      fa := round((random() * 3 - 1.5)::numeric, 2); fb := round((random() * 3 - 1.5)::numeric, 2);
      pa := 1 / (1 + exp(-(hx_forca(A.tel, A.aet, A.hexis + xa, c, fa) - hx_forca(B.tel, B.aet, B.hexis + xb, c, fb)) / 1.75));
      pa := least(.97, greatest(.03, pa));
      if random() < .5 then  -- sorteia quem fica à esquerda
        insert into rodadas(id, modo, a, b, aj_a, aj_b, cond, forma_a, forma_b, p_a, odd_a, odd_b, abre, fecha, fim)
        values (rid, m, A.id, B.id, xa, xb, c, fa, fb, round(pa, 4),
                least(15, greatest(1.05, round(.95 / pa, 2))), least(15, greatest(1.05, round(.95 / (1 - pa), 2))),
                to_timestamp(slot * 300), to_timestamp(slot * 300 + 240), to_timestamp(slot * 300 + 300))
        on conflict (id) do nothing;
      else
        insert into rodadas(id, modo, a, b, aj_a, aj_b, cond, forma_a, forma_b, p_a, odd_a, odd_b, abre, fecha, fim)
        values (rid, m, B.id, A.id, xb, xa, c, fb, fa, round(1 - pa, 4),
                least(15, greatest(1.05, round(.95 / (1 - pa), 2))), least(15, greatest(1.05, round(.95 / pa, 2))),
                to_timestamp(slot * 300), to_timestamp(slot * 300 + 240), to_timestamp(slot * 300 + 300))
        on conflict (id) do nothing;
      end if;
    end if;
  end loop;

  select coalesce(jsonb_agg(to_jsonb(x) - 'semente' - 'vencedor' - 'p_a' - 'forma_a' - 'forma_b'
         || jsonb_build_object('dica_a', case when x.forma_a > .5 then 'em alta' when x.forma_a < -.5 then 'em baixa' else 'normal' end,
                               'dica_b', case when x.forma_b > .5 then 'em alta' when x.forma_b < -.5 then 'em baixa' else 'normal' end,
                               'agora', now()) order by x.modo), '[]'::jsonb)
    into atuais from rodadas x where id between slot * 10 and slot * 10 + 2;
  select coalesce(jsonb_agg(to_jsonb(y) order by y.modo), '[]'::jsonb) into ants
    from (select distinct on (modo) * from rodadas where vencedor is not null order by modo, id desc) y;
  return jsonb_build_object('atuais', atuais, 'anteriores', ants, 'atual', atuais -> 0, 'anterior', ants -> 0);
end $$;

create or replace function public.hx_rodada() returns jsonb language sql security definer set search_path = public as $ select public.hx_rodada3() $;
grant execute on function public.hx_rodada3() to anon, authenticated;

create or replace function public.hx_apostar(rodada_id bigint, lado int, valor int) returns jsonb language plpgsql security definer set search_path = public as $$
declare u uuid := auth.uid(); r record; s int;
begin
  if u is null then raise exception 'Entre na sua conta para palpitar.'; end if;
  select * into r from rodadas where id = rodada_id;
  if r is null or now() >= r.fecha then raise exception 'Os palpites desta rodada já fecharam.'; end if;
  if lado not in (0,1) then raise exception 'Lado inválido.'; end if;
  select saldo into s from perfis where id = u for update;
  if valor < 10 then raise exception 'O palpite mínimo é 10 Fragmentos.'; end if;
  if valor > s then raise exception 'Saldo insuficiente.'; end if;
  insert into palpites(uid, rodada, lado, valor, odd) values (u, rodada_id, lado, valor, case when lado = 0 then r.odd_a else r.odd_b end);
  update perfis set saldo = saldo - valor where id = u;
  update rodadas set total_a = total_a + case when lado = 0 then valor else 0 end, total_b = total_b + case when lado = 1 then valor else 0 end where id = rodada_id;
  insert into transacoes(uid, valor, motivo, ref) values (u, -valor, 'Palpite', rodada_id);
  return jsonb_build_object('saldo', s - valor);
exception when unique_violation then raise exception 'Você já palpitou nesta rodada.';
end $$;

create or replace function public.hx_diario() returns jsonb language plpgsql security definer set search_path = public as $$
declare u uuid := auth.uid(); p record; seq int; bonus int;
begin
  if u is null then raise exception 'Entre na sua conta.'; end if;
  select * into p from perfis where id = u for update;
  if p.ultimo_diario = current_date then return jsonb_build_object('ok', false, 'saldo', p.saldo, 'sequencia', p.sequencia); end if;
  seq := case when p.ultimo_diario = current_date - 1 then least(p.sequencia + 1, 7) else 1 end;
  bonus := 50 + round((seq - 1) * 100 / 6.0)::int;
  update perfis set saldo = saldo + bonus, sequencia = seq, ultimo_diario = current_date where id = u;
  insert into transacoes(uid, valor, motivo) values (u, bonus, 'Bônus diário · dia ' || seq);
  return jsonb_build_object('ok', true, 'bonus', bonus, 'saldo', p.saldo + bonus, 'sequencia', seq);
end $$;

create or replace function public.hx_apelido(novo text) returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Entre na sua conta.'; end if;
  if length(trim(novo)) < 2 then raise exception 'Apelido muito curto.'; end if;
  update perfis set apelido = left(trim(novo), 20) where id = auth.uid();
end $$;

revoke all on function public.hx_rodada(), public.hx_apostar(bigint,int,int), public.hx_diario(), public.hx_apelido(text) from public;
grant execute on function public.hx_rodada() to anon, authenticated;
grant execute on function public.hx_apostar(bigint,int,int), public.hx_diario(), public.hx_apelido(text) to authenticated;

-- ===== personagens oficiais (Tellus, Aether, Hexis) =====
insert into public.hx_base(id, nome, tel, aet, hexis) values
('goku','Goku',89.2,70.4,92.3),('vegeta','Vegeta',86.7,67.3,90.1),('gohan','Gohan',81.3,64.7,87.6),('freeza','Freeza',83.8,66.3,89.7),('po','Po',79.7,63.1,86.1),('tigresa','Tigresa',84.7,53.3,69),('shifu','Shifu',80.7,61.4,71.1),('tailung','Tai Lung',84.3,57.8,71.1),('oogway','Mestre Oogway',74.3,70.1,72.2),('kai','Kai',83.3,66.6,85.9),('chopper','Chopper',73.7,41.3,73.2),('luffy','Luffy',87.3,58.6,87.4),('zoro','Zoro',88.3,56.7,80.6),('sanji','Sanji',85.7,54.9,80.6),('naruto','Naruto',82.5,67.2,88.3),('sasuke','Sasuke',82.7,64.4,86.1),('kakashi','Kakashi',78.2,51.6,76.9),('ichigo','Ichigo',83.3,72.1,88.9),('aizen','Aizen',87,76.1,88.8),('gon','Gon',82.3,60.2,86.3),('killua','Killua',84,62.4,79.9),('kurapika','Kurapika',76.7,60.7,78.1),('yuji','Yuji Itadori',86.3,57.9,74.3),('gojo','Gojo',86.3,73.7,81.2),('sukuna','Sukuna',89.8,74.2,87.3),('tanjiro','Tanjiro',80.8,52.8,75.6),('rengoku','Rengoku',85,55.8,76.3),('deku','Deku',74.3,45.5,76.6),('allmight','All Might',83.7,48.7,77.1),('seiya','Seiya',78.8,47.1,81.3),('jotaro','Jotaro',82.7,48.7,68.4),('dio','Dio',83.3,55.4,69.4),('edward','Edward Elric',78.3,41.8,67),('yusuke','Yusuke',81.3,57.5,81.5),('kenshiro','Kenshiro',90,54.1,80.7),('saitama','Saitama',93.3,57.8,93),('saiki','Saiki Kusuo',73.3,73.3,91.2),('sonic','Sonic',83.3,56.2,89.7),('shadow','Shadow',86,62.2,86.2),('knuckles','Knuckles',83,53.9,77.3),('tails','Tails',76,46.8,73.9),('silver','Silver',73,58.1,78.8),('simon','Simon',82.3,70.7,93.2),('kamina','Kamina',78,63.7,83.1),('shinra','Shinra',82,57.1,88.6),('benimaru','Benimaru',85.7,61.6,75.3),('maka','Maka',75.7,57.4,77.4),('kid','Death the Kid',81.3,63.4,83.7),('denji','Denji',72.7,49.9,83.8),('makima','Makima',82.3,62.4,76.1),('power','Power',70.3,47.9,63.2),('mob','Mob',54.3,73.8,84.5),('asta','Asta',86.3,55,87.2),('yuno','Yuno',79.3,63,79.7),('inuyasha','Inuyasha',83,56.6,81.1),('sesshomaru','Sesshomaru',88.7,63.3,84.2),('natsu','Natsu',82.7,63.5,85.6),('meliodas','Meliodas',88.3,66.9,89.6),('rimuru','Rimuru',85.3,75.2,89.6),('eren','Eren Yeager',77.3,51.3,85.8),('levi','Levi',89.7,35.1,62.4),('kratos','Kratos',86.7,60.1,88),('atreus','Atreus',71.7,56.9,74),('baldur','Baldur',87,58.2,80.7),('thorgow','Thor (God of War)',85.3,62.3,83.9),('zeus','Zeus',83,64.1,86.1),('superman','Superman',91,66.4,91.9),('batman','Batman',86.3,35.9,70.7),('mulhermaravilha','Mulher-Maravilha',88.7,62.9,85.8),('flash','Flash',81.7,64.2,87.9),('lanterna','Lanterna Verde',79.7,68.3,85.1),('coringa','Coringa',68.3,27.9,63.7),('darkseid','Darkseid',87.7,68.4,90.9),('aquaman','Aquaman',90,64.4,78.6),('homemaranha','Homem-Aranha',83,51.8,78.2),('homemdeferro','Homem de Ferro',78.7,59.1,78.8),('capitao','Capitão América',91.7,39.8,69.9),('hulk','Hulk',88.8,65.4,86.9),('thor','Thor',88.7,67.6,88.8),('estranho','Doutor Estranho',80.7,73.7,88.9),('feiticeira','Feiticeira Escarlate',79,76,89.9),('wolverine','Wolverine',88.7,46.1,73.9),('thanos','Thanos',88.3,68.5,92.9),('verdade','A Verdade',98.5,73.3,95),('pai','Pai (Homúnculo)',80.3,62.3,89.1),('madoka','Madoka Kaname',89.8,76.7,95),('homura','Homura Akemi',71.3,62.1,83.9),('sayaka','Sayaka Miki',69.3,52.6,69.8),('mami','Mami Tomoe',82.3,65.8,74.1),('kyoko','Kyoko Sakura',86.3,64.5,75.4),('invencivel','Mark Grayson',85.7,57.2,84.8),('omniman','Omni-Man',97.5,65.3,88.9),('atomeve','Atom Eve',78.3,67.2,83.2),('conquest','Conquest',94.3,62.5,87.8),('mario','Mario',71.3,51.9,84.1),('luigi','Luigi',72.3,54.1,79),('bowser','Bowser',75.7,55.8,83.8),('peach','Princesa Peach',72.7,55.9,67.9),('kirby','Kirby',86.3,67.9,93),('metaknight','Meta Knight',91.7,67.5,84.9),('dedede','Rei Dedede',65.3,47.1,79.9),('bobesponja','Bob Esponja',63.3,40,80.1),('patrick','Patrick Estrela',70,47.1,73.9),('sandy','Sandy Bochechas',89.3,48.6,72.1),('plankton','Plankton',32,18.1,65.8),('tom','Tom',70.3,34.1,69.9),('jerry','Jerry',72.3,37.7,73.9),('mickey','Mickey Mouse',64.7,51.9,79.8),('donald','Pato Donald',59,40.1,68.2),('pateta','Pateta',39,21.6,66)
on conflict (id) do update set nome = excluded.nome, tel = excluded.tel, aet = excluded.aet, hexis = excluded.hexis;
