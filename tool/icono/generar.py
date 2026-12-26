"""Genera los íconos de Android y Windows. Requiere Pillow y Edge o Chrome.

    python tool/icono/generar.py <ruta de msedge.exe o chrome.exe>
"""
import pathlib
import shutil
import subprocess
import sys
import tempfile

from PIL import Image

RAIZ = pathlib.Path(__file__).resolve().parents[2]
RES = RAIZ / "android/app/src/main/res"
FONDO, VERDE = "#E9FBF0", "#0F9D58"
S = ("M67 36 C66 27 58.5 23 50 23 C41 23 33 28 33 36.5 C33 46 42 48 50 50 "
     "C58 52 67.5 54.5 67.5 63.5 C67.5 72 59 77 50 77 C41 77 33.5 73 32.5 64")


def casa(relleno, escala=1.0):
    return (
        f'<g transform="translate(50 50) scale({escala}) translate(-50 -50)">'
        '<path d="M50 15 L85 45 H77 V80 Q77 84 73 84 H27 Q23 84 23 80 V45 H15 Z" '
        f'fill="{relleno}" stroke="{VERDE}" stroke-width="5" stroke-linejoin="round"/>'
        '<g transform="translate(50 57) scale(.45) translate(-50 -50)" fill="none" '
        f'stroke="{VERDE}" stroke-width="11" stroke-linecap="round">'
        f'<path d="{S}"/><path d="M50 12 V23 M50 77 V88"/></g></g>'
    )


def dibujar(navegador, contenido):
    t = pathlib.Path(tempfile.mkdtemp())
    try:
        (t / "i.html").write_text(
            '<body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="1024" '
            f'height="1024" viewBox="0 0 100 100">{contenido}</svg>', "utf8")
        subprocess.run(
            [navegador, "--headless=new", "--disable-gpu", "--hide-scrollbars",
             f"--user-data-dir={t / 'perfil'}", "--default-background-color=00000000",
             "--window-size=1024,1024", f"--screenshot={t / 'i.png'}",
             (t / "i.html").as_uri()],
            check=True, capture_output=True, timeout=60)
        with Image.open(t / "i.png") as i:
            return i.convert("RGBA").copy()
    finally:
        shutil.rmtree(t, ignore_errors=True)


def main():
    nav = sys.argv[1]
    redondo = dibujar(nav, f'<rect width="100" height="100" rx="22" fill="{FONDO}"/>' + casa("#FFFFFF", .92))
    # En los adaptables solo se ven 72 de 108 dp, y algunos se recortan en círculo.
    frente = dibujar(nav, casa("#FFFFFF", .6))
    mono = dibujar(nav, casa("none", .6))
    for nombre, x in {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}.items():
        d = RES / f"mipmap-{nombre}"
        for img, archivo, dp in [(redondo, "ic_launcher", 48), (frente, "ic_launcher_foreground", 108),
                                 (mono, "ic_launcher_monochrome", 108)]:
            n = int(dp * x)
            img.resize((n, n), Image.LANCZOS).save(d / f"{archivo}.png", optimize=True)
    (RES / "mipmap-anydpi-v26").mkdir(exist_ok=True)
    (RES / "mipmap-anydpi-v26/ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
        '</adaptive-icon>\n', "utf8")
    (RES / "values/ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        f'    <color name="ic_launcher_background">{FONDO}</color>\n</resources>\n', "utf8")
    redondo.save(RAIZ / "windows/runner/resources/app_icon.ico",
                 sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])


main()
