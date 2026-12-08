# Arte e dados extraídos — não versionados

Saída derivada dos originais em [`../originals/`](../originals/README.md).
Pode ser apagada e regenerada; nunca entra no git.

```
extracted/
├── 1986/   # arte, textos, decompilação e capturas da versão CGA
├── 1990/   # imagem descompactada, BMPs decodificados e cidades enhanced
└── 1992/   # descompactação e artefatos da versão deluxe
```

## Separação

- `originals/` é a **entrada**: cópia do jogo, somente leitura.
- `extracted/` é a **saída**: PNGs decodificados, JSONs de cidade, strings,
  pseudocódigo e imagens descompactadas.
- `godot/assets/generated*/` é o **pack** consumido pelo jogo, em formato
  próprio do Godot.

Nada aqui é redistribuído. Só os READMEs são versionados; o restante é
ignorado pelo `.gitignore`. Os READMEs descrevem o conteúdo esperado sem
copiar os bytes.
