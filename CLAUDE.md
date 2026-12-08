# Protocolo da sessão

O projeto se chama Carmenitas. O código e os identificadores usam `carmenitas`
(ou `carmen` quando já é o prefixo existente); a documentação escreve
Carmenitas.

## Quando o usuário disser `continuar`

O backlog é controlado por `redemoinho backlog` e fica em
`backlog/backlog.jsonl`. Não edite o backlog à mão e não use o `BACKLOG.md`
legado como fonte.

1. Consulte o backlog com `redemoinho backlog` e pegue a primeira tarefa
   `ready` (ou a que já estiver reservada para esta sessão).
2. Respeite a reserva: uma tarefa por sessão, sem misturar fatias.
3. Despache um subagente para tarefa pequena e bem delimitada. Tarefa grande,
   ambígua ou que cruza muitos caminhos fica na sessão principal.
4. Aguarde o relatório, revise o resultado e marque a tarefa como concluída no
   backlog com `redemoinho backlog done`.

Se o subagente devolver uma decisão de desenho em aberto, a sessão decide pela
opção padrão e registra `Decidido (pela sessão, por padrão): <decisão>,
<motivo curto>`. Só arquitetura e segurança sobem ao usuário.

## Antes de commit e push

- Atualize a seção "Estado atual" do `README.md` no mesmo commit da mudança.
  Isso vale para toda evolução, sem exceção.
- Rode a validação aplicável e registre o resultado.
- A `main` é protegida: só entra por pull request. Nunca faça push direto nela.
- A última linha da mensagem de commit é `AI Generated`.

## Perguntas ao usuário

- O usuário define arquitetura e segurança; o resto é decisão da sessão.
- Minúcia de código, nome, caminho, formato, string e versão de dado nunca vira
  pergunta: decide pela padrão e registra no item ou no commit.
- Arquitetura já está definida neste arquivo, no `PLANO.md` e no estado
  canônico: só pergunte quando a decisão contrariar o que está escrito ou abrir
  caminho de desenho novo.
- O usuário revisa e corrige; decisão menor errada se corrige em commit.

## Regras do projeto

- Lema: **"Fidelidade com adaptabilidade configurável."** A fidelidade ainda
  não está fechada; nada não original entra no caminho clássico e nenhuma
  adaptação nova é implementada enquanto isso.
- O modo 1986 (clássico) é a referência e não pode regredir.
- Todo comportamento do port precisa ser provado na origem (decompilação e
  captura do DOSBox) **antes** de implementar. Não implementar "como acha que
  tem que ser"; se a origem não comprova, não entra.
- Ordem: 1986 fiel e jogável de ponta a ponta, depois 1990, depois 1992, cada
  versão individual e aprovada pelo usuário. Depois vêm as adaptações
  (1x/2x/4x, widescreen, paletas, arte IA, i18n).
- A pesquisa de hot swap (`docs/hot-swap.md`) concluiu que o hot swap fiel entre
  as três versões é inviável: o 1986 e o 1990 compartilham o modelo, não as
  regras nem o conteúdo, e o 1992 não tem lógica de caso provada. A escolha é o
  menu inicial com as três versões. Entre 1986 e 1990 só caberia um modo
  comparativo com perdas declaradas, fora do escopo. Não trate hot swap como
  recurso existente.
- O menu inicial é estilo DOS, preto e vermelho, e oferece as três versões. O
  1992 fica indisponível até existir um modo jogável.
- Toda mudança valida com o runner headless e `build/f10c/compare_f10c.py` ->
  `PASS`; o 1986 não pode regredir.
- Não usar WebFetch; downloads apenas com `curl`.

## Publicação e materiais

- Não publicar nem distribuir binários, imagens, assets, textos ou capturas
  extraídos do jogo original. A fronteira está em `PUBLISHING.md`.
- Nada de screenshot, print ou captura no `README.md` ou em `docs/`. A única
  imagem de marca é a logo original em `docs/brand/`.
- A release do CI leva somente o binário, nunca a pasta `data/` nem assets. O
  usuário gera `data/` com a própria cópia usando as ferramentas do
  repositório.
- O repositório não contém os binários estudados, código decompilado ou os
  assets originais.

## Engenharia reversa

- Perguntas sobre o binário original (endereço, call site, lógica, diff entre
  versões) começam pelo REA (`rea` >= 6.7.0 com provider `ghidra`), usando
  `--snapshot` e `--filter-output`/`--token-count`; o dossiê cru nunca entra no
  contexto.
- Imagens DOS flat base 0 entram no REA via `tools/mz_wrap.py`; o wrapper, os
  snapshots e o pseudocódigo ficam em `build/` e `assets/extracted/` e não são
  publicados nem versionados.
- Fallback manual (`objdump`/Ghidra direto) só quando o REA não cobrir o
  formato ou a pergunta.
- Comportamento em execução (PIT, DOSBox, capturas) continua no DOSBox; o REA
  não executa o alvo.
- Fluxo detalhado em `docs/rea-workflow.md`.
