# libtorrent_dart 1.2.1 (cópia local)

Cópia de https://pub.dev/packages/libtorrent_dart/versions/1.2.1 (BSD-3-Clause).

Única mudança: em `hook/build.dart`, o Android 64 bits exige o binário de 16 KB
gerado por `tool/build_libtorrent_android.sh`, em vez de baixar o oficial, de 4 KB.

Quando o pacote oficial publicar binários de 16 KB, apague esta pasta e volte a
usar a versão do pub.dev.
