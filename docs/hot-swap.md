# Hot swap entre 1986, 1990 e 1992

## Resumo

**Veredito: (c) para o hot swap com fidelidade entre as três versões.** O 1986
e o 1990 compartilham o modelo de caso, mas não o RNG, a viagem, as tabelas de
pista e boa parte do conteúdo. O 1990 já é um modo jogável de ponta a ponta,
com LCG32, grafo, pistas e conteúdo próprios, mas ainda tem lacunas de
fidelidade (geometria/tempo exata dos scripts da perseguição, a regra dos
draws do mandado e o efeito de `F31E` em seeds não amostrados). O 1992 não é
modo de jogo e usa outra geração de dados, sem lógica de caso provada. A
variante **(b)** só se sustenta como modo comparativo com perdas declaradas
entre 1986 e 1990, em ponto estável. A recomendação continua
sendo o **menu inicial** escolhendo uma das três versões.

## Tabela comparativa

Legenda: **provado** = há evidência no binário, nos vetores dourados ou na
captura; **inferência** = conclusão provável, sem prova funcional; **lacuna** =
não foi analisado ou não foi provado.

| Aspecto | 1986 (CGA) | 1990 (VGA enhanced) | 1992 (deluxe) |
|---|---|---|---|
| Estado lógico do caso | 30 cidades, 10 suspeitos, 5 atributos de mandado, 3 pistas + esconderijo, relógio, grafo de viagem, RNG LCG16. **Provado** (`reference/f11-vectors.md`, `godot/src/core/`). | Mesmo modelo de cidade/suspeito/mandado/pistas/relógio/grafo. RNG próprio de 32 bits, fórmula de horas de viagem própria (provada em `FUN_0000_ecc2`), tabelas de pista próprias. **Modelo e maioria das regras provados; restam os scripts da perseguição, os draws do mandado e `F31E`.** | Sem lógica de caso decompilada. Os dados estão em outra família (`COUNTRY.DAT`, `DANGER.DAT`, `ENDS.DAT`, `HENCH.DAT`). **Lacuna.** |
| Dados de conteúdo | 30 `.CIT` (455 registros) + `CARMEN.DAT` (73 registros) + `DETECTIV.DAT`/`HALLFAME.DAT`; cerca de 232 KB nos arquivos principais. | `CITIES.DAT` (486 registros) + `CARMEN.DAT` (180 registros) + 21 BMPs + 135 recursos de UI; cerca de 835 KB nos arquivos principais. | 10 DATs agrupados, 2.576 registros, registro de 11 bytes; `CARMEN.DAT` tem 10 grupos e `COUNTRY.DAT` tem 4 grupos (três de 46 registros e um de 228); cerca de 5,6 MB nos principais arquivos. **Estrutura provada; semântica em grande parte lacuna.** |
| UI | CGA 320×200, telas desenhadas no jogo, atalhos Ctrl (roster/Hall) e menu da cidade. | VGA 320×200, barra de menu global, três fontes proporcionais, sign-on no papel, quatro botões, SEE no cabeçalho, popup de investigar, computador in-place. | VGA, mas sem modo jogável e sem layout documentado. **Lacuna.** |
| Áudio | PC speaker, 9 cues + 6 entradas em grupos aleatórios. | MIDI (12 SMFs) + digital (17 chunks), 29 cues. | 5 DATs de áudio, 376 cues (`digi`, `ibm`, `midi`, `mt32`). **Formato provado; mapeamento de eventos parcial.** |
| RNG | LCG16: `state = ror16((state + 0x9248), 3)`, retorno de 16 bits. **Provado** (`deterministic_rng.gd`, F11). | LCG de 32 bits com `0x343FD`/`0x269EC3`, a mesma família do `rand()` do MSVC. **Provado** por decompilação e por dois dumps do debugger do DOSBox; implementado em `lcg32_1990.gd`. | A mesma sequência de instruções do LCG de 32 bits aparece na imagem; **inferência forte** de que usa a mesma família do 1990. Sem prova funcional. |
| Formato do container | Header de 6 bytes, trailer com `u16 count` + registros de 8 bytes; um `.CIT` por cidade. | Mesmo header/trailer, registros de 8 bytes; um `CITIES.DAT` com as 30 cidades. | Header de 6 bytes, trailer agrupado com tags de 4 bytes, registros de 11 bytes; 10 containers. |
| Situação no port | Jogável de ponta a ponta; é a referência. | Jogável de ponta a ponta; LCG32, grafo, pistas, movimento, relógio, conteúdo e fórmula de horas de viagem 1990 próprios. Tem a geometria/tempo exata dos scripts da perseguição, a regra dos draws do mandado e `F31E` em `[unk]`. | Só pack de áudio opcional; não é modo de jogo. |

## Evidências

Esta análise é leitura de código, de referência e dos packs gerados. Não houve
nova execução de DOSBox nem nova decompilação; para o 1992, a evidência é o
inventário já versionado mais uma inspeção somente-leitura da imagem
descompactada.

### Código do port

| Caminho | O que mostra |
|---|---|
| `godot/src/core/game_flow.gd` | `State`/`Screen`, o fluxo de telas e o `to_save_dict()`/`restore_from_save()` com o estado do caso e do motor. É o candidato natural a fronteira de um estado comum. |
| `godot/src/core/case_engine.gd` | `start_in_session()`, `_enter_city()`, `_move_suspect()`, `_generate_clues()`, `travel_to()`, `investigate()`, `snapshot()` e `to_save_dict()`. O estado do caso é índices + relógio + pistas + mandado + RNG. |
| `godot/src/core/travel_graph.gd` | Grafo de até 4 vizinhos e 4 saltos, construído uma vez por sessão. É independente da versão, mas é preenchido pelo RNG da sessão. |
| `godot/src/core/deterministic_rng.gd` e `classic_rng.gd` | LCG16 do 1986; o adaptador só expõe o contrato, não muda a sequência. |
| `godot/src/core/save_store.gd` | O save tem `variant` (`1986`/`1990`) e `SCHEMA_VERSION`; a validação recusa variante diferente. O esquema do caso é o mesmo. |
| `godot/src/app/main.gd` e `main_1990.gd` | Duas cascas separadas; cada uma cria o próprio `GameFlow` e carrega o próprio pack. |
| `godot/src/app/game_screen_1990.gd` | `_load_program_source()` e `_build_program_data()` confirmam que o 1990 ainda usa o `program.json` de 1986 para suspeitos, ranks e textos de apoio. `_start_flow()` chama `flow.start(SESSION_SEED, cities)` no modo clássico. |
| `godot/src/assets/resource_pack_1990.gd` | `case_city_data()` devolve `items`, `descriptions`, `available_clue_categories`, `clues` e o bloco `city` com `map_a`/`map_b` lidos de `map.x`/`map.y`; a fórmula de horas 1990 usa esse ponto. |
| `godot/project.godot` e `godot/src/app/boot_menu.gd` | A cena principal é o menu (`res://src/app/boot_menu.tscn`); `main.tscn` e `main_1990.tscn` são as cascas por versão. O menu já existe no working tree e mantém o 1992 desabilitado até existir modo. |

### Referência de engenharia reversa

| Caminho | O que mostra |
|---|---|
| `reference/f11-vectors.md` §1 e §5 | LCG16 do 1986, checkpoints, rota e horários dourados. A fórmula de viagem do 1986 é `|dx|+|dy|` sobre 50, mais 3 horas. |
| `reference/audio/README.md` (seção 1990) | O RNG do 1990 é o LCG de 32 bits `0x343FD`/`0x269EC3`; o áudio é MIDI + digital. |
| `reference/1990/README.md` §1 | O 1990 é o mesmo jogo com UI VGA: 133 strings iguais ao 1986, 30 cidades na mesma ordem e `CITIES.DAT` como merge dos 30 `.CIT` (ids `cidade*100 + registro`). |
| `reference/1990/README.md` §2 | O texto do 1990 foi reescrito e ganhou a 4.ª forma de pronome (`0x80..0x83`); o 1986 tinha três formas. |
| `reference/1990/ui-layout.md` §3.9 | A viagem do 1990 usa `min((|dx|+|dy|+1)/40 + 2, 7)` (`FUN_0000_ecc2`), não a fórmula Manhattan/50+3 do 1986. A tabela em `DS:0x1cdc` (`FUN_1000_0e3c`) é de limiares de rank, não de horas. |
| `reference/1990/ui-layout.md` §5.1 e §5.2 | O que reusar do núcleo 1986 e o que é específico do 1990 (layout, barra, sign-on no papel, SEE no cabeçalho, computador in-place, fontes, dossiers). |
| `reference/diffs-1986-1990.md` §6.1, §6.3, §7, §8 e §10 | Tamanhos, containers, gráficos, áudio e inventário do 1992. A §11 declara explicitamente que as diferenças de conteúdo entre as versões não foram afirmadas. |

### Packs gerados

Os packs em `godot/assets/generated/` e `godot/assets/generated-1990/` são
derivados e ignorados pelo git. A comparação abaixo foi feita por leitura
somente, confrontando os JSON de cidade dos dois packs:

| Comparação 1986 × 1990 | Resultado |
|---|---|
| Nomes e ordem das cidades | 30/30 iguais; o 1990 usa ids `100..129` na mesma ordem. |
| Descrições de cidade | 0/30 conjuntos iguais; 90 descrições de cada lado, todas diferentes. |
| Itens/tesouros | 5/30 conjuntos iguais; 40 dos 90 itens de 1986 não existem no conjunto 1990 da mesma cidade (e 40 dos 90 do 1990 não existem no 1986). |
| Categorias de pista disponíveis | 25/30 iguais; 5 cidades trocaram uma categoria (a categoria 5, Library, saiu; a 9, Palace, entrou). |
| Templates genéricos de pista | 12/12 iguais. |
| Papéis de testemunha | 11/12 listas iguais; uma lista foi reescrita. |
| Frases de pista “na cidade anterior” e “na cidade do suspeito” | Diferentes. |
| Tabela de frases de atributo | Diferente; a tabela de limiares 1990 foi extraída e é a transposta exata da 1986. |
| Nomes de local | 12/12 iguais, na mesma ordem (`locations.json`). |

Isso quantifica a afirmação da referência de que o modelo é o mesmo, mas o
conteúdo não: **o caso pode ser o mesmo, o texto e o item não são
necessariamente os mesmos**.

### 1992

| Caminho ou observação | O que mostra |
|---|---|
| `reference/diffs-1986-1990.md` §10.1 e §10.3 | 16 arquivos, 10 containers agrupados, 2.576 registros, grupos e contagens. |
| `reference/audio/README.md` (seção 1992) | 5 DATs de áudio, 376 cues, prioridade do lookup `DNS`, seleção por `CONFIG.DAT`/`SETUP.DAT`. |
| `reference/rea-evaluation.md` | Só a condição de `flight` foi analisada (`0x19A6A`); não há lógica de caso decompilada. |
| `build/deluxe-1992/CARMEN_UNPACKED.BIN` | Imagem descompactada usada na inspeção; não é versionada. |
| Inspeção da imagem (leitura somente) | A sequência `mov ax,0x43FD; mov dx,3; ... add 0x269EC3` aparece nas imagens (1990 por volta de `0x14002`; 1992 por volta de `0xD88D`): **inferência** de que o 1992 usa o mesmo LCG de 32 bits. |
| Inspeção da imagem (leitura somente) | Os rótulos de mandado que aparecem uma vez no 1986/1990 (`SEX`, `HOBBY`, `HAIR`, `FEATURE`, `AUTO`/`VEHICLE`, `READY.`) não aparecem como ASCII no 1992; podem estar em um grupo de texto dos DATs, que não foi extraído. **Lacuna.** |
| `CARMEN.DAT` do 1992 | Grupo `LLIV` com 20 registros; o 1986/1990 têm 10 suspeitos. A semântica do grupo não foi provada. **Sinal, não prova.** |
| `COUNTRY.DAT` do 1992 | Quatro grupos (três de 46 registros e um de 228); o nome sugere país, não cidade, mas a semântica não foi analisada. **Sinal, não prova.** |

## O que é comum

1. **O modelo do caso.** Cidade, suspeito, item, mandado de cinco atributos,
   três pistas, esconderijo, relógio, orçamento de movimentos, desfechos e
   ranks. O 1986 e o 1990 usam esse modelo; o port reusa `GameFlow`,
   `CaseEngine`, `GameClock`, `TravelGraph` e `SaveStore` para os dois.
2. **O índice das cidades.** As 30 cidades estão na mesma ordem alfabética; o
   1990 usa `100 + índice`. Isso permite mapear cidade por índice, não por
   nome.
3. **Os 10 suspeitos e os cinco atributos do mandado.** Os nomes e a ordem do
   dropdown de dossiers do 1990 coincidem com o `program.json` de 1986; os
   atributos do suspeito ainda não foram extraídos de forma independente do
   1990.
4. **Os 12 nomes de local** e a numeração de categoria `1..12`. O popup de
   investigar do 1990 usa a mesma estrutura de três locais.
5. **O formato de estado serializável.** `GameFlow.to_save_dict()` já carrega
   cidade, suspeito, item, mandado, pistas, esconderijo, relógio, movimentos,
   RNG, grafo e estado de tela. É uma base concreta para um `CaseState` comum.
6. **O framebuffer 320×200 e a máquina de estados** (título, sign-on,
   atribuição, cidade, viagem, investigar, mandado, desfecho, próximo caso).
7. **O save por variante.** O esquema é o mesmo; `variant` separa `1986` e
   `1990` e a validação recusa mistura.

## O que diverge

### RNG

O 1986 usa um LCG de 16 bits com `ror16(..., 3)` e addend `0x9248`. O 1990 usa
um LCG de 32 bits com `0x343FD`/`0x269EC3`. Não é o mesmo gerador, nem a mesma
largura de estado, nem a mesma sequência. Um estado de RNG de um não pode ser
reaproveitado no outro sem uma regra nova.

O port atual já separa os dois: `case_style = "1990"` liga o LCG32, o grafo
`build_1990` (algoritmo de `FBF6`), a lista alfabética de cidades, a ordem
cidade→tesouro→suspeito, o movimento com redraw, a pausa noturna e as pistas
1990. O `program.json` de 1986 ainda fornece suspeitos, ranks e o mandado; as
tabelas 1990 vêm do pack. A diferença de RNG continua sendo o bloqueio
principal do hot swap: não há conversão entre os estados de 16 e 32 bits.

### Viagem

O 1986 calcula horas por `|dx| + |dy|` sobre 50, mais 3. Os vetores dourados
da F11 confirmam a rota. O 1990 tem grafo próprio (`FBF6`) e fórmula própria
(`FUN_0000_ecc2`): `min((|dx|+|dy|+1)/40 + 2, 7)`, com divisão inteira. A
fórmula foi provada por decompilação e implementada; a tabela em `DS:0x1cdc`
que `FUN_1000_0e3c` percorre é de limiares de rank, não de horas de viagem. A
topologia do grafo 1990 já está implementada e validada por dois dumps do
debugger.

### Conteúdo

As descrições são todas diferentes; 40 dos 90 itens de 1986 não existem no 1990
da mesma cidade; 5 das 30 cidades têm categorias de pista diferentes; as
frases de pista “na cidade anterior” e “na cidade do suspeito” e a tabela de
atributos mudaram. Os templates genéricos e a maior parte dos papéis de
testemunha sobreviveram, o que mostra que a estrutura é compartilhada, mas o
conteúdo não é intercambiável.

Isso tem consequência direta para o hot swap: um caso de 1986 pode ter um item
que o 1990 não conhece naquela cidade. Pela escolha uniforme do motor, a
probabilidade de um caso de 1986 cair em um item sem correspondente 1990 é de
aproximadamente 44% (40/90). Ou o destino mostra o texto de origem — e aí não é
fiel ao 1990 —, ou re-sorteia o item — e aí o caso mudou.

### UI e áudio

O 1986 usa telas CGA e atalhos Ctrl; o 1990 tem barra de menu global, três
fontes proporcionais, sign-on no papel, SEE no cabeçalho, popup de investigar,
computador in-place e dossiers. O áudio é PC speaker no 1986 e MIDI/digital no
1990. Nada disso impede uma troca de tela em princípio, mas muda o que precisa
ser reconstruído e o que se perde no momento da troca.

### 1992

Além de não ser um modo de jogo, o 1992 tem outra geração de dados:
containers agrupados com tags, registros de 11 bytes, `COUNTRY.DAT`,
`DANGER.DAT`, `ENDS.DAT`, `HENCH.DAT`, 2.576 registros e 376 cues de áudio. Não
há `.CIT`/`CITIES.DAT`, não há índice de cidades extraído e não há lógica de
caso provada. A semântica dos grupos `LLIV` (20 registros) e dos 46 registros
de `COUNTRY.DAT` não foi analisada.

O único sinal de continuidade encontrado é que o EXE do 1992 ainda expõe os
nomes `DETECTIV.DAT` e `HALLFAME.DAT`, o que sugere a mesma família de
save/roster; isso não prova o modelo do caso. Não é possível afirmar que o
estado lógico do 1992 seja o mesmo; também não é possível negar. É uma lacuna,
não uma igualdade.

## O que significa “hot swap no momento exato”

### O estado necessário

O estado já serializável em `game_flow.to_save_dict()` e
`case_engine.to_save_dict()` contém quase tudo o que o caso precisa:

- **Fatos do caso:** `city_index`, `suspect_index`, `item_name`,
  `warrant_fields`, `warrant_suspect_index`, `clues[]` (categoria, local,
  texto, `role_index`), `hideout_location`, `moves_used`, `move_budget`,
  `investigation_hours`, `henchman_flag`, `outcome`, `solved_after`, ranks.
- **Relógio:** `clock_minutes` do motor e do fluxo.
- **Sessão:** `seed`, `case_number`, `adjacency`, `rng_state`, `rng_mode`.
- **Tela:** `state`, `screen`, `pages`, `page_index`, `outcome_pages`,
  `outcome_page_index`, índices de menu/viagem/mandado, mensagens.

Esse é o “estado abstrato comum” que o hot swap precisaria. Ele já existe como
save; o problema não é inventar o formato, é decidir o que é versão e o que é
caso.

### Reconstruir a tela da outra versão

Em princípio, sim: a casca de destino pode criar um `GameFlow`, configurar o
`program_data` e o `city_data_map` da versão de destino, e chamar
`restore_from_save()` com o estado mapeado. As duas cascas já desenham a partir
do `flow`, não de estado próprio. A troca de cidade por índice funciona porque
as 30 cidades estão na mesma ordem; o suspeito também casa por índice.

Mas `restore_from_save()` carrega o `city_description` e os textos das pistas
do documento. Se o estado vier do 1986, o 1990 desenha descrição e pistas de
1986. Para ser fiel ao 1990, seria preciso regenerar a descrição e as pistas
com as tabelas 1990 — o que consome RNG, pode escolher outra categoria e pode
não ter o local disponível nas 5 cidades que mudaram. Não há uma resposta
“certa” enquanto o 1990 não estiver fechado.

### O que se perde

| Perda | Motivo | Efeito |
|---|---|---|
| Paridade do próximo draw | RNG de 16 bits × 32 bits, com sequências diferentes | O destino precisa reiniciar o RNG com uma regra nova; o próximo suspeito/pista não é o que o original teria sorteado. |
| Texto de descrição, item e pista | Conteúdo reescrito; 40/90 itens sem correspondente | Ou mostra texto de origem (não fiel ao destino) ou regenera (o caso muda). |
| Categoria de pista | 5/30 cidades têm categorias diferentes | Uma pista de Library do 1986 pode não ter local no popup do 1990. |
| Modal e foco | `roster_open`, `hall_of_fame_open`, `roster_delete_*`, `sign_on_paper`, `outcome_stage`, `menu_open`, `focus_index`, `dossier_open`, `city_panel`, `map_result_kind` não estão no save | Trocar no meio de um modal perde o estado; a troca só é segura no hub da cidade. |
| Cursor, toque e teclado virtual | Estado da casca, não do fluxo | O cursor e o modo de toque recomeçam. |
| Animação e áudio | Tempo real e cue atual | A animação de voo/intro/desfecho para; o cue atual é cortado. |
| Save e roster | Variantes separadas | Não se deve gravar o save de uma variante na outra; o roster/Hall ativo precisa de uma decisão. |
| 1992 | Sem modo e sem modelo | Não há tela de destino para reconstruir. |

### O que se preserva

Se a troca for feita no hub da cidade e o estado for mapeado por índice,
preservam-se: cidade atual, suspeito, item (como texto), mandado, pistas (como
texto), esconderijo, relógio, movimentos, orçamento, desfecho e ranks. É o
“mesmo caso” no sentido de fatos, não no sentido de texto e RNG.

## Custo e risco de uma `GameState` única

**Custo baixo para 1986↔1990, se for só extração.** O estado já está em
`to_save_dict()`; separar `CaseFacts` (versão-neutro) de `VersionRuntime`
(RNG, textos, UI) é uma refatoração localizada, com testes de ida e volta. Não
é preciso reescrever o motor.

**Custo alto e mal definido para o 1992.** Não há modo, não há lógica de caso
decompilada e não há índice de cidades/países. Uma `GameState` única agora
seria uma aposta, não uma implementação fiel. O 1992 precisa primeiro existir
como modo individual.

**O peso não está no estado, está nos packs.** O estado do caso é alguns KB. Os
packs visuais gerados ficam em torno de 820 KB (1986) e 708 KB (1990); manter
os dois em memória é barato. O pack de áudio 1992 renderizado tem cerca de
39 MB e deve ser carregado sob demanda, não junto com o estado. “Memória
compartilhada” não exige carregar os três jogos inteiros: exige um estado comum
pequeno e um pack por versão.

**Riscos de fidelidade:**

1. **Nivelar por baixo.** A solução mais barata é fazer o 1990 usar o RNG, a
   fórmula de viagem e as tabelas de pista do 1986 — uma ponte que manteria o
   hot swap fácil e tornaria o 1990 infiel.
2. **Texto de origem no destino.** Carregar `city_description` e `clues[].text`
   no save faz o destino mostrar texto da outra versão. É visível e contraria a
   fidelidade de conteúdo.
3. **Regenerar no destino.** Regenerar resolve o texto, mas consome RNG e pode
   escolher categoria/local que o destino não oferece; o caso deixa de ser o
   mesmo.
4. **Itens sem correspondência.** 40/90 itens de 1986 não existem no 1990 da
   mesma cidade; não há como representar o caso sem carregar o texto de origem
   ou trocar o item.
5. **Modais e animações.** Trocar fora do hub pode deixar a tela de destino num
   estado que ela nunca teria (por exemplo, um modal aberto que não existe no
   outro shell).

**O que precisaria ser provado antes:**

- **Provado e implementado:** LCG32, semente (`INT 1A`), lista de cidades,
  grafo `FBF6`, fórmula de horas de viagem (`FUN_0000_ecc2`), ordem
  cidade→tesouro→suspeito, tabela de atributos 12×5, ordem da pista,
  esconderijo, movimento com redraw e pausa noturna.
- **Ainda falta no 1990:** a geometria/tempo exata dos scripts da perseguição
  (1500 e 1601–1629 têm uso provado e a transição está implementada), a regra
  dos draws do mandado (250 medidos em 125 iterações no DOSBox; depende da cue
  217/relógio de quadro) e o efeito de `F31E` em seeds não amostrados.
- **Hot swap:** mapeamento de itens/descrições entre as versões (ou regra
  declarada para itens sem correspondência), mapeamento de categorias nas 5
  cidades que mudaram e teste de ida e volta `1986 → 1990 → 1986`.
- **Para o 1992:** modo jogável, RNG, índice de cidades/países, semântica dos
  grupos e mapeamento de conteúdo. Sem isso, o 1992 fica no menu como
  indisponível.

## Harness de comparação

Comparar os ports entre si não é prova de fidelidade, mas é uma ferramenta
útil: um harness headless pode rodar o mesmo cenário nas cascas 1986/1990/1992
e comparar o estado serializado (`to_save_dict`), a tela renderizada e o log de
eventos. Isso acha inconsistências e regressões sem depender da pessoa jogar.
A referência de fidelidade continua sendo o DOSBox e a decompilação; o harness
serve para o modo comparativo e para o teste de ida e volta, não para declarar
que uma versão está fiel à outra. Para o 1992 ele só faz sentido depois de o
modo existir.

## Veredito

**(c) para o hot swap com fidelidade entre as três versões.** O 1992 não tem
evidência suficiente para entrar; o 1986 e o 1990 compartilham o modelo, mas
não o RNG, a viagem, as tabelas de pista e boa parte do conteúdo. O critério
do produto — “se o conteúdo ou a estrutura forem diferentes a ponto de quebrar
a fidelidade, fica o menu inicial” — é atingido: 40/90 itens, 0/30 descrições,
5/30 listas de categoria e um RNG diferente são incompatibilidade suficiente.
O 1990 já é jogável de ponta a ponta, mas ainda não está 100% fiel: a
aprovação do usuário fica para depois de fechar as lacunas de perseguição e
artes.

**(b) só como modo comparativo lossy.** É tecnicamente possível abrir o mesmo
caso nas duas cascas, no hub da cidade, carregando os fatos por índice e
mostrando o texto de origem. Isso não é hot swap fiel: é uma extensão
documentada, com perdas de RNG, texto e categoria. Se for oferecida, precisa
de flag, aviso e testes próprios; não pode ser o padrão nem ser confundida com
fidelidade.

## Decisão recomendada

### Agora

1. **Consolidar o menu inicial** (`boot_menu.gd`/`boot_menu.tscn`) como caminho
   oficial: 1986 e 1990 selecionáveis, 1992 indisponível até existir modo.
   Carregar só o pack da versão escolhida.
2. **Manter saves por variante** (`carmen-1986-*`, `carmen-1990-*`) e o F10
   para voltar ao menu. Não misturar perfil/caso entre variantes.
3. **Fechar o 1990 a 100% antes do 1992.** Ordem decidida pelo usuário: a
   viagem, já provada e implementada, seguida da geometria/tempo exata dos
   scripts da perseguição e da regra dos draws do mandado, antes de abrir o
   1992. O 1990 só é aprovado depois disso.
4. **Não implementar hot swap nem `GameState` única** enquanto o 1990 não
   estiver 100% e o 1992 não existir como modo. A camada comum agora
   solidificaria perdas conhecidas como se fossem arquitetura.

### Depois

1. Fechar o 1990 como modo individual 100% fiel e validar contra o DOSBox.
2. Só então abrir o **1992** como modo individual, com lógica de caso, RNG,
   dados e UI provados.
3. Se a pessoa quiser, prototipar o **modo comparativo 1986↔1990** atrás de
   flag: `CaseFacts` + `VersionRuntime`, troca só no hub, texto de origem
   marcado como extensão, RNG do destino reiniciado por regra documentada.
4. O hot swap fiel entre as três versões só é reconsiderado depois de os três
   modos existirem e serem aprovados.

### Condições para reabrir o hot swap

- O 1990 estiver 100% fiel e aprovado como modo individual, com RNG de 32
  bits, fórmula de viagem, tabela de atributos, pistas, artes e conteúdo
  próprios provados.
- Existir um `CaseState` separado de `VersionRuntime`, com teste de ida e volta
  e uma regra explícita para item/descrição/pista sem correspondência.
- A troca for restrita a pontos estáveis (hub da cidade, sem modal, animação
  ou áudio em curso) e o custo de reconstrução da tela estiver medido.
- Para incluir o 1992: ele existir como modo jogável fiel, com lógica de caso,
  RNG, índice de cidades/países e semântica dos grupos provados.
- A pessoa aceitar explicitamente que o hot swap é uma extensão: o RNG do
  destino reinicia e o texto pode vir da origem; sem essa aceitação, fica o
  menu.

## Lacunas e inferências

- **1990:** o RNG, a lista de cidades, o grafo, a ordem do caso, a tabela de
  atributos, a ordem da pista, o esconderijo, o movimento, o relógio e a
  fórmula de horas de viagem estão provados e implementados. Continuam `[unk]`
  a geometria/tempo exata dos scripts da perseguição, a regra dos draws do
  mandado e o efeito de `F31E` em seeds não amostrados (F31E pode rejeitar
  arestas e alterar topologia/draws). A tabela em `DS:0x1cdc` é de
  limiares de rank (`FUN_1000_0e3c`), não de viagem.
- **1990 no port:** a viagem usa a fórmula 1990 provada
  (`min((|dx|+|dy|+1)/40 + 2, 7)`); o texto, o item e as pistas já vêm das
  tabelas 1990. Não há mapeamento declarado de itens/descrições entre as
  versões.
- **1992:** não há lógica de caso decompilada. A conclusão de que o RNG é a
  mesma família do 1990 é **inferência** pela sequência de instruções, não
  prova funcional. A semântica de `LLIV` (20 registros), `COUNTRY.DAT` (quatro
  grupos: três de 46 registros e um de 228) e dos tags (`DNS`, `RCS`, `PAHS`,
  `LPHS`, `LRTS`, `TNOF`, `LLIV`, `SRUC`, `4TXT`, `OFNI`) não foi provada; os
  tags podem ser mnemônicos invertidos, mas isso também é inferência.
- **1992:** os rótulos de mandado não aparecem como ASCII na imagem
  descompactada; podem estar em um grupo de texto dos DATs, que não foi
  extraído. A ausência no EXE não prova ausência no jogo.
- **Comparação de conteúdo:** os números de descrições/itens/categorias vêm
  dos packs gerados a partir dos arquivos originais, não de uma nova captura
  do DOSBox. Eles refletem o que foi extraído; uma diferença de decodificação
  poderia mudar a contagem, mas não o fato de que o conteúdo foi reescrito.
- **Menu:** o menu já existe no working tree
  (`godot/src/app/boot_menu.gd`/`boot_menu.tscn`) com o 1992 desabilitado; este
  documento não altera código nem promete a consolidação da tela.
