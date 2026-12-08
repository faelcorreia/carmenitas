# `.CIT` — dados das cidades (DOS 1986)

> **Uso interno / pesquisa.** Texto e gráficos extraídos do jogo original.
> Não redistribuir nem usar como substituto dos arquivos originais.

Gerado por `tools/extract_cit.py` a partir de `assets/originals/1986/*.CIT`.

```
assets/extracted/1986/cit/
├── index.json                 ← resumo das 30 cidades e totais
├── cities/<STem>.json         ← dados legíveis de uma cidade
└── graphics/<STEM>.bin        ← payload bruto do registro gráfico (com checksum removido)
```

## Formato do arquivo

```
u32  trailer_offset
u16  trailer_length
     área de registros (começa no offset 6)
     trailer em trailer_offset
```

Trailer:

```
u16  reservado (0)
u16  record_count
record_count × {
    u16 id
    u32 payload_offset
    u16 payload_length
}
```

Cada payload é seguido por **1 byte de checksum**: a soma de todos os bytes do
payload, módulo 256. O carregador em `0x1384f` (imagem descompactada) procura o
`id`, faz seek para `payload_offset`, lê `payload_length` bytes e confere o byte
seguinte contra a soma. Os registros ficam contíguos, em ordem de id.

### Registros

| id | conteúdo |
|---:|---|
| 1 | `u16 map_a`, `u16 map_b`, nome da cidade terminado em NUL |
| 2 | `u16 rows`, `u16 width_units`, `u16 stride`, dados gráficos comprimidos |
| 3 | descrições longas da cidade, separadas por NUL |
| 4 | itens/souvenires, separados por NUL |
| 100 | `u16 count` + `count` × `u16` ids de categorias de pista disponíveis |
| 101–112 | pistas da categoria `id - 100`, separadas por NUL |

`map_a` cresce para o sul (Oslo/Reykjavik = 1; Sydney/Buenos Aires = 80) e
`map_b` acompanha a longitude (Bangkok = 12, Londres = 188, Kathmandu = 258).
São coordenadas do mapa-múndi, não latitude/longitude em graus.

Nos templates de pista:

- `@1` = nome do suspeito;
- `@2` = provavelmente o valor/dinheiro trocado; a confirmar no código de
  geração de pistas.

Exemplo (`PARIS.CIT`, categoria 1):

```
@1 changed @2 money to francs.
```

### Contagem declarada × real

O primeiro `u16` de um registro de texto é a contagem declarada. Em todos os
arquivos ela bate com o número de strings, exceto `ROME.CIT` registro 3:
declara 2, mas contém 3 descrições. O extrator preserva as 3 e registra
`declared_count` separadamente.

## Gráficos

O registro 2 sempre começa com `a4 00 44 00 22 00`
(`rows=164`, `width_units=68`, `stride=34`), seguido de dados comprimidos.
Cada byte guarda 4 pixels CGA de 2 bits; a largura física é `4*stride` =
136 px. A compressão é uma variante PackBits: controle com sinal, `n>=0`
copia `n+1` literais e `n<0` repete o próximo byte `-n` vezes, até
`rows*stride` bytes. O payload bruto está em `graphics/<STEM>.bin`; as
imagens decodificadas estão em `assets/extracted/1986/graphics/cities/` (ver
`graphics/README.md`). O JSON também guarda o payload em base64 para manter
o arquivo autocontido, além de tamanho e SHA-256.

## Regenerar

```bash
cd <raiz do repositório>
python3 -I tools/extract_cit.py
```

O script valida trailer, offsets, contiguidade e checksum de todos os registros
e falha se algo divergir.
