# Pasta `data/` (dados do usuário)

O binário do Carmenitas é único por plataforma e não carrega os dados do jogo.
Ele lê uma pasta `data/` ao lado do próprio executável, com um subdiretório por
versão:

```
data/
├── 1986/
│   └── manifest.json
├── 1990/
│   └── manifest.json
└── 1992/            # ainda não existe um pack jogável
```

O app procura primeiro `data/<versão>/manifest.json` ao lado do executável. Se
não encontrar, usa o pack de desenvolvimento que fica em `godot/assets/`
(`res://assets/generated` para 1986 e `res://assets/generated-1990` para 1990);
no editor e no export Web, esse caminho `res://` é sempre o usado. O menu
inicial habilita a versão somente quando o pack correspondente existe; sem
nenhum pack, ele mostra a instrução para colocar a pasta `data/`.

Esta pasta não é versionada. Os arquivos gerados aqui são dados do usuário e
nunca entram no repositório, na release ou em qualquer build publicado.

## Gerar os packs

É preciso ter a própria cópia dos arquivos DOS em `assets/originals/`, conforme
o README de cada versão, e Python 3 com Pillow.

### 1986

```sh
python3 -I tools/build_resource_pack.py \
  --source assets/originals/1986 \
  --out data/1986
```

### 1990

Descompacte a imagem do executável e gere o pack:

```sh
python3 -I tools/unpack_carmen_enhanced.py
python3 -I tools/build_resource_pack_1990.py \
  --source assets/originals/1990 \
  --image assets/extracted/1990/enhanced-1990/CARMEN_ENHANCED_UNPACKED.bin \
  --out data/1990
```

### 1992

Ainda não existe um pack jogável para o modo 1992. O áudio já pode ser
decodificado para estudo, mas não há `data/1992/` a gerar para jogar.

## Usar com a release

Coloque o executável em uma pasta de sua escolha e crie `data/` ao lado dele:

```
Carmenitas.x86_64
data/
├── 1986/
└── 1990/
```

Depois abra o executável e escolha a versão no menu inicial. O formato de cada
pack é validado pelo app ao carregar o `manifest.json`; um pack incompleto ou
corrompido é recusado e a versão fica indisponível.
