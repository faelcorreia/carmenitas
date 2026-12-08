# Cidades 1990 — não versionadas

Ilustrações e textos das 30 cidades da versão Enhanced VGA, decodificados de
`assets/originals/1990/CITIES.DAT` e da imagem
`assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin`.

## Conteúdo esperado

- 30 ilustrações (19 em modo 3 linear e 11 em modo 4 em colunas), uma por
  cidade;
- textos de descrição, itens e pistas por categoria;
- paleta de 16 cores por cidade, do registro `cidade*100+1` de `CITIES.DAT`.

O pack final em `godot/assets/generated-1990/` guarda as ilustrações como
`graphics/cities/<id>.png.bin` (`100`…`129`), os textos em `cities.json` e as
paletas em `palettes.json`.

## Regenerar

```sh
python3 -I tools/decode_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out assets/extracted/1990/cities --cities
```

Nada aqui é versionado nem publicado. O formato está documentado em
`reference/1990/` (fase 2).
