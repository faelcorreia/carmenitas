# Assets locais — não versionados

Esta pasta guarda material que **nunca entra no git**: os arquivos originais do
usuário e a arte/dados extraídos deles. A separação existe para deixar claro o
que é cópia do jogo e o que é derivado pela ferramenta, e para que nenhum dos
dois seja confundido com código publicável.

```
assets/
├── originals/    # cópia do usuário, somente consulta
│   ├── 1986/
│   ├── 1986-wiwics/   # segunda cópia idêntica da versão 1986
│   ├── 1990/
│   └── 1992/
└── extracted/    # arte e dados produzidos a partir dos originais
    ├── 1986/
    ├── 1990/
    └── 1992/
```

## Regras

- Só `README.md` e os `manifest.json` de procedência são versionados. Todo o
  resto é ignorado pelo `.gitignore`.
- `originals/` é entrada somente leitura: nenhum script escreve nela.
- `extracted/` é saída derivada: pode ser apagada e regenerada a partir dos
  originais, mas também não é versionada (só os READMEs entram).
- O pack consumido pelo Godot é gerado em `godot/assets/generated*/`, também
  ignorado (ver os READMEs dessas pastas).
- Os nomes e hashes esperados de cada versão ficam nos READMEs e nos
  `manifest.json` de `originals/<ano>/`, sem copiar nenhum byte do jogo.

## Onde colocar os arquivos

Copie a própria cópia do jogo para `assets/originals/<ano>/` seguindo o README
da versão. O conversor recebe esse diretório por `--source` (ou pelos
equivalentes de áudio) e escreve o pack em `godot/assets/generated*/`.

Nada nesta pasta é publicado, redistribuído ou usado como substituto do jogo
original. Ver `PUBLISHING.md`.
