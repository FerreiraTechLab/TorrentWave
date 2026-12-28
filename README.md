# TorrentWave

Cliente BitTorrent em Flutter para celular e PC. Plataformas atuais: Linux e Android.

## O que já faz

- Adiciona torrents por link magnet ou arquivo `.torrent`
- Mostra progresso, velocidade, peers e tempo restante
- Pausa, retoma e remove (com ou sem os arquivos)
- Escolhe quais arquivos baixar
- Limita velocidade de download e upload
- Continua de onde parou ao reabrir
- No Android, baixa só no Wi-Fi por padrão (dá para liberar os dados móveis)
- No Android, continua baixando em segundo plano, com notificação de progresso

## Desenvolvimento

Requer Flutter 3.50 ou mais novo. No Fedora, o build Linux também precisa de:

```sh
sudo dnf install clang cmake ninja-build gtk3-devel
```

```sh
flutter run -d linux     # ou -d <aparelho Android>
flutter analyze
flutter test
```

O primeiro build baixa o binário do libtorrent, então precisa de internet.

Para Android, compile antes o libtorrent com páginas de 16 KB, exigência da Play
Store. É só uma vez por máquina e requer o NDK 28 ou mais novo:

```sh
tool/build_libtorrent_android.sh
```

## Organização

- `lib/engine`: contrato do motor e implementação com `libtorrent_dart`
- `lib/data`: lista de torrents e dados de retomada em disco
- `lib/state`: controlador usado pelas telas
- `lib/platform`: integração com o segundo plano do Android
- `lib/ui`: interface
- `third_party/libtorrent_dart`: cópia do pacote com o ajuste de 16 KB
- `assets/icon`: ícone original (SVG) e versão usada no Linux

## Limitações conhecidas

- No Android 15 ou mais novo, o sistema limita os downloads em segundo plano a 6 horas por dia; abrir o app renova o prazo.
- No Android, os arquivos ficam na pasta do app e são apagados ao desinstalá-lo.
- Torrents exclusivamente BitTorrent v2 não são aceitos.
