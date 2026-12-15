-- Hexis · tira o teto de 20% do saldo / 1.000 por palpite. Mínimo continua 10; máximo é o saldo inteiro.
-- Rode uma vez no SQL Editor do Supabase.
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
