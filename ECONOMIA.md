# Economia do Hexis — Fragmentos de Hexis (◆)

Proposta para discussão. Os valores são iniciais e devem ser ajustados com dados reais de uso.

## 0. Regras de base

- **Moeda única:** Fragmentos de Hexis (◆). Uma moeda só deixa a economia fácil de entender e de balancear.
- **Sem dinheiro real.** Fragmentos não são comprados nem sacados por dinheiro. Isso mantém o lado cassino como jogo e fora da regulação de apostas (Lei 14.790/2023).
- **Saldo no servidor.** O saldo nunca fica no navegador, porque no navegador qualquer um edita. Toda entrada e saída de ◆ passa por funções do Supabase. Isso exige login (Supabase Auth).
- **Saldo inicial:** 500 ◆.

## 1. Fluxo de Fragmentos

| Entrada (faucets) | Valor |
|---|---|
| Login diário | 50 ◆, sobe até 150 ◆ no 7º dia seguido |
| Palpite certo na Arena Relâmpago | aposta × odd |
| Palpite de campeão no campeonato | aposta × odd acumulada |
| OC vence luta ranqueada | 30 ◆ + 10% do que o rival apostou |
| Conquistas (1ª vitória, 10 acertos seguidos, etc.) | 100 a 1.000 ◆ |

| Saída (sinks) | Valor |
|---|---|
| Margem da casa nas odds | 5% |
| Rolagens e buffs de OC | ver seção 5 |
| Pacotes de técnicas (gacha) | ver seção 5 |
| Inscrição de OC em campeonato | 200 ◆, que vão para o prêmio |
| Cosméticos | preço fixo |

Meta de saúde: um jogador ativo ganha uns 300 a 500 ◆ por dia, e um buff médio custa de 2 a 3 dias disso.

## 2. Arena Relâmpago (a cada 5 minutos)

- **Ciclo:**
  - minuto 0: o servidor sorteia dois personagens e uma **Condição de Arena**;
  - do minuto 0 ao 4: palpites abertos;
  - minuto 4: palpites fechados;
  - minuto 5: a luta é simulada e mostrada.
- **Odds:**
  - `p` é a chance de vitória, calculada com 500 simulações já com a condição aplicada;
  - odd = `0,95 / p`, limitada entre 1,05 e 15;
  - um azarão com 8% de chance paga 11,9×.
- **Limite de aposta:** 20% do saldo ou 1.000 ◆, o que for menor. Ninguém zera tudo numa rodada só.
- **Resultado no servidor:** o resultado sai de uma semente secreta do servidor. Se saísse de um cálculo no navegador, daria para descobrir o vencedor antes.

## 3. Arena às cegas (contra quem decora os valores)

Esconder Tellus, Aether e Hexis sozinho não basta, porque quem decorou os valores continua com vantagem. São três camadas:

1. **Ficha às cegas:** mostra nome, universo, uma descrição curta e as técnicas mais conhecidas. Não mostra números, tier nem posição no ranking.
2. **Condição de Arena:** um modificador sorteado por rodada muda as chances. Exemplos:
   - "Campo de supressão": Aether −25%;
   - "Arena estreita": esquivas −30%;
   - "Luta longa": regeneração em dobro;
   - "Primeiro golpe": quem age primeiro ganha +15% de dano.

   Assim o favorito de ontem pode ser o azarão de hoje.
3. **Melhor forma:** cada personagem ganha um ajuste diário de −4% a +4%, sorteado no servidor. A ficha mostra só uma pista: "em boa forma", "forma normal" ou "fora de forma".

Quem conhece bem os personagens continua tendo vantagem, mas não certeza.

## 4. Explicação automática do resultado

A explicação é gerada a partir do que a simulação realmente usou, nunca inventada depois. O gerador recebe:

- chance de cada lado antes da luta e quanto ela foi surpreendente (`1 − p` do vencedor);
- vantagens de base: Tellus (corpo e dano físico), Aether (energia e técnicas), Hexis;
- velocidade: ações extras e atordoamentos;
- técnicas decisivas: as que causaram mais dano e o golpe final;
- condições, leis e transformações que ativaram;
- o efeito da Condição de Arena e da forma do lutador;
- sorte: críticos e esquivas acima ou abaixo do esperado.

Exemplo de saída:

> **Jake venceu (tinha 14% de chance).**
> Goku era mais forte em energia e dano, mas a Condição "Arena estreita" cortou suas esquivas e Jake acertou 3 críticos, contra uma média esperada de 1.
>
> | Fator | Vantagem |
> |---|---|
> | Potência ofensiva | Goku |
> | Resistência física | Jake |
> | Condição de Arena | Jake |
> | Sorte (críticos) | Jake |

## 5. OCs: criação, gacha e evolução

### 5.1 Rolagens de atributo (só durante a criação)

| Item | Custo | Efeito |
|---|---|---|
| Rolagem simples | 50 ◆ | sorteia 1 atributo (Durabilidade, Força, Velocidade, Aura…) de 1 a 100 |
| Rolagem com piso | 150 ◆ | igual, com mínimo 60 |
| Rerrolar tudo | 400 ◆ | refaz a ficha inteira |

**Garantia (pity):** a cada 10 rolagens sem resultado 85 ou mais, a próxima é garantida em 85 ou mais.

### 5.2 Buffs (depois de criado)

- +5% num atributo.
- O custo cresce: 300, 450, 675… (×1,5 a cada nível).
- Teto de +25% por atributo.

### 5.3 Pacotes de técnicas (gacha)

| Raridade | Chance |
|---|---|
| Comum | 70% |
| Rara | 22% |
| Épica | 7% |
| Lendária | 1% |

- Um pacote custa 120 ◆.
- Uma Lendária é garantida em até 50 pacotes.
- Técnicas repetidas viram Fragmentos de volta (30% do valor).

### 5.4 Ligas (para o pay-to-win ter limite)

- O Hexis final do OC (base + buffs + técnicas) define a liga: Bronze, Prata, Ouro, Mítica.
- Lutas ranqueadas acontecem só dentro da mesma liga. Comprar poder sobe o OC de liga, não o põe contra iniciantes.
- OCs nunca entram nas comparações oficiais nem no ranking de personagens oficiais.

## 6. Campeonato com apostas

- **Palpite de campeão** antes do sorteio da chave. A odd é o produto das odds de cada fase: alto risco, alto retorno. Um campeão improvável numa chave de 16 pode pagar 50× ou mais.
- **Palpite por confronto** no modo Assistir, antes de cada luta.
- **Inscrever um OC:** custa 200 ◆. O prêmio é o total das inscrições, dividido assim:

  | Colocação | Parte do prêmio |
  |---|---|
  | 1º | 60% |
  | 2º | 25% |
  | Semifinalistas | 7,5% cada |

## 7. Ranking de usuários e temporadas

- **Temporadas de 30 dias.**
- **Pontuação de palpites:** o ranking pontua palpites, não saldo, para quem tem mais moedas não dominar. Cada acerto vale `1 − p`, então acertar um azarão vale muito mais.
- **Prêmios de fim de temporada:** cosméticos exclusivos (moldura, título) e uma porcentagem de ◆.
- **Rankings separados:** "Melhores palpiteiros", "OCs mais vitoriosos" e "Maior zebra acertada".

## 8. Loja

| Categoria | Exemplos | Preço |
|---|---|---|
| Cosméticos de OC | molduras, auras, efeitos de golpe, poses | 200–2.000 ◆ |
| Treinamento | buffs, especialização, redistribuição de pontos | ver 5.2 |
| Gacha | rolagens, pacotes de técnicas | ver 5.1 e 5.3 |
| Colecionáveis | cartas de personagens, emblemas de universo | 100–800 ◆ |
| Perfil | banner, cor do nome, título | 150–1.500 ◆ |

## 9. O que precisa existir no back-end (Supabase)

- **Login:** o usuário cria a conta. As tabelas são `perfis` (saldo, sequência de login, temporada) e `transacoes` (histórico de toda entrada e saída).
- **Arena Relâmpago:** `rodadas` (personagens, condição, semente, resultado) e `palpites`.
- **OCs:** `ocs`, `oc_itens` e `itens_loja`.
- **Regras de segurança:** os clientes só leem. Tudo que mexe em ◆ é uma função no servidor (`apostar`, `rolar`, `comprar`, `resgatar_diario`).
- **Rodadas automáticas:** um agendador (`pg_cron`) ou uma Edge Function abre e resolve as rodadas.

## 10. Ordem sugerida

1. Login, carteira, login diário e histórico de ◆.
2. Arena Relâmpago com ficha às cegas, Condição de Arena e explicação automática.
3. Ranking de palpiteiros e temporadas.
4. Criador de OC com rolagens, buffs e ligas.
5. Loja e gacha de técnicas.
6. Campeonato com apostas e inscrição de OCs.
