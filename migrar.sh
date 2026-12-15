#!/bin/bash
set -e
ALEXIA="/storage/emulated/0/Apktool_M/Alexia TV"
ORIGEN="/storage/emulated/0/Apktool_M/origen"

if [ ! -d "$ALEXIA" ] || [ ! -d "$ORIGEN" ]; then
  echo "Error: Verifica que existan las carpetas Alexia TV y origen en Apktool_M"
  exit 1
fi

# 1. Migrar logos extra de canales y sports.json (SIN tocar wiwy_support_qr.png ni wiwyxuper-share-qr.png)
if [ -d "$ORIGEN/assets/extra_channel_icons" ]; then
  rm -rf "$ALEXIA/assets/extra_channel_icons"
  cp -r "$ORIGEN/assets/extra_channel_icons" "$ALEXIA/assets/"
fi
[ -f "$ORIGEN/assets/sports.json" ] && cp "$ORIGEN/assets/sports.json" "$ALEXIA/assets/"

# 2. Migrar librerias nativas nuevas (si hay)
[ -d "$ORIGEN/lib" ] && cp -rn "$ORIGEN/lib/"* "$ALEXIA/lib/" 2>/dev/null || true

# 3. Migrar clases de catalogos/canales en smali_classes4 (sin tocar UI, HomeActivity, Ota, ProfileBranding, ShareApp)
python3 -c '
import os, shutil

origen = "/storage/emulated/0/Apktool_M/origen"
alexia = "/storage/emulated/0/Apktool_M/Alexia TV"

prefijos = (
    "Astra", "CristalEspn", "JrFlix", "LtScores", "RqTv", "Sports",
    "TvPlus", "Tvlokura", "WiwySport", "RbPlayback", "SafeText"
)

src4 = os.path.join(origen, "smali_classes4/app/deporwiwy")
dst4 = os.path.join(alexia, "smali_classes4/app/deporwiwy")

copiados = 0
for f in os.listdir(src4):
    if f.endswith(".smali") and f.startswith(prefijos):
        shutil.copy2(os.path.join(src4, f), os.path.join(dst4, f))
        copiados += 1

for idx in (5, 8, 9, 16, 17, 18, 19, 20):
    d = f"smali_classes{idx}"
    s_dir = os.path.join(origen, d)
    d_dir = os.path.join(alexia, d)
    if os.path.exists(s_dir):
        if os.path.exists(d_dir):
            shutil.rmtree(d_dir)
        shutil.copytree(s_dir, d_dir)
        print(f"OK {d} migrado")

print(f"OK {copiados} clases de canales/streaming migradas en smali_classes4")
'

# 4. Asegurar marca ALEXIA SPORT / Alexia TV / com.xuper.alexia solo en las clases de canales migradas
for d in smali_classes4 smali_classes5 smali_classes8 smali_classes9 smali_classes16 smali_classes17 smali_classes18 smali_classes19 smali_classes20; do
  if [ -d "$ALEXIA/$d/app/deporwiwy" ]; then
    sed -i 's/E\. DEPORTIVOS/ALEXIA SPORT/g; s/WiwyXuper/Alexia TV/g; s/com\.xuper\.wiwyxuper/com.xuper.alexia/g' "$ALEXIA/$d/app/deporwiwy/"*.smali 2>/dev/null || true
  fi
done

echo "Listo! Migracion quirurgica de canales y logos completada."
