# 1990 — inventário das telas BMP

> Interno. Não publicar as imagens. Este arquivo só descreve nomes/telas.

Os 21 `CARMENnn.BMP` são 320×200, 8 bpp, 256 cores, `BI_RLE8`.
Todos trazem a barra de menu no topo (`Game Options Acme Dossiers`).

| Arquivo | Observação visual |
|---|---|
| `CARMEN01` | fundo preto + personagem pequeno; provável quadro de introdução/animação |
| `CARMEN02` | idem, outro quadro |
| `CARMEN03` | idem |
| `CARMEN04` | idem |
| `CARMEN05` | idem |
| `CARMEN06` | tela de título: cartões-postais, lupa e logo “Where in the World is Carmen Sandiego?” |
| `CARMEN07` | preto + personagem à esquerda; provável quadro de introdução |
| `CARMEN08` | sala/escritório com caixa de texto; provável ACME/dossiê |
| `CARMEN09` | preto + personagem + texto; provável diálogo |
| `CARMEN10` | vista de cidade (colinas/casas) + botões SEE/DEPART/?/CRIME |
| `CARMEN11` | interior/sala com caixa de texto; provável terminal/dossiê |
| `CARMEN12` | vista de cidade (Reykjavik) + botões |
| `CARMEN13` | vista de cidade (montanhas/água) + botões |
| `CARMEN14` | vista de cidade (igreja) + botões |
| `CARMEN15` | vista de cidade (mesquita/templo) + botões |
| `CARMEN16` | vista de cidade (casa) + botões |
| `CARMEN17` | preto + caixa de texto; provável diálogo/terminal |
| `CARMEN18` | vista de cidade (templo) + botões |
| `CARMEN19` | vista de cidade (água) + botões |
| `CARMEN20` | vista de cidade (cavaleiro) + botões |
| `CARMEN21` | vista de cidade (montanha nevada) + botões |

## Leitura

- As telas de cidade (10, 12–16, 18–21) são **exemplos estáticos** de 9 cidades
  diferentes; a ilustração por cidade continua vindo de `CITIES.DAT` (registro
  2), não do BMP.
- As telas escuras (1–5, 7, 9, 17) parecem quadros de introdução/diálogo ou
  fundos de animação; precisam de captura em sequência para confirmar ordem e
  uso.
- A barra de menu é comum a todas e deve ser desenhada uma vez no port.
- A tela de título é `CARMEN06`; as telas de interior (`CARMEN08`/`11`) são as
  candidatas a ACME/dossiê/terminal.

## Próximo

Mapear cada BMP para um estado do fluxo 1990 (título, cidade, viagem,
investigate, mandado, desfecho) com captura DOSBox em sequência, quando a UI
1990 começar.
