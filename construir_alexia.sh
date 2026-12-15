#!/bin/bash
set -e

ORIGEN="/storage/emulated/0/Apktool_M/origen"
ALEXIA="/storage/emulated/0/Apktool_M/Alexia TV"
RESP="$HOME/respaldo_ota"

if [ ! -d "$ORIGEN" ]; then
  echo "Error: No existe $ORIGEN"
  exit 1
fi

echo "[1/5] Copiando base limpia desde origen..."
rm -rf "$ALEXIA"
cp -r "$ORIGEN" "$ALEXIA"

echo "[2/5] Eliminando QR de PayPal y restaurando clases protegidas + QR compartir..."
rm -f "$ALEXIA/assets/wiwy_support_qr.png"
[ -f "$RESP/wiwyxuper-share-qr.png" ] && cp "$RESP/wiwyxuper-share-qr.png" "$ALEXIA/assets/"
cp "$RESP/"*.smali "$ALEXIA/smali_classes4/app/deporwiwy/"

echo "[3/5] Conectando hooks OTA, Perfil y reemplazos de marca (sin duplicar n9/y0)..."
python3 -c '
import os

alexia = "/storage/emulated/0/Apktool_M/Alexia TV"

def patch_file(rel, fn):
    p = os.path.join(alexia, rel)
    with open(p, "r", encoding="utf-8", errors="ignore") as f:
        txt = f.read()
    new_txt = fn(txt)
    assert new_txt != txt, f"No se pudo parchar {rel}"
    with open(p, "w", encoding="utf-8") as f:
        f.write(new_txt)
    print("  OK hook:", rel)

patch_file("smali/com/main/ui/activity/HomeActivity.smali",
    lambda t: t.replace(
        "Lapp/deporwiwy/SupportHeader;->attach(Landroid/app/Activity;)V",
        "Lapp/deporwiwy/OtaUpdater;->attach(Landroid/app/Activity;)V"
    )
)

def patch_bell(t):
    target = "    :pswitch_0\n"
    inject = (
        "    :pswitch_0\n"
        "    iget-object v0, p0, Lcom/main/ui/activity/HomeActivity$c;->a:Lcom/main/ui/activity/HomeActivity;\n"
        "    invoke-static {v0}, Lapp/deporwiwy/OtaUpdater;->bellClicked(Landroid/app/Activity;)Z\n"
        "    move-result v0\n"
        "    if-eqz v0, :cond_ota_bell\n"
        "    return-void\n"
        "    :cond_ota_bell\n"
    )
    return t.replace(target, inject, 1)
patch_file("smali_classes2/com/main/ui/activity/HomeActivity$c.smali", patch_bell)

def patch_menu(t):
    target = "    iput-boolean p1, p0, Lx9/b;->d:Z\n\n    return-void"
    inject = (
        "    iput-boolean p1, p0, Lx9/b;->d:Z\n\n"
        "    invoke-static {p0, p2}, Lapp/deporwiwy/ProfileBranding;->filterMenu(Ljava/lang/Object;Ljava/util/List;)V\n\n"
        "    return-void"
    )
    return t.replace(target, inject, 1)
patch_file("smali_classes2/x9/b.smali", patch_menu)

def patch_about(t):
    old = ".method protected q9()V\n    .locals 0\n\n    .line 1\n    return-void\n.end method"
    new = (
        ".method protected q9()V\n"
        "    .locals 1\n\n"
        "    invoke-virtual {p0}, Landroidx/fragment/app/Fragment;->getView()Landroid/view/View;\n"
        "    move-result-object v0\n"
        "    invoke-static {v0}, Lapp/deporwiwy/ProfileBranding;->about(Landroid/view/View;)V\n"
        "    return-void\n"
        ".end method"
    )
    return t.replace(old, new, 1)
patch_file("smali_classes2/n9/a.smali", patch_about)

def patch_updates(t):
    old = "    invoke-direct {p0}, Ln9/j1;->ka()V\n\n    .line 2\n    .line 3\n    .line 4\n    return-void"
    t = t.replace(".method protected q9()V\n    .locals 0", ".method protected q9()V\n    .locals 1", 1)
    new = (
        "    invoke-direct {p0}, Ln9/j1;->ka()V\n\n"
        "    invoke-virtual {p0}, Landroidx/fragment/app/Fragment;->getView()Landroid/view/View;\n"
        "    move-result-object v0\n"
        "    invoke-static {v0}, Lapp/deporwiwy/ProfileBranding;->updates(Landroid/view/View;)V\n"
        "    return-void"
    )
    return t.replace(old, new, 1)
patch_file("smali_classes2/n9/j1.smali", patch_updates)

patch_file("res/layout/activity_home.xml",
    lambda t: (t.replace("android:layout_marginTop=\"26.0dip\"", "android:layout_marginTop=\"38.0dip\"")
                .replace("android:layout_height=\"48.0dip\"", "android:layout_height=\"68.0dip\"")
                .replace("android:layout_width=\"72.0dip\"", "android:layout_width=\"96.0dip\""))
)

protegidos = {"OtaUpdater.smali", "OtaRelease.smali", "OtaActivity.smali", "ProfileBranding.smali", "ShareApp.smali"}
for root, dirs, files in os.walk(alexia):
    for f in files:
        if f in protegidos or ("$" in f and any(f.startswith(x) for x in ["Ota", "ProfileBranding", "ShareApp"])):
            continue
        if f.endswith((".smali", ".xml", ".json")):
            fp = os.path.join(root, f)
            with open(fp, "r", encoding="utf-8", errors="ignore") as file:
                c = file.read()
            nc = (c.replace("com.xuper.wiwyxuper", "com.xuper.alexia")
                   .replace("WiwyXuper", "Alexia TV")
                   .replace("E. DEPORTIVOS", "ALEXIA SPORT"))
            if nc != c:
                with open(fp, "w", encoding="utf-8") as file:
                    file.write(nc)
print("  OK reemplazos de marca y paquete completados")
'

echo "[4/5] Aplicando graficos, iconos, banner TV, splash 4K y cuenta..."
python3 -c '
import os, subprocess, shutil, re

alexia = "/storage/emulated/0/Apktool_M/Alexia TV"
logo_at = "/storage/emulated/0/Pictures/noAlexia.jpeg"
logo_full = "/storage/emulated/0/Pictures/1795887945226.jpg"
avatar_src = "/storage/emulated/0/Pictures/WhatsApp/IMG-20261128-WA0005.jpg"
graffiti_src = "/storage/emulated/0/Download/wiwyzho-graffiti-source.png"
ph_dir = "/storage/emulated/0/Download/iloveimg-converted (1)"

sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
for root, dirs, files in os.walk(alexia + "/res"):
    for f in files:
        if f.startswith(("wiwy_firetv_launcher", "ic_launcher", "icon_force_logo")) and not f.endswith(".xml"):
            p = os.path.join(root, f)
            sz = 192
            for k, v in sizes.items():
                if k in root: sz = v
            subprocess.run(["magick", logo_at, "-resize", f"{sz}x{sz}", "-quality", "92", p], check=True)

banner_dir = alexia + "/res/drawable-xhdpi"
os.makedirs(banner_dir, exist_ok=True)
subprocess.run([
    "magick", logo_at, "-resize", "156x156", "-gravity", "center",
    "-background", "%[pixel:p{0,0}]", "-extent", "320x180", "-quality", "92",
    os.path.join(banner_dir, "alexia_banner.webp")
], check=True)

subprocess.run([
    "magick", logo_full, "-resize", "3840x2160^", "-gravity", "center",
    "-extent", "3840x2160", "-quality", "90",
    alexia + "/res/mipmap-xhdpi/wind_bg.webp"
], check=True)

for name in ("icon_app_inside.png", "icon_home_app.png"):
    out = os.path.join(alexia, "res/mipmap-hdpi", name)
    if os.path.exists(out):
        subprocess.run([
            "magick", logo_full, "-fuzz", "12%", "-transparent", "black",
            "-trim", "+repage", "-resize", "220x220", "-background", "transparent",
            "-gravity", "center", "-extent", "229x220", out
        ], check=True)

if os.path.exists(avatar_src):
    for root, dirs, files in os.walk(alexia + "/res"):
        for f in files:
            if f.startswith(("ic_personal_head", "bg_head_placehoder")):
                subprocess.run([
                    "magick", avatar_src, "-gravity", "north",
                    "-crop", "896x896+0+40", "+repage", "-resize", "512x512",
                    os.path.join(root, f)
                ], check=True)

if os.path.exists(graffiti_src):
    os.makedirs(alexia + "/assets/header", exist_ok=True)
    shutil.copy2(graffiti_src, alexia + "/assets/header/wiwyzho-graffiti-source.png")

for name in ("bg_placehoder.png", "bg_placehoder_vertical.png"):
    src_p = os.path.join(ph_dir, name)
    dst_p = os.path.join(alexia, "res/drawable", name)
    if os.path.exists(src_p) and os.path.exists(dst_p):
        shutil.copy2(src_p, dst_p)

man = alexia + "/AndroidManifest.xml"
with open(man, "r", encoding="utf-8") as f: xml = f.read()
xml = xml.replace("@mipmap/ic_launcher", "@mipmap/wiwy_firetv_launcher")
if "android:banner=" in xml:
    xml = re.sub(r"android:banner=\"[^\"]+\"", "android:banner=\"@drawable/alexia_banner\"", xml)
else:
    xml = xml.replace("<application ", "<application android:banner=\"@drawable/alexia_banner\" ", 1)
with open(man, "w", encoding="utf-8") as f: f.write(xml)
print("  OK todos los graficos, iconos, banner TV y splash 4K aplicados")
'

echo "[5/5] CONSTRUCCION LIMPIA COMPLETADA! Ya puedes compilar 'Alexia TV' en APKTool M."
