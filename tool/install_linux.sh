#!/usr/bin/env bash
# Instala o build Linux para o usuário atual, com atalho no menu e links magnet.
#   tool/install_linux.sh               instala ou atualiza
#   tool/install_linux.sh --uninstall   remove o app; downloads e lista ficam
set -euo pipefail

id=com.ferreiratechlab.torrentwave
repo=$(cd "$(dirname "$0")/.." && pwd)
data=${XDG_DATA_HOME:-$HOME/.local/share}
app=$HOME/.local/opt/torrentwave
desktop=$data/applications/$id.desktop
icon=$data/icons/hicolor/scalable/apps/$id.svg

refresh() {
  update-desktop-database "$data/applications" 2>/dev/null || true
  gtk-update-icon-cache -qtf "$data/icons/hicolor" 2>/dev/null || true
}

case ${1:-} in
  --uninstall)
    rm -rf -- "$app"
    rm -f -- "$desktop" "$icon"
    refresh
    echo "TorrentWave removido. Os downloads e a lista de torrents continuam."
    exit ;;
  '') ;;
  *) echo "Uso: $0 [--uninstall]" >&2; exit 2 ;;
esac

case $(uname -m) in
  x86_64) arch=x64 ;;
  aarch64) arch=arm64 ;;
  *) echo "Arquitetura não suportada: $(uname -m)" >&2; exit 1 ;;
esac
bundle=$repo/build/linux/$arch/release/bundle
if [[ ! -x $bundle/torrentwave ]]; then
  echo "Falta o build. Rode antes: flutter build linux --release" >&2
  exit 1
fi

# Copia ao lado e troca no fim: uma cópia interrompida não estraga o instalado.
mkdir -p "$(dirname "$app")" "$(dirname "$desktop")" "$(dirname "$icon")"
rm -rf -- "$app.new"
cp -r "$bundle" "$app.new"
rm -rf -- "$app"
mv "$app.new" "$app"
install -m 644 "$repo/assets/icon/torrentwave.svg" "$icon"
sed "s|^Exec=torrentwave|Exec=\"$app/torrentwave\"|" \
  "$repo/linux/$id.desktop" > "$desktop"
refresh
echo "Instalado em $app. Procure por TorrentWave no menu de aplicativos."
