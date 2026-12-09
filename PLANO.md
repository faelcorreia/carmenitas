# Plano: Carmenitas

> Documento interno de trabalho. O código-fonte decompilado, os dados e a arte
> extraídos do jogo original são apenas referência de pesquisa e não devem ser
> publicados nem redistribuídos. A fronteira do que pode ser publicado está em
> `PUBLISHING.md`: apenas o código Godot e os conversores de recursos.

## Norte

1. **Primeiro: o jogo tem que rodar.** Fidelidade ao original (lógica, telas,
   gráficos CGA, áudio) antes de qualquer reinvenção.
2. **Depois: adaptações incrementais.** Cada melhoria entra atrás de uma opção
   e não pode quebrar o modo clássico nem o que já funcionava.

## Decisão do revamp

- O menu inicial com as três versões (1986, 1990 e 1992) é a base do produto.
  Ele é estilo DOS, preto e vermelho, e abre antes de qualquer modo de jogo.
- O 1992 fica indisponível no menu até existir um modo jogável e fiel.
- A pesquisa de hot swap (`docs/hot-swap.md`) concluiu que o hot swap fiel entre
  as três versões é inviável: o modelo de caso é comum, mas RNG, viagem,
  tabelas de pista e conteúdo divergem, e o 1992 tem a lógica de caso apenas
  parcialmente provada. Prevalece o menu inicial escolhendo uma das três
  versões. Entre 1986 e 1990 só caberia um modo comparativo com perdas
  declaradas, fora do escopo.
- A release é produzida pelo CI do GitHub e leva apenas o binário por
  plataforma. A pasta `data/` (1986, 1990, 1992) fica ao lado do executável e é
  gerada pelo usuário com a própria cópia dos arquivos originais.
- Nenhum asset, binário, código decompilado ou captura dos jogos é publicado.
  A documentação e a marca usam apenas a logo original do projeto.

## Ordem decidida pelo usuário (02/11/2026)

Fidelidade antes de qualquer coisa; adaptação configurável só depois.

1. **1986 clássico sozinho**, aberto e jogado do começo ao fim até o usuário
   considerar **totalmente fiel ao original**.
2. **1990 enhanced sozinho**, idem (modo próprio, sem hot swap).
3. **1992 deluxe sozinho**, idem.
4. Só então **hot swap entre as três versões**.
5. Só então as **adaptações** (1×/2×/4×, widescreen, paletas, packs de arte,
   i18n etc.). O que já foi feito fora de hora (randomização alternativa,
   escala inteira) fica congelado e não recebe trabalho novo até esta etapa.

Estado real: o **1986** é o modo de referência, fechado de ponta a ponta. O
**1990** é um modo jogável de ponta a ponta, aprovado pela pessoa em
09/12/2026, com as lacunas de fidelidade documentadas em `reference/1990/`
(detalhes do VM/hotspot dos scripts da perseguição). O **1992** ainda não é um
modo de jogo e iniciou a Fatia 1 (LCG32, seletor sem repetição e draws de
startup, país, data, tesouro e suspeito); o grafo, as pistas e o mandado
dependem do layout de `OFNI`. Cada modo precisa da aprovação
individual do usuário antes do hot swap.

## Estado atual

| Área | Estado |
|---|---|
| Binário DOS | 1986 descompactado e analisado (131 funções decompiladas/renomeadas); 1990 enhanced descompactado e analisado. |
| Lógica de caso | 1986 com paridade total (F11): LCG16, grafo por sessão, relógio, mandado, pistas, desfechos e ranks, com vetores dourados e amostra no DOSBox. 1990 com LCG32, lista alfabética de cidades, grafo de `FBF6`, ordem cidade→tesouro→suspeito, movimento, relógio e pistas 1990 provados por decompilação/dumps; restam detalhes do VM/hotspot dos scripts da perseguição. |
| Dados de cidade | 30 `.CIT` extraídos para JSON; formato documentado. O pack 1990 traz 30 cidades, 21 telas, 30 paletas, 3 fontes e os blocos de texto do EXE. |
| Gráficos | **Decodificados.** 1986: 92 imagens únicas (30 cidades + 62 recursos únicos de `CARMEN.DAT`; 73 registros, com aliases). 1990: 135 recursos do `CARMEN.DAT`, 21 BMPs e o logo 2001 com stride corrigido. |
| Áudio | 1986 PC speaker decodificado (F7/F12); packs 1990 (F13a) e 1992 (F13b) opcionais decodificados e integrados; eventos 1992 sem prova documentados. |
| Versões | 1986 (referência), 1990 enhanced (modo jogável e aprovado) e 1992 deluxe (pack de modelo e núcleo headless inicial) em `assets/originals/`. |
| Port | Godot 4.7 jogável de ponta a ponta no 1986 e no 1990; telas do F5 com geometria exata (F10a–F10c; `PASS` do checker fica na F10d); saves v3 e saves 1990 separados; áudio 1990/1992 opcional. |

Stack decidida (31/10/2026): **Godot 4.7**, GDScript com tipagem estática,
export web e desktop, núcleo puro em scripts `RefCounted` (sem cena, sem tempo
real), `user://` para saves. A decisão anterior (TypeScript + Vite + Svelte 5)
foi descartada pelo usuário; a objeção registrada antes — wasm grande, startup
lento no celular, UI textual e teclado nativo — passa a ser um risco aceito a
monitorar no export web.

## Fase 0 — Jogo rodando (fidelidade)

Meta: fatia vertical jogável de ponta a ponta, em desktop e celular, sem APK.

Escopo:

- [ ] Scaffold Godot 4.7 + núcleo puro; orçamento de download pequeno no
      export web.
- [ ] Núcleo determinístico: RNG com seed, relógio do jogo, geração de caso,
      mandado, pistas, viagem, movimento do suspeito, prisão, ranks.
- [ ] Pacote de dados gerado a partir dos arquivos originais (interno):
      cidades, pistas, grafos de viagem, textos, manifest de assets.
- [ ] Decoders reutilizáveis: RLE/PackBits, cabeçalho de 6 bytes, `.CIT`,
      `CARMEN.DAT`; conversão para recursos Godot (PNG/atlas/`.tres`) em
      diretório ignorado pelo git.
- [ ] Render CGA 320×200, 2 bpp, paleta 1, escala inteira e nearest-neighbor.
- [ ] Telas: título → sign-on → cidade → computador de mandado → viagem →
      investigação → prisão → epílogo/rank.
- [ ] Entrada: teclado no desktop e toque no celular.
- [ ] Saves (`DETECTIV.DAT`/`HALLFAME.DAT` equivalentes) persistidos localmente.
- [ ] Áudio PC speaker (pode entrar depois da primeira fatia, ainda na fase 0).
- [ ] Critério de aceite: caso completo jogável, replay determinístico por
      seed, mesmo comportamento em desktop e mobile.

## Fase 1 — Adaptações (nesta ordem)

Todas opcionais, com o modo clássico sempre disponível.

1. **Densidade / resolução interna maior.** Pipeline aceita assets em
   múltiplos da geometria original (ex.: 2×, 4×). Escala inteira, sem
   suavização por padrão; filtro opcional. A lógica e as coordenadas não mudam.
2. **Widescreen com conteúdo expandido.** Imagens mais largas para preencher
   telas 16:9/20:9, com área segura e fallback letterbox. O enquadramento
   original continua sendo o padrão.
3. **Mais cores.** Paleta abstraída por asset/pack. O jogo mantém a paleta CGA
   como padrão; um conjunto colorido (inclusive arte gerada por IA) pode ser
   carregado como pack alternativo.
4. **Arte IA.** Conjunto alternativo de imagens no mesmo formato/geometria,
   versionado como pack. Nunca substitui os assets originais no modo clássico.
5. **Variação do suspeito no desfecho/prisão.** O boneco final nunca
   corresponde exatamente aos atributos do suspeito. Limitar a variação a um
   conjunto pequeno e explícito:
   - corpo feminino e corpo masculino;
   - cabelo saindo do chapéu;
   - cor dos olhos;
   - demais itens apenas se couberem nesse conjunto.
   Nada de geração procedural completa; é um conjunto fixo de peças.
6. **i18n nativo, mods, packs expandidos** de países/cidades/pistas e mais
   atributos de suspeito (itens já previstos no projeto original).

## Regras de não-regressão

- **Modo clássico é a referência.** Toda adaptação é um flag/pack; o caminho
  original permanece idêntico e testável.
- **Testes dourados:** vetores fixos para o decoder RLE, testes unitários do
  núcleo, snapshots de tela em 320×200 com seeds fixas (runner headless do
  Godot; smoke do export web).
- **Paridade A/B:** cada pack novo roda o mesmo caso e é comparado com o
  clássico (estado do jogo, não só pixels).
- **Dados versionados e validados por schema**; manifest de assets com hash.
- **CI:** testes headless + smoke de export antes de considerar uma etapa
  pronta.
- **Determinismo:** seeds explícitas em testes; nenhuma dependência de tempo
  real no núcleo.
- Nada de publicar código decompilado, assets ou textos do original.

## Próximos passos imediatos

0. Trabalho fatiado em `BACKLOG.md`; cada fatia é resolvida por um subagente
   `implementador`, uma por vez.
1. **Fechar a fidelidade do 1986** (modo único): auditar todas as telas contra
   as capturas do DOSBox e refazer as que ainda são adaptadas (viagem,
   investigate, mandado, desfecho/epílogo), sem acrescentar nada não original.
   O usuário testa o 1986 aberto sozinho e só fecha quando considerar
   totalmente fiel.
2. **1990 enhanced como modo individual fiel** (imagem descompactada, assets
   decodificados e modo jogável de ponta a ponta; faltam as lacunas listadas
   em `reference/1990/`).
3. **1992 deluxe como modo individual fiel.**
4. **Hot swap** entre as três versões.
5. **F9 — adaptações** só depois de 1–4; congelada até lá.
6. Limpeza pendente: tirar o path absoluto do manifest do pack 1986.

## Referências internas

- `reference/README.md` — binário, decompilação, lógica de caso.
- `assets/extracted/1986/graphics/README.md` — formato gráfico, RLE, paleta, blits,
  inventário de recursos.
- `assets/extracted/1986/cit/README.md` — formato dos arquivos de cidade.
- `tools/decode_graphics.py` — decoder e gerador dos PNGs.
