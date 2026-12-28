# TorrentWave

Cliente BitTorrent em Flutter para celular e PC. Plataformas atuais: Linux e Android.

## O que já faz

- Adiciona torrents por link magnet ou arquivo `.torrent`
- Mostra progresso, velocidade, peers e tempo restante
- Pausa, retoma e remove (com ou sem os arquivos)
- Escolhe quais arquivos baixar
- Limita velocidade de download e upload
- Continua de onde parou ao reabrir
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

## Organização

- `lib/engine`: contrato do motor e implementação com `libtorrent_dart`
- `lib/data`: lista de torrents e dados de retomada em disco
- `lib/state`: controlador usado pelas telas
- `lib/platform`: integração com o segundo plano do Android
- `lib/ui`: interface
- `assets/icon`: ícone original (SVG) e versão usada no Linux

## Limitações conhecidas

- No Android 15 ou mais novo, o sistema limita os downloads em segundo plano a 6 horas por dia; abrir o app renova o prazo.
- No Android, os arquivos ficam na pasta do app e são apagados ao desinstalá-lo.
- O binário Android do libtorrent não é alinhado em 16 KB, exigência da Play Store.
- Torrents exclusivamente BitTorrent v2 não são aceitos.
