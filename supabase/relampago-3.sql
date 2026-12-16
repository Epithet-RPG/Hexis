-- Hexis · Arena Relâmpago com 3 lutas por rodada de 5 minutos.
--   modo 0 = Mesmo nível (lutadores de Hexis parecido)
--   modo 1 = Aleatória (qualquer um contra qualquer um)
--   modo 2 = Equalizada (um fraco ganha buff, um forte leva nerf)
-- Rode uma vez no SQL Editor do Supabase. Rodadas e palpites antigos continuam valendo.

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

grant execute on function public.hx_rodada3() to anon, authenticated;

-- a função antiga passa a usar a nova (sites abertos com versão velha continuam funcionando)
create or replace function public.hx_rodada() returns jsonb language sql security definer set search_path = public as $$ select public.hx_rodada3() $$;
grant execute on function public.hx_rodada() to anon, authenticated;
notify pgrst, 'reload schema';
