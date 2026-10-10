"""Inline the Thmanyah fonts into the Ferry screen sketch so it stays one self-contained file.

Usage: python3 -I docs/design/build_mock.py
Reads docs/design/screens.src.html, writes docs/design/ferry-screens.html.
"""
import base64
import pathlib

root = pathlib.Path(__file__).resolve().parents[2]
fonts = root / "Shared" / "Fonts"
src = root / "docs" / "design" / "screens.src.html"
out = root / "docs" / "design" / "ferry-screens.html"

faces = [
    ("Thmanyah Serif Display", 300, "thmanyahserifdisplay-Light.otf"),
    ("Thmanyah Sans", 400, "thmanyahsans-Regular.otf"),
    ("Thmanyah Sans", 500, "thmanyahsans-Medium.otf"),
]
css = []
for family, weight, name in faces:
    data = base64.b64encode((fonts / name).read_bytes()).decode()
    css.append(
        f"@font-face{{font-family:'{family}';font-weight:{weight};font-style:normal;"
        f"font-display:block;src:url(data:font/otf;base64,{data}) format('opentype');}}"
    )

html = src.read_text(encoding="utf-8").replace("/*FONTS*/", "\n".join(css))
tmp = out.with_suffix(".tmp")
tmp.write_text(html, encoding="utf-8")
tmp.replace(out)
print(f"wrote {out} ({out.stat().st_size // 1024} KB)")
