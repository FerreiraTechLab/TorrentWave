#!/usr/bin/env bash
# Gera os pacotes Linux em dist/ a partir do build de release.
#   flutter build linux --release
#   tool/package_linux.sh [appimage|deb|rpm]...   (sem argumentos: os três)
# Requer mksquashfs (squashfs-tools), rpmbuild (rpm-build), ar (binutils) e curl.
set -euo pipefail

id=com.ferreiratechlab.torrentwave
repo=$(cd "$(dirname "$0")/.." && pwd)
dist=$repo/dist
version=$(sed -n 's/^version: *\([0-9.]*\).*/\1/p' "$repo/pubspec.yaml")
build=$(sed -n 's/^version: *[0-9.]*+\([0-9]*\).*/\1/p' "$repo/pubspec.yaml")
build=${build:-1}
summary='Cliente BitTorrent'
description='Baixa e compartilha arquivos por BitTorrent, com links magnet e arquivos .torrent.'
url=https://github.com/FerreiraTechLab/TorrentWave
maintainer='FerreiraTechLab <noreply@github.com>'

# Runtime oficial do AppImage, versão fixa: vai dentro do arquivo distribuído.
runtime_tag=20251108
case $(uname -m) in
  x86_64)
    flutter_arch=x64 deb_arch=amd64
    runtime_sha=2fca8b443c92510f1483a883f60061ad09b46b978b2631c807cd873a47ec260d ;;
  aarch64)
    flutter_arch=arm64 deb_arch=arm64
    runtime_sha=00cbdfcf917cc6c0ff6d3347d59e0ca1f7f45a6df1a428a0d6d8a78664d87444 ;;
  *) echo "Arquitetura não suportada: $(uname -m)" >&2; exit 1 ;;
esac
arch=$(uname -m)

bundle=$repo/build/linux/$flutter_arch/release/bundle
if [[ ! -x $bundle/torrentwave ]]; then
  echo "Falta o build. Rode antes: flutter build linux --release" >&2
  exit 1
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$dist"

# Árvore comum aos três formatos.
root=$work/root
install -d "$root/usr/bin" "$root/usr/lib"
cp -r "$bundle" "$root/usr/lib/torrentwave"
chmod -R u=rwX,go=rX "$root"
ln -s ../lib/torrentwave/torrentwave "$root/usr/bin/torrentwave"
install -Dm644 "$repo/linux/$id.desktop" "$root/usr/share/applications/$id.desktop"
install -Dm644 "$repo/assets/icon/torrentwave.svg" \
  "$root/usr/share/icons/hicolor/scalable/apps/$id.svg"
install -Dm644 "$repo/LICENSE" "$root/usr/share/doc/torrentwave/copyright"
# O OpenSSL só entra no binário Android; aqui o libtorrent não o usa.
install -m644 "$repo"/third_party/licenses/{libtorrent,libtorrent_dart,boost}.txt \
  "$root/usr/share/doc/torrentwave/"

appimage() {
  local cache=${XDG_CACHE_HOME:-$HOME/.cache}/torrentwave-build
  local runtime=$cache/runtime-$arch-$runtime_tag
  if [[ ! -f $runtime ]]; then
    mkdir -p "$cache"
    curl -fsSL --retry 3 -o "$runtime.part" \
      "https://github.com/AppImage/type2-runtime/releases/download/$runtime_tag/runtime-$arch"
    mv "$runtime.part" "$runtime"
  fi
  if ! echo "$runtime_sha  $runtime" | sha256sum --check --quiet; then
    rm -f -- "$runtime"
    echo "O runtime do AppImage não confere com o SHA-256 esperado." >&2
    return 1
  fi

  local dir=$work/AppDir out=$dist/TorrentWave-$version-$arch.AppImage
  cp -r "$root" "$dir"
  ln -s usr/lib/torrentwave/torrentwave "$dir/AppRun"
  ln -s "usr/share/applications/$id.desktop" "$dir/$id.desktop"
  ln -s "usr/share/icons/hicolor/scalable/apps/$id.svg" "$dir/$id.svg"
  ln -s "$id.svg" "$dir/.DirIcon"
  mksquashfs "$dir" "$work/app.squashfs" -root-owned -noappend -comp zstd \
    -quiet -no-progress
  cat "$runtime" "$work/app.squashfs" > "$out"
  chmod 755 "$out"
  echo "$out"
}

deb() {
  local control=$work/control out=$dist/torrentwave_$version-${build}_$deb_arch.deb
  mkdir -p "$control"
  cat > "$control/control" <<EOF
Package: torrentwave
Version: $version-$build
Section: net
Priority: optional
Architecture: $deb_arch
Installed-Size: $(du -sk "$root/usr" | cut -f1)
Depends: libc6 (>= 2.34), libstdc++6 (>= 12), libgtk-3-0t64 | libgtk-3-0, libegl1, libgl1, libgles2, zlib1g
Recommends: xdg-user-dirs
Maintainer: $maintainer
Homepage: $url
Description: $summary
 $description
EOF
  # Montado com ar e tar para não exigir o dpkg em distribuições como o Fedora.
  tar -C "$control" --owner=0 --group=0 --numeric-owner -cJf "$work/control.tar.xz" ./control
  tar -C "$root" --owner=0 --group=0 --numeric-owner -cJf "$work/data.tar.xz" ./usr
  echo 2.0 > "$work/debian-binary"
  rm -f -- "$out"
  (cd "$work" && ar rcSD "$out" debian-binary control.tar.xz data.tar.xz)
  echo "$out"
}

rpm() {
  cat > "$work/torrentwave.spec" <<EOF
Name: torrentwave
Version: $version
Release: $build
Summary: $summary
License: Apache-2.0
URL: $url
Requires: libEGL.so.1()(64bit)
Requires: libGL.so.1()(64bit)
Requires: libGLESv2.so.2()(64bit)
Recommends: xdg-user-dirs

# Binários prontos: nada a depurar, reduzir ou renomear.
%undefine source_date_epoch_from_changelog
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
# Bibliotecas do próprio pacote, e a libjvm que só a versão Android usa.
%global __provides_exclude_from ^/usr/lib/torrentwave/.*\$
%global __requires_exclude ^lib(app|dartjni|file_selector_linux_plugin|flutter_linux_gtk|torrent-rasterbar|jvm)\\\\.so.*\$

%description
$description

%install
cp -a "$root/." %{buildroot}/

%files
/usr/bin/torrentwave
/usr/lib/torrentwave
/usr/share/applications/$id.desktop
/usr/share/icons/hicolor/scalable/apps/$id.svg
%doc /usr/share/doc/torrentwave
EOF
  rpmbuild -bb --quiet --define "_topdir $work/rpm" --define "_rpmdir $dist" \
    --define '_rpmfilename %{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}.rpm' \
    "$work/torrentwave.spec"
  echo "$dist/torrentwave-$version-$build.$arch.rpm"
}

for format in "${@:-appimage deb rpm}"; do
  for f in $format; do
    case $f in
      appimage | deb | rpm) "$f" ;;
      *) echo "Formato desconhecido: $f" >&2; exit 2 ;;
    esac
  done
done
