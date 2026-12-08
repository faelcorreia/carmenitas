# Telas BMP 1990 — não versionadas

A versão Enhanced VGA traz 21 telas em `assets/originals/1990/`. Este
diretório recebe a versão decodificada (PNG) delas, para inspeção e para o
pack 1990.

## Arquivos esperados

```
CARMEN01.BMP   CARMEN02.BMP   CARMEN03.BMP
CARMEN04.BMP   CARMEN05.BMP   CARMEN06.BMP
CARMEN07.BMP   CARMEN08.BMP   CARMEN09.BMP
CARMEN10.BMP   CARMEN11.BMP   CARMEN12.BMP
CARMEN13.BMP   CARMEN14.BMP   CARMEN15.BMP
CARMEN16.BMP   CARMEN17.BMP   CARMEN18.BMP
CARMEN19.BMP   CARMEN20.BMP   CARMEN21.BMP
```

Total: 21 telas. O nome decodificado correspondente é `carmen01.png` …
`carmen21.png`; o pack guarda cada uma como `screens/carmenNN.png.bin`.

## Regenerar

```sh
python3 -I tools/decode_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out assets/extracted/1990/bmp --resources
```

Os BMPs originais **não** são copiados para cá; permanecem somente em
`assets/originals/1990/`. Nada aqui é versionado nem publicado.

> Nota de fase 2: enquanto o layout de UI 1990 está em análise, os derivados
> de BMP também são gravados em `build/1990/bmp/`. A consolidação nesta pasta
> acontece quando o trabalho de UI fechar.
