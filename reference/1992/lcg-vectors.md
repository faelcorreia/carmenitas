# Vetores de fórmula do LCG32 de 1992

> Vetores **de fórmula**, não de execução do original. Servem para testar a
> implementação do LCG32 e a função `rand(n)` sem depender de DOSBox, de uma
> semente real ou de assets. A semente de um caso novo do original ainda é
> lacuna (`reference/1992/README.md` §4.2).

Fórmula provada na imagem de 1992 (runtime `0xD3E:0x046E`, arquivo `0xD84E`):

```text
state = (state * 0x343FD + 0x269EC3) & 0xFFFFFFFF
rand(n) = high16(state) % (n + 1)
```

O estado inicial dos vetores abaixo é arbitrário. `rand3` = `rand(3)` (0..3),
`rand4` = `rand(4)` (0..4), `rand18` = `rand(0x12)` (0..18) e `rand44` =
`rand(0x2C)` (0..44).

## Semente `0x00000000`

| passo | state | high16 | rand3 | rand4 | rand18 | rand44 |
|---:|---|---:|---:|---:|---:|---:|
| 1 | `0x00269EC3` | `0x0026` | 2 | 3 | 0 | 38 |
| 2 | `0x1E278E7A` | `0x1E27` | 3 | 4 | 5 | 24 |
| 3 | `0xD2F65B55` | `0xD2F6` | 2 | 1 | 8 | 6 |
| 4 | `0x098520C4` | `0x0985` | 1 | 2 | 5 | 7 |
| 5 | `0xA2974C77` | `0xA297` | 3 | 3 | 13 | 43 |

## Semente `0x12345678`

| passo | state | high16 | rand3 | rand4 | rand18 | rand44 |
|---:|---|---:|---:|---:|---:|---:|
| 1 | `0xB3E97B5B` | `0xB3E9` | 1 | 2 | 1 | 22 |
| 2 | `0x5B3F58B2` | `0x5B3F` | 3 | 4 | 8 | 4 |
| 3 | `0xCC0DDCAD` | `0xCC0D` | 1 | 2 | 6 | 37 |
| 4 | `0xE0A1FCBC` | `0xE0A1` | 1 | 0 | 11 | 40 |
| 5 | `0x5B96988F` | `0x5B96` | 2 | 1 | 0 | 1 |

## Semente `0xDEADBEEF`

| passo | state | high16 | rand3 | rand4 | rand18 | rand44 |
|---:|---|---:|---:|---:|---:|---:|
| 1 | `0xC7A1DDF6` | `0xC7A1` | 1 | 0 | 14 | 30 |
| 2 | `0x42185CE1` | `0x4218` | 0 | 0 | 10 | 0 |
| 3 | `0xC92C4C20` | `0xC92C` | 0 | 0 | 10 | 20 |
| 4 | `0x4D3A3A63` | `0x4D3A` | 2 | 0 | 10 | 15 |
| 5 | `0x3F233B9A` | `0x3F23` | 3 | 3 | 13 | 8 |

## Uso no port

- Testar primeiro a atualização de estado (32 bits com máscara).
- Testar `rand(n)` como `high16 % (n+1)`, sem usar `rand()` da linguagem.
- Só depois acoplar os draws do caso (país, suspeito, tesouro, pistas), que
  têm ordem e intervalos próprios (`A64A`, `A882`, `A186`).
- Estes vetores não substituem as capturas do DOSBox para a semente e para a
  ordem real dos draws; são a base determinística da implementação.
