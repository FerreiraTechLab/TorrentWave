# TorrentWave

Cliente BitTorrent em Flutter para celular e PC. Plataformas atuais: Linux e Android.

## O que já faz

- Adiciona torrents por link magnet ou arquivo `.torrent`
- No Android 11 ou mais novo, salva em `Download/TorrentWave`, visível para os outros apps
- Abre links magnet clicados no navegador (no Linux, depois de instalar o atalho)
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

Para instalar no Linux só para o seu usuário, com atalho no menu e links magnet:

```sh
flutter build linux --release
tool/install_linux.sh               # --uninstall remove; os downloads ficam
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
- `lib/platform`: integração com o Android (segundo plano, links e pasta de downloads)
- `lib/ui`: interface
- `third_party/libtorrent_dart`: cópia do pacote com o ajuste de 16 KB
- `assets/icon`: ícone original (SVG) e versão usada no Linux

## Limitações conhecidas

- No Android 15 ou mais novo, o sistema limita os downloads em segundo plano a 6 horas por dia; abrir o app renova o prazo.
- No Android 10 ou mais antigo, os arquivos ficam na pasta do app e são apagados ao desinstalá-lo.
- No Android, depois de reinstalar o app, ele não consegue mais alterar o que a instalação anterior baixou; para baixar o mesmo torrent de novo, mova ou apague os arquivos antigos.
- Torrents exclusivamente BitTorrent v2 não são aceitos.
