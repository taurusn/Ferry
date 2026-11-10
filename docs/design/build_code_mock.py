"""Build the Ferry Code screen sketch as one self-contained file.

Usage: python3 -I docs/design/build_code_mock.py
Reads docs/design/code-screens.src.html. Pulls the shared tokens, base styles and icon symbols
from screens.src.html (one source of truth for Ferry's look), inlines the Thmanyah fonts,
writes docs/design/code-screens.html.
"""
import base64
import pathlib
import re

root = pathlib.Path(__file__).resolve().parents[2]
design = root / "docs" / "design"
fonts = root / "Shared" / "Fonts"
base = (design / "screens.src.html").read_text(encoding="utf-8")
src = (design / "code-screens.src.html").read_text(encoding="utf-8")
out = design / "code-screens.html"

base_css = re.search(r"<style>(.*?)</style>", base, re.S).group(1)
base_defs = re.search(r"<defs>(.*?)</defs>", base, re.S).group(1)

faces = [
    ("Thmanyah Serif Display", 300, "thmanyahserifdisplay-Light.otf"),
    ("Thmanyah Sans", 400, "thmanyahsans-Regular.otf"),
    ("Thmanyah Sans", 500, "thmanyahsans-Medium.otf"),
]
font_css = []
for family, weight, name in faces:
    data = base64.b64encode((fonts / name).read_bytes()).decode()
    font_css.append(
        f"@font-face{{font-family:'{family}';font-weight:{weight};font-style:normal;"
        f"font-display:block;src:url(data:font/otf;base64,{data}) format('opentype');}}"
    )

# Phone chrome is drawn here, at build time, so the page is static: Linen runs a page's
# scripts only in trusted folders. Source phones carry data-chrome="band=N mode=code lang=ar nostatus".
WEAVE = [(15, 24, 33, 24, 0), (48, 15, 48, 33, .12), (24, 39, 24, 57, .12), (39, 48, 57, 48, .24),
         (66, 36, 102, 36, .3, 1), (111, 24, 129, 24, .36), (144, 15, 144, 33, .48), (120, 39, 120, 57, .48),
         (135, 48, 153, 48, .6)]


def weave(w, h, sw):
    lines = "".join(
        f'<line pathLength="1"{" class=\"long\"" if len(l) > 5 else ""} x1="{l[0]}" y1="{l[1]}" x2="{l[2]}" '
        f'y2="{l[3]}" style="animation-delay:{l[4]}s;stroke-width:{sw}"/>' for l in WEAVE)
    return f'<svg viewBox="0 0 168 72" style="width:{w}px;height:{h}px;display:block"><g class="mark weave">{lines}</g></svg>'


LANG = {
    "en": ([("pad", "i-pad", "Pad"), ("screen", "i-screen", "Screen"), ("code", "i-code", "Code"),
            ("media", "i-media", "Media"), ("apps", "i-apps", "Apps")], "Keys"),
    "ar": ([("pad", "i-pad", "اللوحة"), ("screen", "i-screen", "الشاشة"), ("code", "i-code", "الكود"),
            ("media", "i-media", "الوسائط"), ("apps", "i-apps", "التطبيقات")], "المفاتيح"),
}
STATUS = ('<div class="status" dir="ltr"><span>9:41</span><i class="isl"></i><span class="r"><svg class="ic xs">'
          '<use href="#i-wifi"/></svg><i class="bat"></i></span></div>')


def chrome(m):
    attrs, inner = m.group(1), m.group(2)
    spec = re.search(r'data-chrome="([^"]*)"', attrs).group(1)
    o = {}
    for t in spec.split():
        k, _, v = t.partition("=")
        o[k] = v if _ else True
    lang = o.get("lang", "en")
    modes, keys = LANG[lang]
    small = ' style="letter-spacing:0;font-size:11px"' if lang == "ar" else ""
    pre = "" if o.get("nostatus") else STATUS
    if "band" in o:
        n = int(o["band"] or 0)
        num = "٠١٢٣٤٥٦٧٨٩"[n] if lang == "ar" else str(n)
        pre += ('<div class="band"><div class="chip"><i class="dot"></i>Hatim&#39;s MacBook Air<svg class="ic">'
                '<use href="#i-down"/></svg></div><div class="grow"></div>'
                + (f'<div class="cchip" aria-label="{n} sessions need you"><svg class="ic"><use href="#i-code"/></svg>{num}</div>' if n else "")
                + '<div class="ibtn" aria-label="More"><svg class="ic"><use href="#i-more"/></svg></div></div>')
    post = ""
    if o.get("mode"):
        post += '<div class="modebar">' + "".join(
            f'<div class="mode{" on" if k == o["mode"] else ""}"{small}><svg class="ic"><use href="#{ic}"/></svg>{label}</div>'
            for k, ic, label in modes) + f'<div class="mode key"{small}><svg class="ic"><use href="#i-key"/></svg>{keys}</div></div>'
    post += '<i class="homebar"></i>'
    attrs = re.sub(r'\s*data-chrome="[^"]*"', "", attrs)
    return f"<div {attrs}>{pre}{inner}\n{post}</div></div>"


# A phone in the source closes its screen on its own line, indented 8 spaces: "        </div></div>".
src, phones = re.subn(r'<div (class="scr"[^>]*data-chrome="[^"]*"[^>]*)>(.*?)\n        </div></div>\n',
                      lambda m: chrome(m) + "\n", src, flags=re.S)
src = src.replace('<i class="mk work wv-s"></i>', f'<i class="mk work">{weave(16, 7, 14)}</i>')
src = src.replace('<i class="wv-m"></i>', f'<i class="wv">{weave(30, 13, 11)}</i>')
src = src.replace('<i class="wv-m2"></i>', f'<i class="wv">{weave(18, 8, 13)}</i>')
assert "data-chrome" not in src, "a phone's chrome was not drawn"

html = (src.replace("/*BASECSS*/", base_css)
           .replace("<!--BASEDEFS-->", base_defs)
           .replace("/*FONTS*/", "\n".join(font_css)))
for marker in ("/*BASECSS*/", "<!--BASEDEFS-->", "/*FONTS*/"):
    assert marker not in html, marker
tmp = out.with_suffix(".tmp")
tmp.write_text(html, encoding="utf-8")
tmp.replace(out)
print(f"wrote {out} ({out.stat().st_size // 1024} KB, {phones} phones)")
