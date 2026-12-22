"""建置 Flutter Web，並由既有演唱會資源產生 Firebase Hosting 的公開頁。"""

import argparse
import json
import os
import re
import subprocess
from datetime import date
from html import escape
from pathlib import Path
from urllib.parse import quote, urlencode


ROOT = Path(__file__).resolve().parents[1]
CONCERTS = ROOT / "assets/concerts"
WEB = ROOT / "build/web"
ORIGIN = "https://miyuki-yukiclub.com"
LIST_PATH = "/concerts"
TITLE_PREFIX = "中島みゆき コンサート"
EXISTING_PREFIX = re.compile(
    r"^(?:中島\s*(?:みゆき|美雪)\s*)?(?:コンサート|concert|演唱[會会])"
    r"\s*[:：・｜|—–-]?\s*", re.IGNORECASE
)
ASK_URL = "https://yuki-ask.near-taiwan.workers.dev/ask"


def concert_title(name):
    name = EXISTING_PREFIX.sub("", name.strip(), count=1)
    return f"{TITLE_PREFIX} {name}".rstrip()


def section(heading, body):
    return f"<section><h2>{heading}</h2>{body}</section>" if body else ""


def show_table(shows, path):
    rows = []
    for show in shows:
        date = escape(show.get("date") or "")
        when = f'<time datetime="{date}">{date}</time>' if date else ""
        timing = " / ".join(
            escape(f"{label} {show[key]}")
            for key, label in (("open", "開場"), ("start", "開演"))
            if show.get(key)
        )
        setlist = show.get("setlist")
        setlist_link = (
            f'<a href="{escape(path)}#setlist-{setlist}">Setlist {setlist}</a>'
            if type(setlist) is int and setlist > 0 else ""
        )
        rows.append(
            f"<tr><td>{when}</td><td>{escape(show.get('venue') or '')}</td>"
            f"<td>{escape(show.get('area') or '')}</td><td>{timing}</td>"
            f"<td>{setlist_link}</td><td>{escape(show.get('note') or '')}</td></tr>"
        )
    if not rows:
        return ""
    return (
        '<div class="concert-table"><table><thead><tr>'
        '<th scope="col">日程</th><th scope="col">会場</th><th scope="col">地域</th>'
        '<th scope="col">時間</th><th scope="col">セットリスト</th><th scope="col">備考</th>'
        f"</tr></thead><tbody>{''.join(rows)}</tbody></table></div>"
    )


def setlist_sections(setlists):
    groups = []
    for number, setlist in enumerate(setlists, 1):
        label = (setlist.get("label") or "").strip()
        heading = f"Setlist {number}" + (f"「{escape(label)}」" if label else "")
        rows = []
        for item in setlist.get("items") or []:
            if isinstance(item, dict) and "section" in item:
                rows.append(f'<li class="concert-part">{escape(item["section"])}</li>')
                continue
            song = item if isinstance(item, str) else item.get("song")
            if not song:
                continue
            note = item.get("note") if isinstance(item, dict) else ""
            subtitle = f" <small>{escape(note)}</small>" if note else ""
            href = "/songs/" + quote(song, safe="")
            rows.append(f'<li><a href="{escape(href)}">{escape(song)}</a>{subtitle}</li>')
        entries = f'<ul>{"".join(rows)}</ul>' if rows else ""
        groups.append(f'<h3 id="setlist-{number}">{heading}</h3>{entries}')
    return "".join(groups)


def concert_content(concert, title, path):
    intro = (concert.get("intro") or "").strip()
    shows = concert.get("shows") or []
    duration = (concert.get("duration") or "").strip()
    production = (concert.get("production") or "").strip()
    about = (f"<p>{escape(production)}</p>" if production else "") + (
        f'<p class="concert-intro">{escape(intro)}</p>' if intro else ""
    )
    content = (
        (f"<p>公演時間 {escape(duration)}</p>" if duration else "")
        + section("公演日程・会場", show_table(shows, path))
        + section("セットリスト", setlist_sections(concert.get("setlists") or []))
        + section("公演情報", about)
    )
    dates = sorted({show["date"] for show in shows if show.get("date")})
    date_range = "〜".join(dict.fromkeys(dates[:1] + dates[-1:]))
    venues = list(dict.fromkeys(show["venue"] for show in shows if show.get("venue")))
    description = intro or "。".join(filter(None, (title, date_range, "、".join(venues[:3]))))
    return content, description


def render_page(shell, template, path, title, description, content, *, detail=False):
    canonical = ORIGIN + path
    head = (
        f'<meta name="description" content="{escape(description)}">\n'
        f'<link rel="canonical" href="{escape(canonical)}">\n'
        f'<meta property="og:title" content="{escape(title)}">\n'
        f'<meta property="og:description" content="{escape(description)}">\n'
        f'<meta property="og:url" content="{escape(canonical)}">\n'
        '<meta property="og:type" content="website">\n'
        '<link rel="icon" href="data:,">\n'
        '<noscript><link rel="stylesheet" href="/concert-page.css"></noscript>'
    )
    page = template.format(
        path=escape(path),
        title=escape(title),
        login=escape("/login?" + urlencode({"next": path})),
        breadcrumb=(
            '<nav aria-label="公演ナビゲーション"><a href="/concerts">コンサート一覧</a></nav>'
            if detail else ""
        ),
        content=content,
        year=date.today().year,
    )
    return (
        shell.replace("<html>", '<html lang="ja" data-public-concert>', 1)
        .replace("<!-- PUBLIC_CONCERT_HEAD -->", head, 1)
        .replace("<!-- PUBLIC_CONCERT_BODY -->", "<noscript>" + page + "</noscript>", 1)
        .replace("<!-- CONCERT_TITLE -->", escape(title), 1)
    )


def generate_pages():
    shell = (WEB / "index.html").read_text(encoding="utf-8")
    for marker in ("PUBLIC_CONCERT_HEAD", "PUBLIC_CONCERT_BODY"):
        if shell.count(f"<!-- {marker} -->") != 1:
            raise ValueError(f"Flutter index.html 缺少唯一的 {marker} 標記")
    shell = re.sub(r"<!-- APP_DESCRIPTION_START -->.*?<!-- APP_DESCRIPTION_END -->",
                   "", shell, count=1, flags=re.S)
    shell = re.sub(r"<!-- APP_TITLE_START -->.*?<!-- APP_TITLE_END -->",
                   "<title><!-- CONCERT_TITLE --></title>", shell, count=1, flags=re.S)
    shell = re.sub(
        r"<!-- APP_LINKS_START -->(.*?)<!-- APP_LINKS_END -->",
        lambda match: '<template id="member-app-links">'
        + match[1].replace("<link ", "<link data-member-app-link ")
        + "</template>",
        shell, count=1, flags=re.S,
    )
    template = (ROOT / "tool/concert_page.html").read_text(encoding="utf-8")
    concerts = []
    for asset in sorted(CONCERTS.glob("*.json"), reverse=True):
        if not re.fullmatch(r"[0-9]{4}_[0-9]+", asset.stem):
            raise ValueError(f"演唱會檔名須符合 YYYY_index.json：{asset.name}")
        concert = json.loads(asset.read_text(encoding="utf-8"))
        if not isinstance(concert.get("title"), str) or not concert["title"].strip():
            raise ValueError(f"演唱會缺少 title：{asset.name}")
        concerts.append((asset.stem, concert))

    detail_dir = WEB / "concerts"
    detail_dir.mkdir(exist_ok=True)
    for previous in detail_dir.glob("*.html"):
        previous.unlink()

    list_items = []
    paths = [LIST_PATH]
    for concert_id, concert in concerts:
        path = f"{LIST_PATH}/{concert_id}"
        paths.append(path)
        year = concert_id.split("_", 1)[0]
        list_items.append(f'<li><a href="{path}">{escape(concert["title"])}</a> <small>{year}</small></li>')
        title = concert_title(concert["title"])
        content, description = concert_content(concert, title, path)
        page = render_page(shell, template, path, title, description, content, detail=True)
        (detail_dir / f"{concert_id}.html").write_text(page, encoding="utf-8")

    list_page = render_page(
        shell, template, LIST_PATH, f"{TITLE_PREFIX}一覧",
        "中島みゆきのコンサート一覧。公演日程、会場、セットリストを掲載。",
        f'<ul class="concert-list">{"".join(list_items)}</ul>',
    )
    (WEB / "concerts.html").write_text(list_page, encoding="utf-8")
    locations = "\n".join(f"  <url><loc>{escape(ORIGIN + path)}</loc></url>" for path in paths)
    (WEB / "sitemap.xml").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
        f"{locations}\n</urlset>\n",
        encoding="utf-8",
    )
    (WEB / "robots.txt").write_text(f"User-agent: *\nSitemap: {ORIGIN}/sitemap.xml\n", encoding="utf-8")
    print(f"已產生演唱會列表與 {len(concerts)} 個公開詳情頁", flush=True)


def generate_concert_index():
    entries = []
    for asset in sorted(CONCERTS.glob("*.json")):
        if not re.fullmatch(r"[0-9]{4}_[0-9]+", asset.stem):
            raise ValueError(f"演唱會檔名須符合 YYYY_index.json：{asset.name}")
        concert = json.loads(asset.read_text(encoding="utf-8"))
        title = concert.get("title")
        if not isinstance(title, str) or not title.strip():
            raise ValueError(f"演唱會缺少 title：{asset.name}")
        entries.append({"id": asset.stem, "title": title})
    (ROOT / "assets/concert_index.json").write_text(
        json.dumps(entries, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--no-pub", action="store_true", help="使用已安裝的 Flutter 依賴")
    args = parser.parse_args()
    generate_concert_index()
    command = [
        "flutter", "build", "web", "--release",
        "--dart-define=PUBLIC_CONCERTS=true",
        f"--dart-define=YUKI_ASK_URL={os.environ.get('YUKI_ASK_URL', ASK_URL)}",
    ]
    if args.no_pub:
        command.append("--no-pub")
    subprocess.run(command, cwd=ROOT, check=True)
    generate_pages()


if __name__ == "__main__":
    main()
