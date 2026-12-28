# TorrentWave

Cliente BitTorrent em Flutter para celular e PC. Plataformas atuais: Linux, Windows e Android.

## O que já faz

- Adiciona torrents por link magnet ou arquivo `.torrent`
- No Android 11 ou mais novo, salva em `Download/TorrentWave`, visível para os outros apps
- Abre links magnet do navegador e arquivos `.torrent` (no PC, depois de instalar)
- Mostra progresso, velocidade, peers e tempo restante
- Pausa, retoma e remove (com ou sem os arquivos)
- Escolhe quais arquivos baixar
- Limita velocidade de download e upload
- Continua de onde parou ao reabrir
- No Android, baixa só no Wi-Fi por padrão (dá para liberar os dados móveis)
- No Android, continua baixando em segundo plano, com notificação de progresso

## Capturas de tela

| Android | Linux |
|---|---|
| <img src="docs/capturas/android/02-baixando.png" width="220" alt="Lista no Android"> | <img src="docs/capturas/linux/03-detalhes.png" width="520" alt="Lista e detalhes no Linux"> |

Todas em [`docs/capturas/android`](docs/capturas/android) e [`docs/capturas/linux`](docs/capturas/linux).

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

Para distribuir, gere AppImage, deb e rpm em `dist/`. Funcionam a partir do Ubuntu
22.04, Debian 12 ou equivalente; o AppImage usa a GTK 3 do sistema:

```sh
flutter build linux --release
tool/package_linux.sh               # ou só: tool/package_linux.sh deb
```

O primeiro build baixa o binário do libtorrent, então precisa de internet.

Para Android, compile antes o libtorrent com páginas de 16 KB, exigência da Play
Store. É só uma vez por máquina e requer o NDK 28 ou mais novo:

```sh
tool/build_libtorrent_android.sh
```

### Assinatura do Android

O release usa a chave indicada em `android/key.properties`, que fica fora do Git
(`storeFile`, `storePassword`, `keyAlias` e `keyPassword`). Sem esse arquivo, o app
compila com a chave de depuração: serve para testar, não para distribuir.

```sh
flutter build apk --release         # para instalar direto
flutter build appbundle --release   # para a Play Store
```

O `appbundle` precisa do Android SDK Command-line Tools. Sem ele, o Flutter gera o
arquivo, mas termina com "failed to strip debug symbols".

### Windows

Requer o Visual Studio com "Desenvolvimento para desktop com C++" e, para o
instalador, o Inno Setup 6:

```sh
flutter build windows --release
iscc /DAppVersion=0.1.0 windows\installer\torrentwave.iss
```

### Publicar uma versão

O GitHub Actions ([build.yml](.github/workflows/build.yml)) testa e gera os pacotes
de Windows, Linux e Android a cada push na `main`; eles ficam em Artifacts, na página
da execução. Para publicar, aumente a `version` do `pubspec.yaml` e envie a tag:

```sh
git tag v0.1.0
git push origin v0.1.0
```

Isso cria um rascunho de Release para revisar e publicar. A tag exige os segredos
`ANDROID_KEYSTORE_BASE64` e `ANDROID_KEYSTORE_PASSWORD` no repositório; sem tag, o APK
sai com a chave de depuração.

## Organização

- `lib/engine`: contrato do motor e implementação com `libtorrent_dart`
- `lib/data`: lista de torrents e dados de retomada em disco
- `lib/state`: controlador usado pelas telas
- `lib/platform`: integração com o Android (segundo plano, links e pasta de downloads)
- `lib/ui`: interface
- `third_party/libtorrent_dart`: cópia do pacote com o ajuste de 16 KB
- `third_party/licenses`: licenças das bibliotecas nativas, incluídas nos pacotes Linux
- `assets/icon`: ícone original (SVG) e versão usada no Linux

## Limitações conhecidas

- No Android 15 ou mais novo, o sistema limita os downloads em segundo plano a 6 horas por dia; abrir o app renova o prazo.
- No Android 10 ou mais antigo, os arquivos ficam na pasta do app e são apagados ao desinstalá-lo.
- No Android, depois de reinstalar o app, ele não consegue mais alterar o que a instalação anterior baixou; para baixar o mesmo torrent de novo, mova ou apague os arquivos antigos.
- Torrents exclusivamente BitTorrent v2 não são aceitos.
