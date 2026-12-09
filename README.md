<p align="center">
  <img src="docs/brand/logo.svg" alt="Carmenitas" width="360">
</p>

# Carmenitas

Projeto educativo, sem fins lucrativos, de estudo de programação a partir dos
saudosos jogos de detetive de Carmen Sandiego: o clássico de 1986, o enhanced de
1990 e o deluxe de 1992. O objetivo é reproduzir o funcionamento da época com
fidelidade, incluindo as funções de geração aleatória (RNG) que produzem casos,
suspeitos, pistas e viagens.

Carmenitas é um projeto independente. Não é afiliado, patrocinado nem endossado
pelos titulares de "Carmen Sandiego". A marca e os assets originais pertencem a
eles. O repositório não distribui imagens, sons, binários, código decompilado
nem capturas dos jogos originais.

## O que é

O repositório contém um port em Godot do jogo e as ferramentas que convertem a
**cópia do usuário** dos arquivos originais em um pacote de dados local. O
binário publicado é único por plataforma e lê uma pasta `data/` ao lado de si
mesmo. Sem essa pasta, o jogo não tem os dados da versão e mostra apenas a tela
inicial de apoio.

O modo 1986 é a referência de fidelidade. O 1990 caminha para um modo próprio e
completo. O 1992 ainda não é um modo de jogo. A ordem de trabalho é sempre
1986, depois 1990, depois 1992.

## Propósito educativo e preservação

O projeto existe para estudar engenharia de software, engenharia reversa
responsável, arquitetura de jogos e preservação de comportamento. Ele não
redistribui o jogo original e não serve como substituto dele. Quem quiser jogar
precisa da própria cópia legal dos arquivos DOS e das ferramentas deste
repositório para montar o pacote `data/`.

O estudo é feito a partir de observação e análise estática do binário, com
registro do que foi provado na origem. Nada entra no port por suposição: se o
comportamento não foi confirmado, ele também não foi implementado. Os detalhes
técnicos ficam em `reference/` e `docs/rea-workflow.md`.

## Estado atual

| Área | Estado |
|---|---|
| Motor | Godot 4.7.2, GDScript tipado, núcleo determinístico sem dependência de tempo real. |
| Versão 1986 (clássico) | Jogável de ponta a ponta: título, sign-on, caso, viagem, investigação, mandado, prisão e desfecho. É a referência de fidelidade e não pode regredir. |
| Versão 1990 (enhanced) | Shell com splash, intro (quadros 1600 do ladrão/trio e cartaz ACME 2200–2500), sign-on, cidade com os ícones 1004–1008 nos quatro botões, viagem, mandado, dossiês, menus Game (About/New/Save/Quit), Options (Sound/Joystick), retomada de save no sign-on (pergunta no papel, Yes restaura e apaga o save, No apaga e segue o caso novo; captura `probe43`, G8), desfecho com textos do EXE 1990 e geometria do timeout (papel/jaula 1630); sucesso/promoção/Carmen vêm da decompilação. A interação fina do G7 foi provada no DOSBox (foco inicial, setas de menu/popup, Left/Right do CRIME e roster com Ctrl-D). Os dados de caso 1990 usam o LCG de 32 bits, a lista alfabética de cidades, o grafo de viagem de `FBF6` e a ordem cidade→tesouro→suspeito, validados por dumps do debugger do DOSBox, e a ordem completa da pista (categoria com retry, fonte, atributo e papel) está ligada; o balão de fala longo (fórmula `146 - (6 + 10n)`) e o corpo fixo 1407 do grupo 1400 estão provados (G15); a trava do retry ainda é `[unk]`; os draws do mandado seguem a medição de 250 por COMPUTE (125 quadros da cue 217) e o filtro de layout `F31E` está implementado em `MapLabelLayout1990`, e o 1986 continua no LCG16. O item 19 fechou o G10 para os ícones dos botões, o grupo 1600 e as fachadas ACME; as armas 1500 e a arte 1601–1629 têm uso provado na perseguição/desfecho; a transição de investigação e os quadros 1631/1632 do ramo de prisão estão implementados, a manchete é desenhada no painel direito e 2002–2005 são cintilações do splash (2002–2005 provados em `probe30`). É jogável de ponta a ponta; a viagem usa a fórmula 1990 provada (`min((|dx|+|dy|+1)/40+2, 7)`, `FUN_0000_ecc2`), e os scripts da perseguição foram decodificados (60 Hz), restando `[unk]` o header/hotspot e os opcodes `0x80`/`0x90`, documentados em `reference/1990/`; a validação final passou em 1474 testes Godot e 110 Python, com `compare_f10c` PASS, e a aprovação fica para depois de fechar essas lacunas. |
| Versão 1992 (deluxe) | Ainda não é um modo de jogo; aparece no menu como indisponível. A pesquisa inicial mapeou os containers, os 45 países, os 20 vilões, o LCG32 e o grafo de 45 nós; a Fatia 0 gera um pack de modelo (JSON, ignorado) com 45 locais, a lista alfabética, 20 vilões e metadados de desfechos/capangas/perigos/áudio, sem asset binário e sem ligar o menu. O plano de fatias está em `reference/1992/` e o inventário em `docs/1992-inventario.md`. |
| Menu inicial | Implementado: menu DOS 320x200 em preto e vermelho, com as três versões. As hotkeys aparecem no rodapé e o 1992 fica indisponível. |
| Dados externos | Os packs ficam em `data/1986/` e `data/1990/` ao lado do executável. O modo de desenvolvimento usa `godot/assets/generated*` como fallback. |
| Testes Godot | 1435 passed, 0 failed no runner headless. A contagem muda conforme o projeto evolui. |
| Testes Python | 122 OK nos testes das ferramentas. A contagem muda conforme o projeto evolui. |
| Release | CI pronto em `.github/workflows/release.yml` para Linux e Windows em binário único; a primeira release depende de uma tag `v*`. |
| Hot swap | Pesquisa concluída em [docs/hot-swap.md](docs/hot-swap.md): o hot swap fiel entre as três versões é inviável. O menu inicial é a escolha. |

A pesquisa de hot swap comparou o estado lógico, o RNG, a viagem, as tabelas de
pista e o conteúdo das três versões. O 1986 e o 1990 compartilham o modelo de
caso, mas não as regras nem o conteúdo; o 1992 ainda não tem lógica de caso
provada. Por isso não existe hot swap fiel. Entre 1986 e 1990 só caberia um
modo comparativo com perdas declaradas, fora do escopo atual. A decisão de
produto é o menu inicial escolhendo uma versão.

## Versões

### 1986, clássico

É o modo de referência e o único fechado de ponta a ponta. Usa a lógica do
binário original, incluindo o gerador LCG16, o relógio do caso, o mandado, as
pistas, o grafo de viagens e os ranks. A arte é CGA 320x200 com a geometria do
original.

### 1990, enhanced

Tem telas, fontes, paletas e dados próprios. O shell já cobre sign-on, cidade,
viagem, mandado e parte do desfecho, mas ainda faltam capturas e ajustes de
fidelidade para ser um modo completo. Os arquivos de áudio e imagem são
convertidos da cópia do usuário com as ferramentas do repositório.

### 1992, deluxe

Os formatos e o áudio já foram analisados, mas o jogo ainda não é um modo
jogável. No menu inicial, a opção 1992 fica indisponível até existir um modo
completo e fiel.

## Como jogar a release

1. Baixe o binário da sua plataforma em GitHub Releases.
2. Coloque o executável em uma pasta de sua escolha.
3. Crie a pasta `data/` ao lado do executável, com os packs que você gerou:
   `data/1986/`, `data/1990/` e `data/1992/`.
4. Abra o executável. O menu inicial lista as três versões; as que não tiverem
   dados ou ainda não existirem aparecem como indisponíveis.

A release contém apenas o binário. Ela nunca inclui `data/`, assets originais
ou qualquer material derivado dos jogos. O formato da pasta está em
[data/README.md](data/README.md).

## Como gerar `data/` com a própria cópia

O usuário precisa da própria cópia dos arquivos DOS. Coloque-os em
`assets/originals/1986/`, `assets/originals/1990/` ou `assets/originals/1992/`
conforme o README de cada versão em `assets/originals/`. As ferramentas leem
essa pasta e escrevem o pack; nada é enviado para a rede.

Requisitos: Python 3 com Pillow (`python3 -m pip install pillow`).

### 1986

```sh
python3 -I tools/build_resource_pack.py \
  --source assets/originals/1986 \
  --out data/1986
```

O pack reúne as 30 cidades, as ilustrações, os recursos de `CARMEN.DAT`, os
textos e, quando `CARMEN.EXE` está presente, a fonte, as tabelas do caso e os
sons PC speaker. O conversor está descrito em [tools/README.md](tools/README.md).

### 1990

Copie os arquivos da versão enhanced para `assets/originals/1990/`, descompacte
a imagem do executável e gere o pack:

```sh
python3 -I tools/unpack_carmen_enhanced.py
python3 -I tools/build_resource_pack_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out data/1990
```

O pack 1990 traz as 30 cidades, as 21 telas, as paletas por cidade, os recursos
de interface, as fontes e as tabelas de texto.

### 1992

Ainda não existe um pack jogável para 1992. O áudio já pode ser decodificado
para estudo, mas o modo de jogo não está pronto, então não há `data/1992/` a
gerar para jogar.

## Controles e hotkeys

| Tecla | Ação |
|---|---|
| F11 ou Alt+Enter | Alterna tela cheia. |
| Ctrl+Q | Sai do jogo. |
| Esc | Fecha a tela atual. No menu inicial, sai do jogo. |
| F10 | Volta ao menu inicial. |
| Setas ou W/S | Navegam pelo menu. |
| Enter ou Espaço | Confirmam a opção do menu. |
| 1, 2, 3 | Escolhem diretamente a versão no menu inicial. |

As hotkeys também aparecem como instruções no rodapé do menu inicial, que é a
primeira tela e não cobre a partida. Não existe HUD ou dica permanente sobre o
jogo.

No jogo, as setas ou W/S também navegam pelas opções de tela, Enter ou Espaço
confirmam e Esc fecha a tela. Ctrl+S alterna o som.

## Arquitetura e testes

O jogo vive em `godot/`: o núcleo determinístico fica em `src/core/`, a
apresentação em `src/app/` e o carregamento dos packs em `src/assets/`. As
ferramentas de conversão ficam em `tools/`, os testes Python em `tests/` e a
documentação técnica em `docs/`. Os detalhes de estrutura e de execução estão
em `godot/README.md`.

Rodar o jogo:

```sh
godot --path godot
```

Rodar os testes Godot:

```sh
godot --headless --path godot --script res://tests/run_tests.gd
```

O runner imprime `PASS`/`FAIL` por verificação e termina com
`RESULT: N passed, M failed`. Ele sai com código 0 quando tudo passa.

Rodar os testes Python:

```sh
for f in tests/test_*.py; do python3 -I "$f" || exit 1; done
```

Os testes das ferramentas usam fixtures sintéticas e não precisam de arquivos
do jogo. Os números atuais estão na seção de estado e podem mudar.

## Contribuir

A branch `main` é protegida e só recebe mudanças por pull request. Nunca faça
push direto nela.

Antes de abrir o PR:

1. Atualize a seção "Estado atual" deste README.
2. Rode os testes Godot e Python.
3. Confirme que nenhum asset original, binário ou captura entrou no commit.
4. Deixe a última linha da mensagem de commit como `AI Generated`.

O fluxo completo e o checklist estão em [CONTRIBUTING.md](CONTRIBUTING.md).

## Licença e aviso legal

O código original deste projeto é licenciado sob a MIT License. Veja
[LICENSE](LICENSE). A licença cobre apenas o código escrito para o Carmenitas.
Ela não cobre assets, marcas, dados ou obras de terceiros, incluindo os jogos
originais de Carmen Sandiego.

Carmenitas não é afiliado nem endossado pelos titulares de "Carmen Sandiego".
A marca, os personagens e os assets originais pertencem a eles. O projeto é
educativo e sem fins lucrativos, e o usuário precisa da própria cópia do jogo
para gerar os dados. Veja [NOTICE](NOTICE).

## Documentação

- [godot/README.md](godot/README.md): arquitetura do port, execução, saves, áudio e export.
- [docs/hot-swap.md](docs/hot-swap.md): pesquisa de viabilidade do hot swap.
- [reference/1992/README.md](reference/1992/README.md): pesquisa inicial do Deluxe 1992 e plano de fatias.
- [docs/1992-inventario.md](docs/1992-inventario.md): inventário dos containers e bancos do 1992.
- [docs/release.md](docs/release.md): fluxo de CI e de release.
- [docs/rea-workflow.md](docs/rea-workflow.md): engenharia reversa com REA.
- [PLANO.md](PLANO.md): norte, fases e ordem de trabalho.
- [PUBLISHING.md](PUBLISHING.md): fronteira do que pode ser publicado.
- [CONTRIBUTING.md](CONTRIBUTING.md): fluxo de contribuição.
- [data/README.md](data/README.md): layout da pasta de dados.
- [LICENSE](LICENSE) e [NOTICE](NOTICE): licença do código e avisos legais.
