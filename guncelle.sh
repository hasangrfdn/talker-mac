#!/usr/bin/env bash
# Resmî Talker sürümünde (KAYNAK) Mac paketi varsa bu deponun son sürümü olarak yayınlar. Dosya adları sabit kalır ki
# paylaşılan indirme linki hiç değişmesin. Var olan bir dosyanın üstüne yazmaz. GH_REPO: bu depo.
set -euo pipefail

surum=$(gh api "repos/$KAYNAK/releases/latest")
etiket=$(jq -r .tag_name <<<"$surum")
[[ $etiket =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Beklenmeyen etiket: $etiket"; exit 1; }

paketi_al() { # paket adının sonu, buradaki adı → indirildiyse 0
  local v ad ozet
  v=$(jq -c --arg s "$1" '[.assets[] | select(.name | endswith($s))][0] // empty' <<<"$surum")
  [ -n "$v" ] || return 1
  ad=$(jq -r .name <<<"$v")
  ozet=$(jq -r '.digest // ""' <<<"$v")
  gh release download "$etiket" -R "$KAYNAK" -p "$ad" -O "$2" --clobber || { echo "$ad inmedi"; exit 1; }
  [[ $ozet == sha256:* ]] || { echo "$ad için doğrulama değeri yok"; exit 1; }
  echo "${ozet#sha256:}  $2" | sha256sum -c - || { echo "$ad bozuk indi"; exit 1; }
}

buradaki=$(gh release view "$etiket" --json assets --jq '.assets[].name' 2>/dev/null || true)
yeni=()
if ! grep -qx 'Talker.dmg' <<<"$buradaki" && paketi_al _aarch64.dmg Talker.dmg; then yeni+=(Talker.dmg); fi
if ! grep -qx 'Talker-Intel.dmg' <<<"$buradaki" && paketi_al _x64.dmg Talker-Intel.dmg; then yeni+=(Talker-Intel.dmg); fi

if [ ${#yeni[@]} -eq 0 ]; then echo "$etiket: eklenecek yeni Mac paketi yok."; exit 0; fi
if [ -n "$buradaki" ]; then
  gh release upload "$etiket" "${yeni[@]}"
elif [ "${yeni[0]}" = Talker.dmg ]; then
  { jq -r '.body // ""' <<<"$surum" | tr -d '\r' | sed '/^---$/,$d'; echo; echo "Kurulum: https://github.com/$GH_REPO"; } > notlar.md
  gh release create "$etiket" "${yeni[@]}" --title "Talker ${etiket#v}" --notes-file notlar.md
else
  echo "$etiket: Apple çipli paket henüz yok, bekleniyor."; exit 0
fi
echo "$etiket: ${yeni[*]} yayınlandı."
