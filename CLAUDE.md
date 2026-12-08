# Protocolo da sessão

## Quando o usuário disser `continuar`

Não investigar nem implementar a fatia na sessão principal. Executar direto:

1. Ler `BACKLOG.md` e pegar a **primeira fatia Refinada (não `(PAUSADA)`)** (ou a que estiver em andamento).
2. Despachar **um** subagente `implementador` com o id do item e o caminho absoluto de `BACKLOG.md`, mais o estado parcial já existente nos arquivos que a fatia nomeia.
3. Aguardar o relatório do subagente, revisar o resultado, atualizar o status da fatia no `BACKLOG.md` e só então passar para a próxima.
4. Uma fatia por subagente. Não misturar fatias nem antecipar a fase 1.

Se o subagente devolver uma decisão de design em aberto, a sessão decide pela padrão e registra
`Decidido (pela sessão, por padrão): <decisão>, <motivo curto>`; só arquitetura sobe ao usuário.

## Perguntas ao usuário

- O usuário define **arquitetura**; o resto é decisão da sessão.
- Minúcia de código — nome, formato, caminho, string, endereço, versão de dado, layout de
  arquivo — nunca vira pergunta: decide pela padrão e registra no item ou no commit.
- Arquitetura já está definida neste arquivo e no `PLANO.md`: só pergunte quando a decisão
  contrariar o que está escrito ou abrir caminho de desenho novo.
- O usuário revisa e corrige; decisão menor errada se corrige em commit, não em pergunta.

## Regras do projeto

- Lema: **“Fidelidade com adaptabilidade configurável.”** A fidelidade ainda
  não está fechada; nada não original entra no caminho clássico e nenhuma
  adaptação nova é implementada enquanto isso.
- O modo 1986 (clássico) é a referência e não pode regredir.
- Todo comportamento do port precisa ser provado na origem (decompilação e
  captura do DOSBox) **antes** de implementar. Não implementar “como acha que
  tem que ser”; se a origem não comprova, não entra.
- Ordem: 1986 fiel e jogável de ponta a ponta → 1990 → 1992, cada versão
  individual e aprovada pelo usuário; só então hot swap; só então a fase de adaptações
  (adaptações como 1×/2×/4×, widescreen, paletas, arte IA, i18n).
- Toda mudança valida com o runner headless e `build/f10c/compare_f10c.py`
  → `PASS`; o 1986 não pode regredir.
- Não usar WebFetch; downloads apenas com `curl`.
- Não publicar nem distribuir binários, imagens, assets ou textos extraídos do jogo original.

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
