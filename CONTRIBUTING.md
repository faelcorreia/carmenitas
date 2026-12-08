# Como contribuir

O Carmenitas usa pull request para tudo. A branch `main` é protegida e não
recebe push direto, nem de quem tem permissão de escrita.

## Fluxo

1. Atualize a `main` local e crie uma branch curta a partir dela.
2. Faça a mudança em uma fatia pequena e coerente.
3. Atualize a seção "Estado atual" do `README.md` antes de commitar.
4. Rode os testes Godot e Python.
5. Abra um pull request para `main` e descreva o que mudou e o que foi validado.

Nunca faça `git push` direto na `main`. Nunca faça commit em uma branch de outra
pessoa sem combinar antes.

## Antes de commitar

Atualize o `README.md` no mesmo commit da mudança. A seção "Estado atual" é a
fonte pública do que funciona hoje, e ela precisa refletir o código que está
entrando. Se o número de testes mudou, ajuste o valor; a contagem é real e pode
variar.

A última linha da mensagem de commit é sempre:

```
AI Generated
```

## Validação

Rode os testes do Godot:

```sh
godot --headless --path godot --script res://tests/run_tests.gd
```

Rode os testes das ferramentas Python:

```sh
for f in tests/test_*.py; do python3 -I "$f" || exit 1; done
```

O PR só está pronto quando os dois passam. Se uma verificação falhar, corrija
antes de pedir revisão. Não desative teste para fazer o código passar.

## O que não entra

- Assets originais de imagem, som, texto ou dados dos jogos.
- Binários dos jogos originais.
- Código decompilado dos jogos originais.
- Capturas de tela, gravações ou prints dos jogos.
- Packs gerados com assets convertidos.
- Qualquer material que viole a fronteira descrita em `PUBLISHING.md`.

O conversor é publicável; a saída dele não é. Os testes das ferramentas usam
fixtures sintéticas e não dependem de arquivos do jogo.

## Escopo e estilo

- Código em inglês. Texto ao usuário passa por i18n, com pt-BR como principal.
- Documentação em pt-BR, técnico e direto.
- Nada de data, nome de pessoa ou metadado de autoria em documento ou
  comentário.
- Uma mudança por PR quando possível. Mudanças grandes devem ser divididas em
  fatias validadas.

## Checklist do PR

- [ ] A branch saiu da `main` atualizada.
- [ ] O `README.md` teve a seção "Estado atual" atualizada.
- [ ] Os testes Godot passam.
- [ ] Os testes Python passam.
- [ ] Nenhum asset, binário ou captura entrou no commit.
- [ ] A última linha da mensagem de commit é `AI Generated`.
- [ ] O PR explica o que mudou, por que mudou e como foi validado.
