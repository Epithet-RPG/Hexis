# Auditoria de interface do Hexis (redline review)

Site: index.html (HTML + CSS + JS em um arquivo), GitHub Pages.
Intocável: paleta e gradiente mítico, hexagrama deitado, fontes (Geist, Geist Mono, VT323 nos números), hexágonos, a ordem das seções, a interface em português.

## Fase 0: linguagem existente

| Item | O que existe | Coerência |
|---|---|---|
| Cores | `--bg #08080a`, `--s1 #101013`, `--s2 #16161b` (superfícies) · `--ink #ededf0` (texto) · `--mute #8d8d99` (secundário) · `--dim #5f5f6b` (terciário) · `--t #ff4757` (Tellus) · `--a #4c7dff` (Aether) · `--p #c58bff` e `--pg` (Hexis) · `--gold #e7c25a` (Leis) · `--line` 8% e `--line2` 15% (bordas) | Coerente. Cada cor tem uma função. |
| Contraste | `--mute` sobre o fundo: cerca de 6:1 (passa) · `--dim` sobre o fundo: cerca de 3,1:1 (**falha** em texto, usado em 12 lugares) | Inconsistente |
| Tipografia | 32 tamanhos diferentes (9 a 62px), entre eles 10 / 10,5 / 11 / 11,5 / 12 / 12,5 / 13 / 13,5 / 14 / 14,5 / 15 / 15,5 | **Inconsistente.** Os meios-pixels não formam escala. |
| Escala derivada (proposta) | 11 · 12 · 13 · 14 · 16 · 18 · 20 · 24 · 30 · 40+ (títulos ficam como estão) | É o subconjunto que já domina o uso. |
| Espaçamento | Os mais usados: 4, 6, 8, 10, 12, 14, 16, 18, 20, 24. Há valores soltos: 5, 7, 9, 11, 13, 15, 22, 26 | Quase coerente. Base de 2px. |
| Raios | 20 variações. Dominam 6, 10, 12, 14, 99 (pílula). Soltos: 5, 7, 9, 18, 20, 22, 24, 28 | Inconsistente |
| Sombras | 21 sombras, a maioria brilho colorido do personagem (`--fc`) | É identidade (aura do personagem). Fica. |
| Pontos de quebra | 480, 520, 560, 620, 700, 820, 860, 899, 900 | Muitos, mas funcionam. Não vale mexer. |
| Estados | foco visível em 8 regras; `.gin:focus` e `.tag` tiram o outline e compensam com borda ou fundo; `prefers-reduced-motion` respeitado | Bom |

## Fase 1 e 2: achados e plano

Severidade: P0 quebra o uso · P1 piora a percepção · P2 acabamento.

| id | sev | local | evidência | correção | risco |
|---|---|---|---|---|---|
| E1 | P0 | `.ogrid` (Opinião) | Em 360px a página rola para o lado: o documento fica com 376px, porque os cartões têm mínimo de 360px | `minmax(min(360px,100%),1fr)` | nenhum |
| C1 | P1 | `tagPills()` | Regressão minha: toda etiqueta de condição recebe a classe `c-feito`, e todos os ícones de condição ficam ciano | aplicar `c-feito` só quando for Feito | nenhum |
| C2 | P1 | `--dim` em texto (12 lugares: `.lk`, `.tn` etc.) | Contraste de 3,1:1, abaixo de 4,5 | `--dim` de `#5f5f6b` para `#7a7a86` (cerca de 4,6:1); ainda abaixo de `--mute` | baixo: muda só o tom terciário |
| U1 | P1 | Comparar e Batalha × Personagens | O mesmo conceito (Pura/Completa) tem dois controles diferentes (segmentado e switch), e cada página guarda o seu estado | Usar o switch nas três páginas e guardar um estado só (`hxPure`) | médio: mexe em três handlers |
| U2 | P1 | Personagens | A descrição da página, a barra de passos ("1 Escolha o lutador do Lado A · 2 Depois, o Lado B") e o placeholder dizem a mesma coisa três vezes | Encurtar a descrição para uma frase; manter a barra de passos; placeholder curto ("Nome, obra, Lei ou tier") | baixo |
| U3 | P1 | Batalha | "Aperte 'Simular luta'" aparece duas vezes (na arena e no registro) | Manter o da arena; o registro vazio fica só com o título | nenhum |
| U4 | P1 | Início, cartão Hexis | O texto diz "Corpo e energia juntos, mais as condições", mas a régua principal agora é a Pura | "Corpo e energia juntos, na mesma régua para todos." | nenhum |
| U5 | P2 | Personagens, mobile | Os 7 chips de ordenação ocupam 3 linhas em 360px | Rolagem horizontal numa linha só no mobile (`flex-wrap:nowrap; overflow-x:auto`) | baixo |
| T1 | P2 | CSS inteiro | Meios-pixels de fonte (10,5 / 11,5 / 12,5 / 13,5 / 14,5 / 15,5): 39 ocorrências | Arredondar para o inteiro mais próximo da escala derivada | baixo, visual quase igual |
| D1 | P2 | raios | Raios soltos (5, 7, 9, 18, 22, 28) em elementos irmãos dos de 6, 10, 12, 14 | Arredondar para 6, 10, 12 ou 14 conforme o tamanho do elemento | baixo |
| A1 | P2 | `.tag` | Alvos de toque de 30px em mobile (centenas em Personagens) | `min-height:36px` só abaixo de 620px | baixo: os cartões crescem uns pixels |
| A2 | P2 | `.tag:focus-visible` | O outline é removido e só o fundo muda, um sinal fraco para teclado | Manter o fundo e adicionar `outline:2px solid var(--tc)` | nenhum |

### Telas menores e celular (testado em 1024×640, 375×667 e 360×780)

Em 1024×640 nada estoura nem é cortado, e o Início cabe na primeira tela. Os achados são todos no celular:

| id | sev | local | evidência | correção | status |
|---|---|---|---|---|---|
| R1 | P2 | menu no celular | O menu rola para o lado e o item da esquerda some cortado embaixo do logo, sem degradê (só a direita tinha) | Degradê nas duas bordas | feito (passe 1) |
| R2 | P1 | Batalha no celular | "Simular luta" fica em 905px numa tela de 667px: é preciso rolar além dos dois cartões e da arena | Uma barra fixa embaixo foi testada e **desfeita**: ela ocupava três linhas, um quarto da tela. A correção certa é compactar os cartões dos lutadores no celular (lado a lado, menores), e isso é maior que o plano | precisa de aprovação |
| R3 | P2 | Início no celular | A arte ocupava a largura inteira (cerca de 340px) e empurrava os cartões de Tellus, Aether e Hexis | Arte limitada a 220px abaixo de 560px | feito (passe 1) |
| R4 | P2 | Comparar no celular | Cada cartão de lutador tem cerca de 400px de altura; os hexágonos só aparecem na terceira tela | Mesma solução de R2 (cartão compacto no celular) | precisa de aprovação |
| R5 | P2 | descrições de página no celular | Batalha, Campeonato e Criar abrem com 4 a 5 linhas de texto antes do conteúdo | Encurtar no passe de copy (junto com U2) | no passe 3 |

### Fora do plano (é gosto ou é identidade)

- O gradiente roxo e rosa e o brilho dos personagens: aparecem no checklist, mas são a identidade aprovada.
- A numeração 1·2·3 do "Como funciona": aqui ela descreve passos reais, então não é decorativa.
- Os três cartões com ícone no Início (Tellus, Aether, Hexis): são o conteúdo central, não enfeite.
- Os pontos de quebra: são muitos, mas nada quebra além de E1.
- Técnicas, Ranking e Campeonato: limpos, sem achados.

### Ordem de execução

Espaçamento (E1, U5) → cor (C1, C2) → copy (U2, U3, U4) → tipografia (T1) → layout (U1) → detalhe (D1) → acessibilidade (A1, A2).

## Andamento

- Passe 1 (espaçamento e responsivo): E1, U5, R1 e R3 feitos.
- Pedido do cliente: o tipo de luta virou uma caixa própria e única (switch Pura/Completa com "?" que abre a explicação), igual em Comparar (ao lado de Tellus e Aether), Batalha e Personagens, com um estado só para o site todo. Isso resolve U1.
- Copy: descrições de todas as páginas reduzidas a uma frase; o sublinhado pontilhado com asterisco saiu do texto corrido (o termo continua clicável, sublinha só no hover); a nota do Comparar aponta para o glossário. Resolve U2, U3, U4 e R5.
- Pendentes: C1, C2 (cor), T1 (tipografia), D1 (detalhe), A1, A2 (acessibilidade), R2 e R4 (cartões compactos no celular).
- Cor: C1 (cada condição volta a ter a própria cor) e C2 (`--dim` #7a7a86, cerca de 4,6:1) feitos.
- Tipografia: T1 feito (39 tamanhos em meio-pixel arredondados para a escala).
- Detalhe: D1 feito (17 raios soltos normalizados para 6, 10, 16 ou 20; o raio da arte do início ficou).
- Acessibilidade: A1 (etiquetas com 36px no celular) e A2 (contorno de foco nas etiquetas) feitos.
- Celular: R2 e R4 feitos. Lutadores compactos e etiquetas numa linha só. Na Batalha, os botões vêm logo abaixo dos lutadores (só abaixo de 620px), e "Simular luta" aparece na primeira tela. No Comparar, os hexágonos começam no fim da primeira tela, em vez da terceira.
- Verificação: nenhum estouro horizontal em 360, 375, 768 e 1440 nas 9 páginas; o console só tem avisos da prévia local.

### Revisão de HUD e consistência (dez/2026)
- Lutas de Campeonato ao vivo e replay da Arena Relâmpago em velocidade fixa 1x (`SPD1`, igual ao "Normal" da Batalha), sem aceleração.
- VS unificado na fonte pixel com o gradiente do site (Batalha, Início, Campeonato, Relâmpago); nomes de confronto em pixel também na Relâmpago.
- Arena: painel de status aparece só durante a luta; antes dela ficam só os lutadores (o painel vazio repetia Vida/Energia dos cartões). Nome sob o avatar some quando o painel aparece (não repete). Rótulo "Arena" removido.
- Celular: painéis dos lutadores lado a lado e compactos.
- Campeonato: seletor Rápido/Assistir ao lado de "Começar campeonato".
- Verificado: sem overflow horizontal em 360/768/1440 nas 10 páginas; sem erros de console do site.
