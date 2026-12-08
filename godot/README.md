# Godot — port jogável

Port dos jogos de detetive de Carmen Sandiego em Godot 4.7.2. O app abre no menu
inicial estilo DOS e carrega uma das três versões conforme os dados disponíveis:
o clássico de 1986, o enhanced de 1990 ou o futuro deluxe de 1992. O núcleo é
determinístico (`RefCounted`), as telas usam CGA 320×200 com a geometria do
original, os saves são locais e o áudio vem dos packs opcionais. O repositório
não contém assets, textos ou binários do jogo original; sem o pacote, o menu
explica como colocar a pasta `data/` e o jogo não inventa dados.

## Requisitos

- Godot 4.7.2 (validado com `4.7.2.stable.arch_linux.ed1daf0bf`).
- Templates de export Web, Linux e Windows 4.7.2 em
  `~/.local/share/godot/export_templates/4.7.2.stable/`.

## Estrutura

```
godot/
├── project.godot          # menu inicial, autoload AppController, warnings-as-errors
├── export_presets.cfg     # presets "Web", "Linux" e "Windows Desktop"
├── src/core/              # RefCounted puro: RNG, relógio, caso, fluxo, saves, áudio
├── src/app/               # menu, SubViewport 320×200, tela do jogo, entrada, som
├── src/assets/            # loaders opcionais dos pacotes gerados
├── assets/generated/      # pacote 1986 (ignorado pelo git; opcional)
├── assets/generated-1990/ # pacote 1990 (ignorado pelo git; opcional)
└── tests/run_tests.gd     # runner headless com exit code
```

O núcleo (`src/core/`) não usa `Node`, não lê tempo real e recebe a seed
explicitamente. O app usa um `SubViewport` fixo de 320×200 exibido por um
`TextureRect` com filtro nearest, escala inteira e letterbox centralizado. O
menu inicial (`src/app/boot_menu.tscn`) desenha a tela DOS com uma fonte bitmap
5×7 própria, sem asset externo. `src/app/app_paths.gd` resolve os dados e
`src/app/app_controller.gd` (autoload) trata as hotkeys globais.

## Rodar

Da raiz do repositório:

```sh
godot --path godot
```

O app abre no menu inicial em 1152×648. Redimensionar (ou girar no celular)
recalcula a escala inteira e centraliza a tela 320×200. No desktop o mouse não
emula toque (`input_devices/pointing/emulate_touch_from_mouse=false`); o clique
é tratado como mouse e navega o jogo normalmente. O teclado gráfico adaptado do
sign-on só aparece após um toque real em tela sensível.

### Menu inicial

O menu é a primeira tela e lista as três versões: `1986 CLASSIC`, `1990
ENHANCED` e `1992 DELUXE`. Uma versão só fica habilitada quando o pack dela
existe; 1992 permanece `EM DESENVOLVIMENTO` desabilitado. Sem nenhum pack, o
menu mostra o aviso para colocar a pasta `data/` ao lado do executável e
continua exibindo as instruções de teclado.

No menu, ↑/↓ ou W/S navegam (pulando versões desabilitadas), Enter/Espaço
confirmam e 1/2/3 escolhem a versão diretamente. Esc sai do jogo. As hotkeys
globais aparecem instruídas no rodapé do menu, e **não** existe HUD nem dica
permanente sobre a tela do jogo.

| Tecla | Ação |
| --- | --- |
| F11 ou Alt+Enter | Alterna a tela cheia em qualquer tela. |
| Ctrl+Q | Sai do jogo imediatamente. |
| F10 | Volta ao menu inicial (sem efeito se já estiver nele). |
| Esc | Sai quando o menu está ativo; no jogo, mantém o comportamento atual. |

No jogo, as setas ou W/S também navegam pelas opções de tela, Enter/Espaço
confirmam e Esc fecha a tela atual. Ctrl+S alterna o som. O título, o sign-on, a
cidade e as telas clássicas seguem os controles do original.

## Testar

```sh
godot --headless --path godot --script res://tests/run_tests.gd
```

O runner imprime `PASS`/`FAIL` por verificação e termina com `RESULT: N passed,
M failed`. Exit code `0` quando tudo passa e `1` quando alguma verificação
falha. Cobre determinismo do RNG, relógio lógico, tipos do caso, escala
inteira (desktop, celular retrato/paisagem), resolução dos dados, hotkeys,
navegação do menu e smoke de carregamento das cenas.

## Dados externos (`data/`)

A release é um binário único por plataforma e não embute dados do jogo. O app
procura primeiro o pack ao lado do executável:

```
data/
├── 1986/manifest.json
├── 1990/manifest.json
└── 1992/manifest.json   # quando existir um modo 1992 jogável
```

`src/app/app_paths.gd` concentra a resolução. Se
`<pasta do executável>/data/<versão>/manifest.json` existir, ele é usado; caso
contrário, o app cai no pack de desenvolvimento em `res://assets/generated`
(1986) ou `res://assets/generated-1990` (1990). No editor e no export Web o
caminho `res://` é sempre o usado, porque não há uma pasta de executável nativa
ao lado. O layout e os comandos de geração estão em `data/README.md` na raiz do
repositório.

## Pacote de recursos (opcional)

As imagens e os dados do jogo não são versionados. A cópia do usuário vai em
`assets/originals/1986/` (ver `assets/README.md`); o conversor lê de lá e
escreve o pacote. Para carregá-lo, gere o pacote localmente:

```sh
python3 -I tools/build_resource_pack.py --source assets/originals/1986
```

O pacote vai para `godot/assets/generated/` (ignorado pelo git). O loader
`src/assets/resource_pack.gd` (`ResourcePack`) valida o `manifest.json`
(formato, tamanhos e SHA-256), carrega `data/index.json`/`data/resources.json`
e expõe cidades e recursos como `Texture2D`; as imagens são bytes PNG com
sufixo `.png.bin`, decodificados em memória. O sufixo `.bin` evita o
importador do editor e faz o export Web empacotar os bytes originais (veja
`include_filter` em `export_presets.cfg`).

Quando `godot/assets/generated/` não existe, o runner imprime `SKIP` na seção
`resource_pack` e os demais testes continuam passando. Detalhes de formato e
do conversor em `tools/README.md`.

### Pack 1990 (opcional)

O pack 1990 é separado (`assets/generated-1990/`) e usa outro loader,
`src/assets/resource_pack_1990.gd` (`ResourcePack1990`). Ele traz as 30
cidades (textos, itens, pistas, ilustrações e ponto de mapa), as 21 telas BMP,
as 30 paletas por cidade, os 135 recursos de UI do `CARMEN.DAT`, os 12 nomes
de local, as três fontes proporcionais (`fonts.json`: `small`, `body`,
`narrow`), as tabelas da testemunha (`clue_strings.json`: prefixos, respostas
genéricas, falas da cidade do suspeito, 36 papéis e frases de atributo), os
rótulos/mensagens do CRIME (`computer_strings.json`: SEX..VEHICLE, COMPUTE,
READY. e o resultado do mandado), os textos de roster/Hall (`strings.json`,
agora com `roster_title`, `roster_name/rank/cases`, `hall_title` e
`hall_empty` lidos do EXE), os rótulos do Options/Joystick
(`options_strings.json`: `Options`, `Sound`, `Joystick`, a mensagem e `Ok`) e
os textos do epílogo/desfecho com as palavras `One..Ten`
(`outcome_strings.json`: timeout, perseguição, sem mandado, suspeito errado,
sucesso/promoção e Carmen/Hall), a pergunta/avisos da retomada de save
(`resume_strings.json`: `0x1B6D7`, `0x1B71A`, `0x1B722`), a progressão de rank
1990 (`rank_thresholds.json`: `0,1,5,12,20,30`) e a tabela de atributos do caso
1990 (`attribute_thresholds.json`: 12 categorias x 5 atributos, transposta
exata da tabela 1986; ver `reference/1990/README.md` §5.10):

```sh
python3 -I tools/build_resource_pack_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out build/1990/pack
# copie build/1990/pack/ para godot/assets/generated-1990/ se quiser carregar no app
```

Sem o pack, o runner imprime `SKIP` na seção `resource_pack_1990`. Com ele,
os testes validam manifesto, hashes, 30 cidades, 21 telas, 30 paletas,
135 recursos, 12 locais e 3 fontes, além do carregamento de todas as texturas.

### Slice jogável 1990

O shell 1990 tem cena própria (`src/app/main_1990.tscn`), separada do 1986:

```sh
xvfb-run -a godot --path godot res://src/app/main_1990.tscn
```

Ele desenha a barra global, o título (`2101`), a cidade estática (Athens 100),
o painel de texto e os quatro botões com os ícones 1004–1008 (HIDE/SEE,
DEPART, ? e CRIME). O splash/intro usa o logo 2001, os quadros 1600 do ladrão
e do trio de policiais e o cartaz da ACME (fachada 2201/2301/2401/2501
escolhida pelo segundo do relógio), como em `probe15`/`probe2` (item 19). O
pack traz as três fontes bitmap 1990 (`small`, `body`, `narrow`); a barra usa
`body` com aceleradores vermelhos e a cidade usa `body`/`small`, medidos por
`src/core/bitmap_font_1990.gd`. O shell
também abre o roster/Hall pelo menu Acme, o dropdown Dossiers (10 vilões), o
Options (Sound alterna o check e o áudio 1990; Joystick mostra a caixa do
original) e o desfecho/página do próximo caso. Os saves usam `SaveStore` com
`variant = "1990"` (arquivos `carmen-1990-*`), separados do 1986; quando o
nome digitado tem um caso salvo, o sign-on pergunta a retomada no papel
(`probe43`): Yes restaura o caso e apaga o save, No apaga e segue o caso novo.
O caso 1990
usa o LCG de 32 bits (`src/core/lcg32_1990.gd`), o grafo de viagem de
`TravelGraphScript.build_1990`, a ordem cidade→tesouro→suspeito e a ordem
completa da pista (categoria/fonte/atributo/papel); os vetores do caso vêm
dos dumps do debugger do DOSBox e estão em `tests/run_tests.gd`
(`reference/1990/README.md` §5.11/§5.12).

Snapshot headless (estados: `splash`, `intro_thief`, `intro_cops`,
`intro_poster`, `title`, `sign_on`, `yesno`, `assignment`, `city`, `see`,
`query`, `witness`, `suspect`, `witness_capture`, `travel`, `warrant`,
`warrant_result`, `acme`, `roster`, `hall`, `dossiers`, `dossier_card`,
`options`, `options_sound_off`, `options_joystick`, `resume_prompt`,
`resume_yes`, `resume_no`, `resume_none`, `resume_error`, `outcome`,
`outcome_prompt`, `outcome_timeout`, `outcome_carmen`, `outcome_promotion`):

```sh
xvfb-run -a godot --path godot --script res://tests/snapshot_1990.gd \
  -- --out build/1990/ui/ui1990_city.png --state city
```

## Áudio

O áudio do original é sintetizado em tempo de execução a partir das notas
extraídas para `data/program.json` (seção `sounds`); nenhum arquivo de áudio
é versionado. O decoder puro fica em `src/core/pc_speaker.gd` e o board em
`src/app/sound_board.gd`.

O board começa **mudo** para respeitar a política de autoplay dos navegadores:
a primeira tecla ou toque libera o áudio e liga o som (o original começa
ligado). **Ctrl+S** alterna som on/off como no original e mostra
`Sound on.`/`Sound off.` no rodapé. Sem interação, nenhum player é iniciado.

Os grupos aleatórios `group_1`/`group_2` de `sounds.random_groups` tocam nos
call sites confirmados da investigação (cidade do suspeito e cidade que ele
acabou de deixar); a variante é escolhida por rotação local. `title_jingle`
não tem gatilho no port — os dois pontos do original dependem da introdução e
da sequência antes do desfecho, que o port não separa. Detalhes e endereços
em `reference/audio/README.md`.

Para inspecionar as cues reais sem abrir o jogo (grava WAVs sintetizados em
`build/audio/`, ignorado pelo git):

```sh
godot --headless --path godot --script res://tests/audio_demo.gd
```

O formato, os endereços do binário e as aproximações estão em
`reference/audio/README.md`.

### Pack 1990 (opcional)

A versão enhanced 1990 tem áudio em `MIDISND.DAT` (SMFs) e `DIGISND.DAT`
(samples ADPCM). O conversor decodifica os dois e grava WAVs já renderizados
em `assets/generated/audio-1990/` (ignorado), com `manifest.json` e SHA-256
por arquivo. Nenhum áudio do original é versionado.

```sh
python3 -I tools/build_resource_pack.py \
  --audio-1990-source assets/originals/1990
```

O pack é opcional e **não muda o padrão**:

- padrão: `carmen/audio_pack="1986"` em `project.godot` (PC speaker);
- 1990: `carmen/audio_pack="1990"`, ou `?audio_pack=1990` na URL do export
  Web;
- se o pack 1990 estiver ausente ou falhar na validação, `game_screen.gd`
  emite aviso e cai para o setup 1986.

O loader `src/core/audio_pack_1990.gd` valida formato/versão, caminhos,
SHA-256, RIFF/WAVE PCM 16 bits e canais antes de expor os cues. O
`SoundBoard` continua começando mudo e liberando na primeira interação;
Ctrl+S alterna som on/off. O export Web inclui o pack pelo `include_filter`
de `export_presets.cfg` quando ele existe.

Só as cues com call site confirmado tocam no pack 1990
(`key_beep`, `suspect_fled`, `failure` e o grupo `henchman`); as demais ficam
mudas em vez de receber um gatilho inventado. Detalhes, hashes e endereços em
`reference/audio/README.md`.

No shell 1990 (`main_1990`), o `SoundBoard` é criado com `setup_1990()` e o
menu Options > Sound liga/desliga a reprodução, como o check do original. O
estado vale para a sessão (não há persistência em `ACME.DAT`/`DESKTOPD.CFG`) e
o board continua mudo até a primeira interação. O caminho 1986 não foi
alterado.

### Pack 1992 (opcional)

A versão deluxe 1992 tem cinco DATs de áudio (`AUDIO.DAT`, `DIGISND.DAT`,
`IBM_SND.DAT`, `MIDISND.DAT`, `MT32SND.DAT`). O conversor decodifica todos e
grava 376 WAVs em `assets/generated/audio-1992/` (ignorado), com
`manifest.json`, SHA-256 por arquivo, 69 cenas `LSP` e a tabela de call sites
do binário. Nenhum áudio do original é versionado.

```sh
python3 -I tools/build_resource_pack.py \
  --audio-1992-source assets/originals/1992
```

- padrão continua `carmen/audio_pack="1986"`;
- 1992: `carmen/audio_pack="1992"`, ou `?audio_pack=1992` na URL do export
  Web;
- se o pack faltar ou falhar na validação, `game_screen.gd` avisa e cai para
  o setup 1986.

O loader `src/core/audio_pack_1992.gd` herda a validação estrita de
`audio_pack_1990.gd` (formato/versão, caminho relativo, SHA-256, RIFF/WAVE
PCM 16 bits) e lê a seção `scenes`. As cues são nomeadas pela origem
(`digi_0`, `ibm_0`, `midi_0`, `mt32_0`), sem aliases de port: a prioridade do
lookup `DNS\0` entre arquivos com o mesmo id não foi provada, então as portas
do port (`key_beep`, `flight` etc.) permanecem mudas no pack 1992 em vez de
receber um gatilho inventado. O manifest explica cada porta sem alias em
`unmapped_port_cues`. O `include_filter` de `export_presets.cfg` inclui os
dois packs quando existem. Detalhes, hashes e endereços em
`reference/audio/README.md`.

## Saves locais (F8)

Equivalente a `DETECTIV.DAT`/`HALLFAME.DAT`, em JSON versionado no `user://`:

```
user://saves/carmen-1986-detectiv.json   # roster + caso atual
user://saves/carmen-1986-hallfame.json   # HALLFAME (max. 28)
```

O prefixo `carmen-<variante>-` separa o modo classico 1986 de outras versoes
(enhanced/deluxe). O diretorio real e `SaveStore.DEFAULT_ROOT` e pode ser
trocado pela setting `carmen/saves/root` (o runner usa `user://f8_tests` para
nao tocar nos saves do app). Nenhum save de teste fica no repositorio.

### Schema (versao 4)

Documento `detectiv`:

```json
{
  "format": "carmen-sandiego-remake/detectiv",
  "version": 4,
  "variant": "1986",
  "port_version": "0.8.0",
  "roster": [{"name": "DETETIVE", "solved": 3}],
  "current_case": { "...": "estado do fluxo + caso_engine + rng_mode" },
  "settings": {"randomization": "classic"}
}
```

Documento `hallfame`:

```json
{
  "format": "carmen-sandiego-remake/hallfame",
  "version": 4,
  "variant": "1986",
  "port_version": "0.8.0",
  "entries": [{"name": "DETETIVE", "solved": 12}]
}
```

`format` e `version` identificam o schema; `variant` identifica a versao do
jogo e `port_version` a versao do port que gravou. O HALLFAME mantem a
semantica do F6: ao passar de 28, a entrada mais antiga e descartada.

O `current_case` guarda o estado do fluxo (`game_flow.gd`) e, aninhado, o do
motor (`case_engine.gd`): indices de cidade/suspeito, mandado, pistas,
esconderijo, relogio, desfecho, grafo de viagens, o **estado interno do RNG** e
o `rng_mode` usado (F14). Assim a retomada nao repete sorteios, recria o mesmo
gerador e continua exatamente do mesmo ponto.

### Carregar, retomar e gravar

```gdscript
var store = SaveStoreScript.new(SaveStoreScript.default_root(), "1986")
flow.attach_save_store(store)
flow.load_saved_profile()        # roster/HALLFAME no inicio/sign-on
flow.restore_saved_case(cities)  # retoma o current_case salvo, se houver
flow.save_current_case()         # grava fluxo + motor
```

O app carrega roster/HALLFAME em `game_screen.setup()` e grava depois de cada
desfecho e ao iniciar o proximo caso. O caso em andamento tambem e regravado
ao iniciar, viajar, investigar e computar o mandado. A retomada automatica
nao foi ligada ao fluxo classico; `game_screen.resume_saved_case()` expoe a
operacao para a UI decidir quando chamar.

### Exportar / importar

O bundle JSON contem os dois documentos sob `detective` e `hall_of_fame`, com
`format: "carmen-sandiego-remake/save-bundle"`:

```gdscript
store.export_profile("user://carmen-1986-bundle.json")
var imported = store.import_profile("user://carmen-1986-bundle.json")
```

### Corrupcao e migracao

Arquivo ausente = jogo novo (nao e erro). JSON invalido/truncado, `format`
desconhecido, `variant` divergente ou `version` desconhecida sao reportados em
`store.errors`; o carregamento devolve roster/HALLFAME vazios e o jogo segue,
regravando um save novo no proximo desfecho. As migracoes sao automaticas e o
documento e regravado na primeira carga bem-sucedida: v1 (legado: `case` em vez
de `current_case`, `names` em vez de `entries`, sem `variant`), v2 (estados de
xorshift viram LCG16) e v3 (ganha `settings.randomization` e `rng_mode`, ambos
`classic`). Saves v1/v2/v3 continuam aceitos.

Os testes F8 do runner cobrem round-trip, limite de 28, corrupcao, migracao,
export/import, separacao por variante e retomada deterministica:

```sh
godot --headless --path godot --script res://tests/run_tests.gd
```

No export Web, `user://` e persistido pelo armazenamento do navegador
(IndexedDB), entao os saves sobrevivem a recarregar a pagina.

## Randomização alternável (F14)

O perfil guarda `settings.randomization` (`classic` é o padrão). A tela de
opções adaptada (320×200/CGA, sem assets do original) só aparece no título e
é a única camada nova de UI; com ela fechada, os pixels das telas clássicas
são exatamente os mesmos (F10b/F10c).

| Modo | Algoritmo | Semente de sessão |
| --- | --- | --- |
| `classic` | LCG16 do binário 1986 (`deterministic_rng.gd`) | `randi() ^ ticks_usec ^ pid`, como antes |
| `alternate` | xorshift32 de 32 bits (`alternate_rng.gd`) | `Crypto.generate_random_bytes(4)` |

- O modo é fixado no início da sessão/caso e vale para o caso inteiro. Trocar
  na tela de opções (só disponível no título) afeta o próximo caso; o caso em
  andamento não muda de algoritmo.
- Seed explícita continua sendo API de replay/testes nos dois modos
  (`flow.start(seed, cities, modo)` / `game_screen.start_with_seed(seed, modo)`);
  ela não aparece na tela de opções. `main.start_game(seed)` força o modo
  clássico para preservar goldens e snapshots.
- O caso salvo registra `rng_mode` (no fluxo e no motor) para retomada fiel.
  Saves v3 continuam migrando, agora para o schema v4, e retomam no clássico.
- O modo clássico não depende da configuração: os vetores dourados da F11, o
  runner e os snapshots F10b/F10c continuam idênticos.

## Exportar Web

Debug:

```sh
mkdir -p build/web
godot --headless --path godot --export-debug "Web" ../build/web/index.html
```

Release:

```sh
mkdir -p build/web-release
godot --headless --path godot --export-release "Web" ../build/web-release/index.html
```

O Godot resolve o caminho de saída relativo ao diretório do projeto (`godot/`),
não ao CWD. Por isso `../build/web` grava na raiz do repositório. O comando
literal do backlog (`godot --headless --path godot --export-debug "Web"
build/web/index.html`) também funciona, mas grava em `godot/build/web/`; como
essa pasta fica dentro do projeto, um export seguinte tende a incluí-la no PCK.
Prefira o comando com `../build`.

`build/` é ignorado pelo `.gitignore`. Nenhum build é publicado.

## Exportar desktop

Os presets `Linux` e `Windows Desktop` geram um binário único por plataforma,
com `binary_format/embed_pck=true` e arquitetura `x86_64`. Eles excluem
`assets/generated*` e `data/` do PCK: a release não carrega dados do jogo. O
usuário coloca a pasta `data/` ao lado do executável.

```sh
mkdir -p build/linux build/windows
godot --headless --path godot --export-release "Linux" \
  ../build/linux/Carmenitas.x86_64
godot --headless --path godot --export-release "Windows Desktop" \
  ../build/windows/Carmenitas.exe
```

### Templates Web

O preset usa `variant/thread_support=false`; nesse modo o Godot procura
`web_nothreads_debug.zip` e `web_nothreads_release.zip`. Baixe o `.tpz` oficial
com `curl` (nunca WebFetch) e extraia só os templates Web:

```sh
curl -L --fail -o /tmp/Godot_v4.7.2-stable_export_templates.tpz \
  https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
unzip -o -j /tmp/Godot_v4.7.2-stable_export_templates.tpz \
  'templates/web_debug.zip' 'templates/web_release.zip' \
  'templates/web_nothreads_debug.zip' 'templates/web_nothreads_release.zip' \
  -d ~/.local/share/godot/export_templates/4.7.2.stable/
```

Não instale templates de outra versão.
