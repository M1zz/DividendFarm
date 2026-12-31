#!/usr/bin/env python3
"""스토어 그림(스크린샷 · 헤더 · 검색 결과)을 원본 캡처로 만든다: HTML → 헤드리스 Chrome.

사용법: python3 scripts/make_store_images.py [iphone|ipad|creative ...]   (없으면 전부)
원본은 scripts/capture_raw.sh 가 docs/screenshots/raw/ 에 찍는다.

헤더 · 검색 결과의 글은 Apple 템플릿의 안전 영역 안에만 둔다. 밖은 기기에 따라 잘린다.
글이 자리를 넘으면 그림을 만들지 않고 멈춘다.
"""
import pathlib, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHOTS = ROOT / "docs" / "screenshots"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
STORE = {"ko": "ko", "en": "en-US"}

# 원본 이름, 글 자리, 바탕, 언어별 (헤드라인, 보조 문장)
SLIDES = [
    ("01-farm", "top", "forest", {
        "ko": ("배당이 알로<br>쌓이는 목장", "가짜 돈으로 해 보는 투자 연습"),
        "en": ("Dividends<br>arrive as eggs", "Practice with made-up money")}),
    ("02-market", "bottom", "paper", {
        "ko": ("배당주는 오리<br>채권은 닭", "모두 지어낸 종목이에요"),
        "en": ("Stocks are ducks,<br>bonds are hens", "Every stock is made up")}),
    ("03-stock", "top", "forest", {
        "ko": ("시세를 보고<br>사고팔아요", "하루하루 움직이는 캔들 차트"),
        "en": ("Watch the price,<br>buy and sell", "Candle charts that move daily")}),
    ("04-goals", "bottom", "paper", {
        "ko": ("꿈을 정하고<br>목장을 키워요", "얼마 만에 닿는지 기록해요"),
        "en": ("Pick a dream,<br>grow the farm", "How fast can you get there?")}),
    ("05-report", "top", "night", {
        "ko": ("한 해가 가면<br>성적표가 나와요", "알이 지출을 얼마나 덮었을까요?"),
        "en": ("A report card<br>every year", "Do your eggs pay the bills?")}),
]
HEADER = {"ko": ("투자 연습 게임", "배당이 알로<br>쌓이는 목장"),
          "en": ("Investing game", "Dividends<br>arrive as eggs")}
SEARCH = {"ko": ("투자 연습 게임", "배당주는 오리<br>채권은 닭", "가짜 돈으로 해 보는 투자"),
          "en": ("Investing game", "Stocks are ducks,<br>bonds are hens", "Practice with made-up money")}

THEMES = {  # 바탕, 글자, 보조 글자, 눈썹글
    "forest": ("#3e8948", "#fffaf0", "#e6f2dc", "#fee761"),
    "paper": ("#f2ead6", "#181425", "#4d4453", "#2f6b3a"),
    "night": ("#262b44", "#fffaf0", "#c9d2e6", "#fee761"),
}
CSS = """
* { margin:0; padding:0; box-sizing:border-box; }
html,body { width:%(W)dpx; height:%(H)dpx; overflow:hidden; }
body { position:relative; background:%(bg)s; color:%(ink)s; word-break:keep-all; font-family:ui-rounded,"Apple SD Gothic Neo",sans-serif; font-weight:700; }
.text { position:absolute; display:flex; flex-direction:column; justify-content:center; }
.eyebrow { color:%(brow)s; line-height:1.2; }
.headline { line-height:1.3; }
.sub { color:%(muted)s; line-height:1.4; }
.device { position:absolute; background:#181425; }
.device img { width:100%%; display:block; }
"""
FIT = """<script>
document.fonts.ready.then(() => {
  const box = document.querySelector('.text'), h = document.querySelector('.headline');
  const want = h.querySelectorAll('br').length + 1;
  const bad = () => box.scrollHeight > box.clientHeight + 1 || box.scrollWidth > box.clientWidth + 1 ||
    Math.round(h.getBoundingClientRect().height / parseFloat(getComputedStyle(h).lineHeight)) > want;
  let size = +h.dataset.max;
  h.style.fontSize = size + 'px';
  while (bad() && size > +h.dataset.min) { size -= 4; h.style.fontSize = size + 'px'; }
  document.body.dataset.fit = bad() ? 'no' : 'yes';
});
</script>"""


def device(img, left, top, width, rotate=0, tablet=False):
    pad, radius = width * .025, width * (.05 if tablet else .15)
    return (f'<div class="device" style="left:{left}px;top:{top}px;width:{width}px;padding:{pad}px;'
            f'border-radius:{radius}px;transform:rotate({rotate}deg);box-shadow:0 {width*.05}px {width*.12}px rgba(24,20,37,.35)">'
            f'<img src="{img.as_uri()}" style="border-radius:{radius - pad}px"></div>')


def text(box, headline, sizes, eyebrow=None, sub=None, small=0, align="center"):
    l, t, r, b = box
    parts = []
    if eyebrow:
        parts.append(f'<div class="eyebrow" style="font-size:{small}px;margin-bottom:{small*.3}px">{eyebrow}</div>')
    parts.append(f'<div class="headline" data-max="{sizes[0]}" data-min="{sizes[1]}">{headline}</div>')
    if sub:
        parts.append(f'<div class="sub" style="font-size:{small}px;margin-top:{small*.5}px">{sub}</div>')
    return f'<div class="text" style="left:{l}px;top:{t}px;width:{r-l}px;height:{b-t}px;text-align:{align}">{"".join(parts)}</div>'


def chrome(command, log, done):
    """Chrome 은 일을 끝내고도 안 닫힐 때가 있어, 결과가 나오면(done) 바로 닫는다."""
    with open(log, "w") as output:
        process = subprocess.Popen(command, stdout=output, stderr=subprocess.DEVNULL)
        for _ in range(300):
            if done() or process.poll() is not None:
                break
            time.sleep(.1)
        process.kill()
        process.wait()


def is_whole_png(path):
    return path.exists() and path.read_bytes()[-8:-4] == b"IEND"


def render(out, W, H, theme, body, lang):
    bg, ink, muted, brow = THEMES[theme]
    css = CSS % dict(W=W, H=H, bg=bg, ink=ink, muted=muted, brow=brow)
    page = f'<!doctype html><html lang="{lang}"><head><meta charset="utf-8"><style>{css}</style></head><body>{body}{FIT}</body></html>'
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        html = pathlib.Path(tmp) / "page.html"
        html.write_text(page, encoding="utf-8")
        # 임시 프로필을 써야 켜져 있는 Chrome 과 부딪히지 않는다.
        base = [CHROME, "--headless=new", f"--user-data-dir={tmp}/profile", "--no-first-run", "--use-mock-keychain",
                f"--window-size={W},{H}", "--force-device-scale-factor=1", "--hide-scrollbars", "--disable-gpu",
                "--virtual-time-budget=3000", "--allow-file-access-from-files"]
        dom = pathlib.Path(tmp) / "dom.html"
        chrome(base + ["--dump-dom", html.as_uri()], dom, lambda: "</html>" in dom.read_text())
        if 'data-fit="yes"' not in dom.read_text():
            raise SystemExit(f"글이 자리를 넘는다: {out}")
        chrome(base + [f"--screenshot={out}", html.as_uri()], "/dev/null", lambda: is_whole_png(out))
    if not is_whole_png(out):
        raise SystemExit(f"그리지 못했다: {out}")
    print(out.relative_to(ROOT))


def screenshots(kind):
    tablet = kind == "ipad"
    W, H = (2064, 2752) if tablet else (1242, 2688)
    dev = 1500 if tablet else 980
    for lang, locale in STORE.items():
        for name, place, theme, words in SLIDES:
            headline, sub = words[lang]
            shot = SHOTS / "raw" / kind / lang / f"{name}.png"
            dev_h = dev * (.95 * (2752 / 2064 if tablet else 2868 / 1320) + .05)
            room = 620                              # 글이 쓰는 높이
            left = (W - dev) / 2
            if place == "top":
                box, top = (80, 60, W - 80, room), room + 30
            else:
                box, top = (80, H - room, W - 80, H - 60), H - room - 30 - dev_h
            body = device(shot, left, top, dev, tablet=tablet) + text(
                box, headline, (140 if tablet else 116, 72), sub=sub, small=62 if tablet else 50)
            # 기기는 크기로 가리므로 아이폰과 아이패드 그림을 한 로케일 폴더에 둔다.
            out = SHOTS / "marketing" / locale / f"{name}{'-ipad' if tablet else ''}.png"
            yield out, W, H, theme, body, lang


def creative():
    for lang, locale in STORE.items():
        raw = SHOTS / "raw" / "iphone" / lang
        eyebrow, headline = HEADER[lang]
        body = (device(raw / "01-farm.png", 330, 200, 640, -7) + device(raw / "02-market.png", 2870, 200, 640, 7)
                + text((1097, 493, 2743, 1154), headline, (210, 120), eyebrow=eyebrow, small=88))
        yield SHOTS / "creative" / locale / "header.png", 3840, 1646, "forest", body, lang
        eyebrow, headline, sub = SEARCH[lang]
        body = (device(raw / "01-farm.png", 2130, 330, 860)
                + text((836, 765, 2060, 1795), headline, (220, 110), eyebrow=eyebrow, sub=sub, small=76, align="left"))
        yield SHOTS / "creative" / locale / "search.png", 3840, 2560, "forest", body, lang


if __name__ == "__main__":
    jobs = [job for kind in sys.argv[1:] or ["iphone", "ipad", "creative"]
            for job in (creative() if kind == "creative" else screenshots(kind))]
    with ThreadPoolExecutor(3) as pool:      # 장마다 따로 그리므로 셋씩 겹쳐도 가볍다
        list(pool.map(lambda job: render(*job), jobs))
