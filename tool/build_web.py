"""建置 Flutter Web，並由既有演唱會、歌曲、作品資源產生 Firebase Hosting 的公開頁。"""

import argparse
import json
import os
import re
import subprocess
from datetime import date
from html import escape
from pathlib import Path
from urllib.parse import quote, unquote, urlencode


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


def song_name(song):
    """songs.json 以底線代替空格。"""
    return song.replace("_", " ")


def song_path(song):
    # 「,」「&」編碼後 Firebase Hosting 會對不到檔案。
    return "/songs/" + quote(song, safe=",&")


def song_link(song, songs, label=None):
    label = escape(label or song_name(song or ""))
    return f'<a href="{escape(song_path(song))}">{label}</a>' if song in songs else label


def table(headings, rows, kind=""):
    if not rows:
        return ""
    head = "".join(f'<th scope="col">{name}</th>' for name in headings)
    # 手機版改成直排，欄名由 CSS 從 data-label 顯示。
    body = "".join(
        "<tr>" + "".join(f'<td data-label="{name}">{cell}</td>' for name, cell in zip(headings, row)) + "</tr>"
        for row in rows
    )
    return f'<table class="{kind}"><thead><tr>{head}</tr></thead><tbody>{body}</tbody></table>'


def show_table(shows, path):
    rows = []
    for show in shows:
        when = escape(show.get("date") or "")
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
        rows.append((
            f'<time datetime="{when}">{when}</time>' if when else "", escape(show.get("venue") or ""),
            escape(show.get("area") or ""), timing, setlist_link, escape(show.get("note") or ""),
        ))
    headings = ("日程", "会場", "地域", "時間", "セットリスト", "備考")
    if not any(row[4] for row in rows):
        # 夜会每場曲目相同，不需要這一欄。
        headings, rows = headings[:4] + headings[5:], [row[:4] + row[5:] for row in rows]
    return table(headings, rows, "dated")


def setlist_sections(setlists, songs):
    groups = []
    for number, setlist in enumerate(setlists, 1):
        label = (setlist.get("label") or "").strip()
        heading = f"Setlist {number}" + (f"「{escape(label)}」" if label else "")
        rows = []
        for item in setlist.get("items") or []:
            if isinstance(item, dict) and "section" in item:
                rows.append(f'<li class="part">{escape(item["section"])}</li>')
                continue
            song = item if isinstance(item, str) else item.get("song")
            if not song:
                continue
            note = item.get("note") if isinstance(item, dict) else ""
            subtitle = f" <small>{escape(note)}</small>" if note else ""
            rows.append(f"<li>{song_link(song, songs)}{subtitle}</li>")
        entries = f'<ul class="setlist">{"".join(rows)}</ul>' if rows else ""
        groups.append(f'<h3 id="setlist-{number}">{heading}</h3>{entries}')
    return "".join(groups)


def concert_content(concert, title, path, songs):
    intro = (concert.get("intro") or "").strip()
    shows = concert.get("shows") or []
    duration = (concert.get("duration") or "").strip()
    production = (concert.get("production") or "").strip()
    content = (
        (f'<p class="intro">{escape(intro)}</p>' if intro else "")
        + (f'<p class="muted">公演時間 {escape(duration)}</p>' if duration else "")
        + section("セットリスト", setlist_sections(concert.get("setlists") or [], songs))
        + section("公演日程・会場", show_table(shows, path))
        + section("制作", f'<p class="intro">{escape(production)}</p>' if production else "")
    )
    dates = sorted({show["date"] for show in shows if show.get("date")})
    date_range = "〜".join(dict.fromkeys(dates[:1] + dates[-1:]))
    venues = list(dict.fromkeys(show["venue"] for show in shows if show.get("venue")))
    description = intro or "。".join(filter(None, (title, date_range, "、".join(venues[:3]))))
    return content, description


CATEGORIES = {
    "album": "アルバム", "single": "シングル", "compilation": "コンピレーション", "video": "映像作品",
    "cassette": "カセット", "live": "ライブアルバム", "digital": "配信", "soundtrack": "サウンドトラック",
    "box": "BOX", "other": "その他",
}
# 其他粉絲網站整理的條目只給會員在 App 內查詢，不做成公開頁。
FAN_SOURCES = ("miyukimeguri.jp", "miyuki-lab")
MEMBER_NOTE = (
    '<section class="member-note"><p>{}</p>'
    '<a class="button small" href="{}" rel="nofollow">ログイン・無料登録</a></section>'
)
HOME_TITLE = "中島みゆき 非公式ファンサイト｜雪クラブ Yuki Club"
HOME_DESCRIPTION = (
    "中島みゆきさんの非公式ファンサイト「雪クラブ Yuki Club」。コンサートと夜会のセットリスト、公演日程、楽曲の収録作品、"
    "アルバムの曲目を調べられます。ファン同士で語り合えるチャットルームも。2023年開設。"
)
# 首頁文案；{concerts}、{songs}、{releases} 會換成實際數量。中英文介紹放在同一頁，不另開 App 沒有的網址。
HOME_HERO = """<div class="hero"><div>
<p class="eyebrow">中島みゆき 非公式ファンサイト</p>
<h1>中島みゆきさんの歌を、<wbr>もっと深く。</h1>
<p class="lead">雪クラブ Yuki Club は、中島みゆきさんを愛するファンが2023年から運営している非公式ファンサイトです。{concerts}のコンサート、{yakais}の夜会、{songs}曲、{releases}の作品をつなげて、「あの曲はどの公演で歌われた？」「どのアルバムに入っている？」をすぐに調べられます。</p>
<div class="actions"><a class="button" href="/login" rel="nofollow">ログイン・無料登録</a><a class="button outline" href="/concerts">コンサートを見る</a></div>
<p class="languages"><b>日本語</b><a href="/#zh" lang="zh-Hant">中文介紹</a><a href="/#en" lang="en">English</a></p>
</div><img src="/public-hero.jpg" width="512" height="512" alt=""></div>
<div class="cards">
<a class="card" href="/concerts"><strong>コンサート</strong><span>{concerts}公演のセットリスト・日程・会場</span></a>
<a class="card" href="/yakais"><strong>夜会</strong><span>{yakais}公演の曲目（1989〜2019年）</span></a>
<a class="card" href="/#songs"><strong>楽曲</strong><span>{songs}曲の収録作品と、歌われた公演</span></a>
<a class="card" href="/#releases"><strong>作品</strong><span>{releases}作品の発売日・曲目・作詞作曲</span></a>
<a class="card" href="/archive"><strong>資料室</strong><span>ラジオ・テレビ・映画・イベント・書籍の記録</span></a>
</div>"""
HOME_ABOUT = """<section><h2>雪クラブについて</h2>
<p class="lead">会員登録（無料）をすると、歌詞やファンのコメント、掲示板、チャットルーム、ミニゲーム「雪の世界」も利用できます。日本語・中国語・英語に対応しており、日本・台湾をはじめ、どなたでも参加できます。</p>
<p class="lead">公式のファンクラブではありません。最新情報やチケットは、<a href="https://www.miyuki.jp/">中島みゆき公式サイト</a>をご確認ください。</p></section>
<div class="columns">
<section id="zh" lang="zh-Hant"><h2>中島美雪 非官方粉絲網站 Yuki Club</h2>
<p>Yuki Club（雪クラブ）是由中島美雪（中島みゆき）的歌迷從 2023 年開始經營的非官方粉絲網站。我們把 {concerts} 場演唱會、{yakais} 場夜會、{songs} 首歌和 {releases} 張作品串在一起，讓你馬上查到一首歌在哪些演唱會和夜會唱過、收錄在哪張專輯。</p>
<p>免費註冊後，還能看歌詞、歌迷留言，使用留言板、聊天室和小遊戲「雪的世界」。登入後的網站支援中文、日文與英文，歡迎台灣、日本和各地的歌迷加入。</p>
<p>我們不是官方歌迷俱樂部，也不以營利為目的。最新消息與票務請以<a href="https://www.miyuki.jp/">中島美雪官方網站</a>為準。</p>
<p><a class="button outline" href="/login" rel="nofollow">登入・免費註冊</a></p></section>
<section id="en" lang="en"><h2>Miyuki Nakajima Unofficial Fan Site: Yuki Club</h2>
<p>Yuki Club (雪クラブ) is an unofficial, non-profit fan site run since 2023 by fans of the Japanese singer-songwriter Miyuki Nakajima (中島みゆき). It links {concerts} concerts, {yakais} Yakai stage shows, {songs} songs and {releases} releases, so you can quickly find where a song was performed and which album it is on.</p>
<p>With a free account you can also read lyrics and fan comments, and use the message board, chat room and the Yuki World mini game, in English, Japanese or Chinese.</p>
<p>This is not the official fan club. For news and tickets, please see the <a href="https://www.miyuki.jp/">official Miyuki Nakajima website</a>.</p>
<p><a class="button outline" href="/login" rel="nofollow">Sign in / Join free</a></p></section>
</div>"""


def login_url(path):
    return "/login" if path == "/" else "/login?" + urlencode({"next": path})


def breadcrumb(*parents):
    links = "　›　".join(f'<a href="{path}">{name}</a>' for name, path in (("ホーム", "/"), *parents))
    return f'<nav class="breadcrumb" aria-label="パンくずリスト">{links}</nav>'


def breadcrumb_ld(*items):
    return {
        "@type": "BreadcrumbList",
        "itemListElement": [
            {"@type": "ListItem", "position": number, "name": name, "item": ORIGIN + path}
            for number, (name, path) in enumerate((("雪クラブ Yuki Club", "/"), *items), 1)
        ],
    }


def split_app_shell(shell):
    """把 Flutter 的 index.html 收進 <template>，公開頁確認是會員後才原地換成 App。"""
    head = re.search(r"<head>(.*?)</head>", shell, re.S)[1]
    body = re.search(r"<body>(.*)</body>", shell, re.S)[1]
    head = re.sub(r"<!-- APP_(DESCRIPTION|TITLE)_START -->.*?<!-- APP_\1_END -->", "", head, flags=re.S)
    head = re.sub(r"<base [^>]*>|<meta charset[^>]*>|<meta name=\"google-site-verification\"[^>]*>", "", head)
    if "</template" in head + body or "flutter_bootstrap.js" not in body:
        raise ValueError("Flutter index.html 的結構無法放進公開頁")
    return (
        f'<template id="app-head">{head}</template>\n<template id="app-body">{body}</template>\n'
        "<script>\n" + MOUNT_SCRIPT + "</script>"
    )


HEAD_SCRIPT = (
    "<script>try { if (localStorage.getItem('yukiMember')) "
    "document.documentElement.classList.add('yuki-app'); } catch (_) {}</script>"
)
MOUNT_SCRIPT = """(() => {
  const showList = () => {
    const list = location.hash && document.getElementById(decodeURIComponent(location.hash.slice(1)))?.closest('details');
    if (list) { list.open = true; list.scrollIntoView(); }
  };
  const root = document.documentElement;
  const mountApp = () => {
    const part = (id) => document.importNode(document.getElementById(id).content, true);
    const head = part('app-head');
    const body = part('app-body');
    root.classList.add('yuki-app');
    document.getElementById('public-css').remove();
    document.getElementById('public-viewport').remove();
    if (!location.pathname.startsWith('/concerts')) document.title = '雪クラブ Yuki Club';
    document.head.append(head);
    document.body.replaceChildren(body);
  };
  if (root.classList.contains('yuki-app')) return mountApp();
  // 登入後按上一頁，瀏覽器會直接還原先前的公開頁，不會重新執行上面的判斷。
  window.addEventListener('pageshow', (event) => {
    try {
      if (event.persisted && !root.classList.contains('yuki-app') && localStorage.getItem('yukiMember')) mountApp();
    } catch (_) {}
  });
  // 產生網頁時不知道網址後面的參數（例如從哪場演唱會點進歌曲），登入連結要一起帶著才會回到同一頁。
  if (location.search) {
    for (const link of document.querySelectorAll('a[href^="/login?next="]')) {
      link.href = '/login?next=' + encodeURIComponent(location.pathname + location.search);
    }
  }
  showList();
  window.addEventListener('hashchange', showList);
  // 沒有登入記號時，再看 Firebase Auth 存在瀏覽器裡的登入狀態；沒有資料庫就中止，不建立空的。
  try {
    const request = indexedDB.open('firebaseLocalStorageDb');
    request.onupgradeneeded = () => request.transaction.abort();
    request.onerror = (event) => event.preventDefault();
    request.onsuccess = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains('firebaseLocalStorage')) return db.close();
      const keys = db.transaction('firebaseLocalStorage').objectStore('firebaseLocalStorage').getAllKeys();
      keys.onsuccess = () => {
        db.close();
        if (keys.result.some((key) => String(key).startsWith('firebase:authUser:'))) mountApp();
      };
    };
  } catch (_) {}
})();
"""


class PublicSite:
    def __init__(self, shell):
        self.template = (ROOT / "tool/public_page.html").read_text(encoding="utf-8")
        self.app = split_app_shell(shell)
        self.paths = []

    def write(self, path, title, description, content, json_ld):
        description = re.sub(r"\s+", " ", description).strip()
        if len(description) > 160:
            description = description[:159] + "…"
        graph = {"@context": "https://schema.org", "@graph": json_ld}
        page = self.template.format(
            title=escape(title), description=escape(description),
            canonical=escape(ORIGIN + path), origin=ORIGIN,
            json_ld=json.dumps(graph, ensure_ascii=False).replace("<", "\\u003c"),
            login=escape(login_url(path)), content=content, year=date.today().year,
            head_script=HEAD_SCRIPT, app=self.app,
        )
        file = WEB / ("index.html" if path == "/" else unquote(path).lstrip("/") + ".html")
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(page, encoding="utf-8")
        self.paths.append(path)


def load_concerts():
    concerts = []
    for asset in sorted(CONCERTS.glob("*.json"), reverse=True):
        if not re.fullmatch(r"[0-9]{4}_[0-9]+", asset.stem):
            raise ValueError(f"演唱會檔名須符合 YYYY_index.json：{asset.name}")
        concert = json.loads(asset.read_text(encoding="utf-8"))
        if not isinstance(concert.get("title"), str) or not concert["title"].strip():
            raise ValueError(f"演唱會缺少 title：{asset.name}")
        concerts.append((asset.stem, concert))
    return concerts


def load_yakais():
    """讀 App 的 MyDecoder.dart：[(代碼, 名稱, [(種類, 曲名, 補充, songId)])]，新的在前。"""
    source = (ROOT / "lib/class/MyDecoder.dart").read_text(encoding="utf-8")
    names = dict(re.findall(r'case "(y[0-9]{4})":\s*return \'(.*?)\';', source))
    yakais = []
    for yakai_id, block in re.findall(r'case "(y[0-9]{4})":\s*return \[(.*?)\];', source, re.S):
        items = []
        for raw in re.findall(r"^\s*'(.*)',", block, re.M):
            entry = raw.strip().replace("\\'", "'")
            if entry.startswith("[text]"):
                items.append(("section", re.sub(r"\s+", " ", entry[6:]).strip(), "", ""))
                continue
            shown, _, target = re.sub(r"^(//)?(\d+|MC)\s*", "", entry).partition("[song]")
            name, _, note = shown.strip().partition(" ")
            # 與 App 的 songNameToPure 相同：曲名取到第一個半形空格。
            items.append(("poem" if entry.startswith("//") else "song", name, note.strip(),
                          (target.strip() or name).split(" ")[0]))
        yakais.append((yakai_id, names[yakai_id], items))
    if not yakais:
        raise ValueError("MyDecoder.dart 讀不到夜会歌單")
    return sorted(yakais, reverse=True)


def load_releases():
    releases = json.loads((ROOT / "assets/releases.json").read_text(encoding="utf-8"))["releases"]
    public = [
        release for release in releases
        if any(not any(fan in source for fan in FAN_SOURCES) for source in release["sources"])
    ]
    return sorted(public, key=lambda release: (release["date"], release["id"]), reverse=True)


def full_list(anchor, label, body):
    """收合的完整清單；錨點放在內層，從選單點過來時由 MOUNT_SCRIPT 自動展開。"""
    return f'<details><summary>{label}</summary><div id="{anchor}">{body}</div></details>'


def write_home(site, concerts, yakais, songs, releases, performed):
    counts = {"concerts": len(concerts), "yakais": len(yakais), "songs": len(songs), "releases": len(releases)}
    concert_rows = "".join(
        f'<li><small>{cid[:4]}</small><a href="/concerts/{cid}">{escape(concert["title"])}</a></li>'
        for cid, concert in concerts[:8]
    )
    release_rows = [
        f'<li><small>{item["date"][:4]}</small><span><a href="/releases/{item["id"]}">{escape(item["title"])}</a> '
        f'<small>{CATEGORIES.get(item["category"], "")}</small></span></li>'
        for item in releases
    ]
    yakai_rows = "".join(
        f'<li><small>{yakai_id[1:]}</small><a href="/yakais/{yakai_id}">{escape(name)}</a></li>'
        for yakai_id, name, _ in yakais[:8]
    )
    ranking = sorted((song for song in songs if song in performed), key=lambda song: -len(performed[song]))
    chips = "".join(f"<li>{song_link(song, songs)}</li>" for song in ranking[:18])
    names = "".join(f"<li>{song_link(song, songs)}</li>" for song in songs)
    content = (
        HOME_HERO.format(**counts)
        + '<div class="columns">'
        + section("コンサートのセットリスト", f'<ul class="rows">{concert_rows}</ul>')
        + section("夜会の曲目", f'<ul class="rows">{yakai_rows}</ul>')
        + "</div>"
        + section("新しい作品", f'<ul class="rows two">{"".join(release_rows[:8])}</ul>')
        + section("コンサートでよく歌われた曲", f'<ul class="chips">{chips}</ul>')
        + section(
            "楽曲・作品をすべて見る",
            full_list("songs", f"楽曲一覧（{len(songs)}曲）", f'<ul class="name-list">{names}</ul>')
            + full_list("releases", f"作品一覧（{len(releases)}作品）", f'<ul class="rows">{"".join(release_rows)}</ul>'),
        )
        + HOME_ABOUT.format(**counts)
    )
    site.write("/", HOME_TITLE, HOME_DESCRIPTION, content, [
        {
            "@type": "WebSite", "@id": ORIGIN + "/#website", "url": ORIGIN + "/", "name": "雪クラブ Yuki Club",
            "alternateName": ["Yuki Club", "雪クラブ", "中島みゆき 非公式ファンサイト", "中島美雪 非官方粉絲網站"],
            "description": HOME_DESCRIPTION, "inLanguage": ["ja", "zh-Hant", "en"],
            "publisher": {"@id": ORIGIN + "/#organization"},
        },
        {
            "@type": "Organization", "@id": ORIGIN + "/#organization", "name": "Yuki Club", "url": ORIGIN + "/",
            "logo": ORIGIN + "/icons/Icon-512.png", "foundingDate": "2023",
            "sameAs": ["https://x.com/miyuki_yukiclub", "https://www.instagram.com/miyuki.yukiclub"],
        },
    ])


OTHER_LIVE_TYPES = {"tv": "テレビ", "guest": "ゲスト出演", "event": "イベント"}


def load_other_lives():
    """「其他」現場（客串、電視、活動），新的在前。"""
    lives = json.loads((ROOT / "assets/other_lives.json").read_text(encoding="utf-8"))
    return sorted(lives, key=lambda live: live["shows"][0]["date"], reverse=True)


def live_songs(live):
    return [
        (item, "") if isinstance(item, str) else (item["song"], item.get("note") or "")
        for setlist in live["setlists"] for item in setlist["items"] if isinstance(item, str) or item.get("song")
    ]


def write_other_lives(site, lives, songs):
    for live in lives:
        path = f'/live/{live["id"]}'
        shows = live["shows"]
        kind = OTHER_LIVE_TYPES[live["type"]]
        names = "、".join(f"「{song_name(song)}」" for song, _ in live_songs(live))
        dates = [show["date"] for show in shows]
        period = "〜".join(dict.fromkeys((min(dates), max(dates)))).replace("-", ".")
        facts = "".join(
            f"<dt>{label}</dt><dd>{escape(value)}</dd>"
            for label, value in (
                ("種類", kind), ("日付", period),
                *((label, "、".join(dict.fromkeys(show[key] for show in shows if show[key])))
                  for label, key in (("会場", "venue"), ("地域", "area"), ("主催・放送局", "org"))),
            ) if value
        )
        intro = live["intro"]
        note = MEMBER_NOTE.format("ログインすると、写真や曲の歌詞、ファンのコメントも見られます。", escape(login_url(path)))
        site.write(
            path, f'中島みゆき {live["title"]}（{dates[0][:4]}年）曲目',
            f'中島みゆき {live["title"]}（{period}）で歌った曲：{names}。{intro}',
            f'{breadcrumb(("コンサート", LIST_PATH), ("テレビ・ゲスト出演など", LIST_PATH + "#others"))}'
            f'<h1>中島みゆき {escape(live["title"])}</h1><dl class="facts">{facts}</dl>'
            + (f'<p class="intro">{escape(intro)}</p>' if intro else "")
            + section("曲目", setlist_sections(live["setlists"], songs).replace('<h3 id="setlist-1">Setlist 1</h3>', "", 1))
            + note,
            [breadcrumb_ld(("コンサート", LIST_PATH), (live["title"], path))],
        )


def write_concerts(site, concerts, lives, songs):
    title = f"{TITLE_PREFIX}一覧・セットリスト"
    rows = "".join(
        f'<li><small>{cid[:4]}</small><a href="/concerts/{cid}">{escape(concert["title"])}</a></li>'
        for cid, concert in concerts
    )
    other_rows = "".join(
        f'<li><small>{live["shows"][0]["date"][:4]}</small><a href="/live/{live["id"]}">{escape(live["title"])}</a></li>'
        for live in lives
    )
    site.write(
        LIST_PATH, f"{title}｜雪クラブ Yuki Club",
        f"中島みゆきのコンサート{len(concerts)}公演の一覧（{concerts[-1][0][:4]}〜{concerts[0][0][:4]}年）。公演日程、会場、セットリストを掲載。",
        f'{breadcrumb()}<h1>{title}</h1><p class="lead">{len(concerts)}公演のセットリスト、日程、会場を掲載しています。</p>'
        f'<ul class="rows">{rows}</ul>'
        f'<section id="others"><h2>テレビ・ゲスト出演など</h2><ul class="rows">{other_rows}</ul></section>',
        [breadcrumb_ld(("コンサート", LIST_PATH))],
    )
    for cid, concert in concerts:
        path = f"{LIST_PATH}/{cid}"
        title = concert_title(concert["title"])
        content, description = concert_content(concert, title, path, songs)
        note = MEMBER_NOTE.format("ログインすると、曲のページで歌詞やファンのコメントを見られます。", escape(login_url(path)))
        site.write(
            path, f"{title} セットリスト・公演日程", description,
            f'{breadcrumb(("コンサート", LIST_PATH))}<h1>{escape(title)}</h1>{content}{note}',
            [breadcrumb_ld(("コンサート", LIST_PATH), (concert["title"], path))],
        )


def write_yakais(site, yakais, songs):
    title = "中島みゆき 夜会 一覧・曲目"
    rows = "".join(
        f'<li><small>{yakai_id[1:]}</small><a href="/yakais/{yakai_id}">{escape(name)}</a></li>'
        for yakai_id, name, _ in yakais
    )
    site.write(
        "/yakais", f"{title}｜雪クラブ Yuki Club",
        f"中島みゆきの「夜会」「夜会工場」{len(yakais)}公演の一覧（{yakais[-1][0][1:]}〜{yakais[0][0][1:]}年）。各公演の曲目を掲載。",
        f'{breadcrumb()}<h1>{title}</h1><p class="lead">「夜会」「夜会工場」{len(yakais)}公演の曲目を掲載しています。</p>'
        f'<ul class="rows">{rows}</ul>',
        [breadcrumb_ld(("夜会", "/yakais"))],
    )
    for yakai_id, name, items in yakais:
        path = f"/yakais/{yakai_id}"
        year = yakai_id[1:]
        info = json.loads((ROOT / f"assets/yakais/{yakai_id}.json").read_text(encoding="utf-8"))
        shows = [{**show, "setlist": None} for show in info["shows"]]
        rows, numbers = [], {"song": 0, "poem": 0}  # 詩詞另外編號，與 App 相同
        for kind, text, note, song in items:
            if kind == "section":
                rows.append(f'<li class="part">{escape(text)}</li>')
                continue
            numbers[kind] += 1
            label = song_link(song, songs, song_name(text))
            rows.append(f'<li class="{kind}"><small>{numbers[kind]}.</small> {label}{f" <small>{escape(song_name(note))}</small>" if note else ""}</li>')
        number = numbers["song"]
        first = "、".join(list(dict.fromkeys(song_name(text) for kind, text, _, _ in items if kind == "song"))[:6])
        member = MEMBER_NOTE.format("ログインすると、曲のページで歌詞やファンのコメントを見られます。", escape(login_url(path)))
        site.write(
            path, f"{name}（{year}年）曲目・公演日程｜中島みゆき",
            f"中島みゆき {name}（{year}年）の曲目と公演日程。{first}など全{number}曲を上演順に、全{len(shows)}公演の日程・会場とともに掲載。",
            f'{breadcrumb(("夜会", "/yakais"))}<h1>中島みゆき {escape(name)}</h1>'
            f'<p class="lead">{year}年に上演された{"夜会工場" if "夜会工場" in name else "夜会"}の曲目です（全{number}曲）。</p>'
            f'<p class="intro">{escape(info["intro"])}</p>'
            + (f'<p class="muted">公演時間 {escape(info["duration"])}</p>' if info["duration"] else "")
            + section("曲目", f'<ul class="setlist">{"".join(rows)}</ul>')
            + section(f"公演日程・会場（全{len(shows)}公演）", show_table(shows, path))
            + section("制作", f'<p class="intro">{escape(info["production"])}</p>' if info["production"] else "")
            + member,
            [breadcrumb_ld(("夜会", "/yakais"), (name, path))],
        )


def track_song(track):
    return track.get("songId") or ""


def write_releases(site, releases, songs):
    for item in releases:
        path = f'/releases/{item["id"]}'
        kind = CATEGORIES.get(item["category"], "作品")
        name = f'{item["artist"]}『{item["title"]}』'
        tracks = item["tracks"]
        track_rows = [
            (escape(track["position"]),
             song_link(track_song(track), songs, track["title"])
             + (f' <small>{escape(track["note"])}</small>' if track.get("note") else ""),
             escape(" / ".join(dict.fromkeys(filter(None, (track.get("lyricist"), track.get("composer")))))),
             escape(track.get("arranger") or ""))
            for track in tracks
        ]
        official = next(source for source in item["sources"] if not any(fan in source for fan in FAN_SOURCES))
        partial = '<p class="muted">中島みゆき関連の曲のみ掲載しています。</p>' if item.get("partialTracklist") else ""
        first = "、".join(dict.fromkeys(track["title"] for track in tracks[:6]))
        site.write(
            path, f"{name}曲目・発売日｜{kind}",
            f"{name}（{item['date']}発売、{kind}）の収録曲一覧。{first}など{sum('特典' not in track['position'] for track in tracks)}トラック。作詞・作曲・編曲も掲載。",
            f'{breadcrumb(("作品", "/#releases"))}<h1>{escape(item["title"])}</h1><dl class="facts">'
            f'<dt>アーティスト</dt><dd>{escape(item["artist"])}</dd><dt>種類</dt><dd>{kind}</dd>'
            f'<dt>発売日</dt><dd><time datetime="{item["date"]}">{item["date"]}</time></dd>'
            + (f'<dt>価格</dt><dd>{"<br>".join(map(escape, item["price"]))}</dd>' if item.get("price") else "")
            + f'<dt>出典</dt><dd><a href="{escape(official)}">公式情報を見る</a></dd></dl>'
            + section("収録曲", partial + table(("No.", "曲名", "作詞 / 作曲", "編曲"), track_rows, "numbered")),
            [breadcrumb_ld((item["title"], path))],
        )


INSTRUMENTAL = re.compile(r"inst|インスト", re.IGNORECASE)
TIE_UP = re.compile(r".*(?:主題歌|エンディングテーマ|イメージソング|挿入歌)")


def counted(number, unit):
    return f"{number}{'つ' if number < 10 else ''}の{unit}"


def work_name(title):
    return title if "『" in title else f"『{title}』"


def concert_name(title):
    return f"『{title}』" if "「" in title else f"「{title}」"


def tie_up_notes(entries):
    """曲目備註中的主題歌等資料；同一部作品只留一種寫法。"""
    found = {}
    for _, track in entries:
        if match := TIE_UP.match(track.get("note") or ""):
            found.setdefault(re.sub(r"[-\s]", "", match[0]), match[0])
    return [note for key, note in found.items() if not any(key != other and key in other for other in found)]


def performance(entries, song):
    """entries 為 [(歌, 段落, 備註)]；回傳 (第幾首, 段落, 備註, 前一首, 後一首)，優先取有唱的那次。"""
    hits = [index for index, entry in enumerate(entries) if entry[0] == song]
    index = next((hit for hit in hits if not INSTRUMENTAL.search(entries[hit][2])), hits[0])
    # 比賽型演出的其他曲目是別的參賽者唱的，不當成前後曲。
    contest = "地区代表" in entries[index][2]
    before = next((name for name, _, _ in reversed(entries[:index]) if name != song), "")
    after = next((name for name, _, _ in entries[index + 1:] if name != song), "")
    return (index + 1, entries[index][1], entries[index][2], *(("", "") if contest else (before, after)))


def concert_row(cid, concert, song, songs):
    setlists = []
    for number, setlist in enumerate(concert.get("setlists") or [], 1):
        entries, part = [], ""
        for item in setlist.get("items") or []:
            if isinstance(item, dict) and "section" in item:
                part = item["section"]
            elif isinstance(item, str) or item.get("song"):
                entries.append((item, part, "") if isinstance(item, str) else (item["song"], part, item.get("note") or ""))
        if entries:
            setlists.append((number, entries))
    sung = [(number, entries) for number, entries in setlists if any(entry[0] == song for entry in entries)]
    number, entries = sung[0]
    order, part, note, before, after = performance(entries, song)
    remarks = ["アンコール" if part.startswith("アンコール") else "", note, "一部の公演のみ" if len(sung) < len(setlists) and "一部" not in note else ""]
    path = f"/concerts/{cid}"
    return (
        f"{cid[:4]}年", f'<a href="{path}">{escape(concert["title"])}</a>',
        f'<a href="{path}#setlist-{number}">{order}曲目</a>（全{len(entries)}曲）',
        song_link(before, songs), song_link(after, songs), escape("、".join(filter(None, remarks))),
    )


def yakai_entries(items):
    entries, scene = [], ""
    for kind, text, note, target in items:
        if kind != "section":
            entries.append((target, scene, note.strip("（）() ")))
        elif text != "MC":
            scene = text
    return entries


def yakai_row(yakai_id, name, items, song, songs):
    entries = yakai_entries(items)
    order, scene, note, before, after = performance(entries, song)
    return (
        f"{yakai_id[1:]}年", f'<a href="/yakais/{yakai_id}">{escape(name)}</a>',
        f"{order}曲目（全{len(entries)}曲）", song_link(before, songs), song_link(after, songs),
        escape(scene), escape(note),
    )


def song_release_rows(entries):
    rows = {}
    for item, track in entries:
        _, arrangers, remarks = rows.setdefault(item["id"], (item, {}, {}))
        arrangers[track.get("arranger") or ""] = remarks[track.get("note") or ""] = None
    return [
        (f'<time datetime="{item["date"]}">{item["date"]}</time>',
         f'<a href="/releases/{item["id"]}">{escape(item["title"])}</a>'
         + ("" if item["artist"] == "中島みゆき" else f' <small>{escape(item["artist"])}</small>'),
         CATEGORIES.get(item["category"], ""), escape("、".join(filter(None, arrangers))),
         escape("、".join(filter(None, remarks))))
        for item, arrangers, remarks in rows.values()
    ]


def chip_section(heading, others, song, songs):
    chips = "".join(
        f"<li>{song_link(other, songs)}</li>"
        for other in [other for other in dict.fromkeys(others) if other in songs and other != song][:24]
    )
    return section(escape(heading), f'<ul class="chips">{chips}</ul>') if chips else ""


def same_scene(name, items, song, songs):
    entries = yakai_entries(items)
    scene = performance(entries, song)[1]
    others = [target for target, part, _ in entries if part == scene]
    return chip_section(f"{name} {scene}のほかの曲".replace(" の", "の"), others, song, songs)


def same_release(entries, song, songs):
    """最早收錄這首歌的中島みゆき專輯（沒有就取單曲等其他作品）裡的其他歌。"""
    works = sorted(
        (item for item, _ in entries if item["artist"] == "中島みゆき" and item["category"] != "video"),
        key=lambda item: item["category"] != "album",
    )
    for item in works:
        kind = CATEGORIES.get(item["category"], "作品")
        heading = ("" if item["title"].startswith(kind) else kind) + work_name(item["title"]) + "のほかの曲"
        if chips := chip_section(heading, map(track_song, item["tracks"]), song, songs):
            return chips
    return ""


def write_songs(site, songs, included, performed, staged, concerts, yakais, lives, released):
    """released：每首歌在全部資料（含不公開條目）中最早的發售日。"""
    concert_info = dict(concerts)
    yakai_info = {yakai_id: (name, items) for yakai_id, name, items in yakais}
    readings = json.loads((ROOT / "assets/song_kana.json").read_text(encoding="utf-8"))
    for song in songs:
        path = song_path(song)
        name = song_name(song)
        kana = readings.get(song, "")
        heading = f"<h1>{escape(name)}</h1>"
        if kana:
            # 歌名後面的括號就是讀音時（「根雪（ねゆき）」），只留前面的歌名
            name = re.sub(f"[（(]{re.escape(kana)}[）)]$", "", name)
            short = " short" if len(name) <= 10 else ""
            heading = f'<div class="song-title{short}"><h1>{escape(name)}</h1><p>{escape(kana)}</p></div>'
        entries = included.get(song, [])
        shows = performed.get(song, [])
        stages = staged.get(song, [])
        credit = {
            key: next((track[key] for _, track in entries if track.get(key)), "") for key in ("lyricist", "composer")
        }
        tie_ups = tie_up_notes(entries)
        facts = "".join(
            f"<dt>{label}</dt><dd>{escape(value)}</dd>"
            for label, value in (
                ("作詞", credit["lyricist"]), ("作曲", credit["composer"]), ("タイアップ", "、".join(tie_ups)),
            ) if value
        )
        works = list(dict.fromkeys(item["title"] for item, _ in entries))
        summary = "、".join(filter(None, (
            work_name(works[0]) + (f"など{len(works)}作品に収録" if len(works) > 1 else "に収録") if works else "",
            f"{counted(len(shows), 'コンサート')}で演奏" if shows else "",
            f"{counted(len(stages), '夜会')}で上演" if stages else "",
        )))
        story = [f"中島みゆきの楽曲。{summary}。"]
        # 有更早但不公開的作品時，不寫最早收錄於哪一張。
        if entries and entries[0][0]["date"] <= released[song]:
            first = entries[0][0]
            artist = "" if first["artist"] == "中島みゆき" else f"{first['artist']}の"
            kind = CATEGORIES.get(first["category"], "作品")
            year, month = first["date"].split("-")[:2]
            story.append(
                f"最も古い収録作品は、{year}年{int(month)}月発売の{artist}"
                f"{'' if first['title'].startswith(kind) else kind}{work_name(first['title'])}です。"
            )
        if len(shows) > 1:
            newest, oldest = (f"{cid[:4]}年の{concert_name(concert_info[cid]['title'])}" for cid in (shows[0], shows[-1]))
            story.append(f"当サイトに掲載しているセットリストでは、{oldest}が最も古く、{newest}が最も新しい演奏です。")
        concert_rows = [concert_row(cid, concert_info[cid], song, songs) for cid in shows]
        yakai_rows = [yakai_row(yakai_id, *yakai_info[yakai_id], song, songs) for yakai_id in stages]
        live_rows = [
            (f'{live["shows"][0]["date"][:4]}年', f'<a href="/live/{live["id"]}">{escape(live["title"])}</a>',
             OTHER_LIVE_TYPES[live["type"]], escape(remark))
            for live in lives for sung, remark in live_songs(live) if sung == song
        ]
        note = MEMBER_NOTE.format("ログインすると、この曲の歌詞やファンのコメントを見られます。", escape(login_url(path)))
        json_ld = {"@type": "MusicComposition", "name": name, "url": ORIGIN + path}
        if kana:
            json_ld["alternateName"] = kana
        for key in ("lyricist", "composer"):
            if credit[key]:
                json_ld[key] = {"@type": "Person", "name": credit[key]}
        topics = "・".join(filter(None, (
            "収録アルバム" if entries else "", "コンサート" if shows else "", "夜会" if stages else "",
        )))
        site.write(
            path, f"{name}｜中島みゆき {topics}",
            f"中島みゆきの楽曲「{name}」{f'（{kana}）' if kana else ''}。{''.join(f'{tie_up}。' for tie_up in tie_ups[:1])}{summary}。"
            + ("歌われた公演の曲順と前後の曲も掲載。" if shows or stages else "発売日・編曲・同じ作品のほかの曲も掲載。"),
            f'{breadcrumb(("楽曲", "/#songs"))}{heading}'
            f'<p class="lead">{escape("".join(story))}</p>'
            + (f'<dl class="facts">{facts}</dl>' if facts else "")
            + section("収録作品", table(("発売日", "作品", "種類", "編曲", "備考"), song_release_rows(entries), "dated"))
            + section("歌われたコンサート", table(("年", "公演", "曲順", "前の曲", "次の曲", "備考"), concert_rows, "stages"))
            + section("歌われた夜会", table(("年", "公演", "曲順", "前の曲", "次の曲", "場面", "歌"), yakai_rows, "stages"))
            + section("テレビ・ゲスト出演などでの歌唱", table(("年", "番組・公演", "種類", "備考"), live_rows, "stages"))
            + (same_release(entries, song, songs)
               or (same_scene(*yakai_info[stages[0]], song, songs) if stages else ""))
            + note,
            [breadcrumb_ld((name, path)), json_ld],
        )


# 「資料室」的分類與標示，文字與 App 的 app_ja.arb 相同；分類代號就是網址的 ?type=。
ARCHIVE_TYPES = {"releases": "作品", "radio": "ラジオ", "tv": "テレビ", "movies": "映画", "events": "イベント"}
ARCHIVE_GROUPS = {
    "radio": {"host": "司会", "guest": "ゲスト"},
    "tv": {"appear": "出演", "voice": "声のみ", "feature": "特集"},
}
ARCHIVE_TAGS = {
    "host": "司会", "message": "メッセージ", "tribute": "トリビュート", "exhibition": "展示", "fanclub": "ファンクラブ",
    "bonus": "劇場限定映像", "novel": "小説", "essay": "エッセイ", "lyrics": "歌詞集", "poetry": "詩集",
    "script": "シナリオ", "photobook": "写真集", "picture_book": "絵本", "talk": "対談集",
}
# 網址的 ?type= 是哪一類就只顯示那一類，不帶則為作品，與 App 相同；沒有 JavaScript 時全部列出。
ARCHIVE_SCRIPT = """<script>(() => {
  const type = new URLSearchParams(location.search).get('type');
  const shown = document.getElementById('archive-' + type) || document.getElementById('archive-releases');
  for (const part of document.querySelectorAll('[id^="archive-"]')) part.hidden = part !== shown;
  document.querySelector(`.tabs a[href$="=${shown.id.slice(8)}"]`).setAttribute('aria-current', 'page');
})();</script>"""


def load_archive(name):
    items = json.loads((ROOT / f"assets/archive/{name}.json").read_text(encoding="utf-8"))
    return sorted(items, key=lambda item: item["date"], reverse=True)


def archive_entries(item):
    """與 ArchiveItem.loadEntries 相同：次數多的節目另外存成一個檔。"""
    if item.get("entries") or item.get("songs"):
        return item.get("entries") or []
    return json.loads((ROOT / f'assets/archive/entries/{item["id"]}.json').read_text(encoding="utf-8"))


def archive_period(item):
    start, end = item["date"], item.get("end")
    if end and end[:4] == start[:4]:
        end = end[5:]
    return "〜".join(filter(None, (start, end))).replace("-", ".")


def archive_facts(item):
    count = f'全{item["count"]}回' if item.get("count") else ""
    return [archive_period(item), *filter(None, (item.get("place"), item.get("time"), count))]


def archive_songs(items, songs):
    names = [
        song_link(song, songs) if isinstance(song, str)
        else escape(song["title"] + (f'（{song["artist"]}）' if song.get("artist") else ""))
        for song in items or []
    ]
    return f'<p class="muted">♪ {" / ".join(names)}</p>' if names else ""


def archive_list(kind, items):
    rows, year = [], ""
    for item in items:
        if item["date"][:4] != year:
            year = item["date"][:4]
            rows.append(f'<li class="part">{year}年</li>')
        title = escape(item["title"])
        if item.get("id"):
            title = f'<a href="/archive/{kind}/{item["id"]}">{title}</a>'
        elif item.get("live"):
            title = f'<a href="/live/{item["live"]}">{title}</a>'
        tags = "・".join(ARCHIVE_TAGS[tag] for tag in item.get("tags") or [])
        note = f'<p>{escape(item["note"])}</p>' if item.get("note") else ""
        facts = escape("　".join(filter(None, (*archive_facts(item), tags))))
        rows.append(f'<li><strong>{title}</strong><small>{facts}</small>{note}</li>')
    return f'<ul class="records">{"".join(rows)}</ul>'


def write_archive(site, releases, songs):
    """「資料室」不顯示圖片，登入後才看得到。"""
    data = {kind: load_archive(kind) for kind in ARCHIVE_TYPES if kind != "releases"}
    books = load_archive("books")
    works = [item for item in releases if item["artist"] == "中島みゆき"]
    tabs = "".join(f'<a href="/archive?type={kind}">{name}</a>' for kind, name in ARCHIVE_TYPES.items())
    work_rows = "".join(
        f'<li><small>{item["date"][:4]}</small><span><a href="/releases/{item["id"]}">{escape(item["title"])}</a> '
        f'<small>{CATEGORIES.get(item["category"], "")}</small></span></li>'
        for item in works
    )
    parts = {"releases": f'<h3>アルバム・シングル・映像作品</h3><ul class="rows">{work_rows}</ul>'
                         f'<h3>書籍</h3>{archive_list("releases", books)}'}
    for kind, items in data.items():
        groups = ARCHIVE_GROUPS.get(kind)
        parts[kind] = "".join(
            f'<h3>{name}</h3>{archive_list(kind, [item for item in items if item["group"] == group])}'
            for group, name in groups.items()
        ) if groups else archive_list(kind, items)
    title = "中島みゆき 資料室：ラジオ・テレビ・映画・イベント・書籍"
    note = MEMBER_NOTE.format("ログインすると、ジャケットや番組の写真、ポスターも見られます。", escape(login_url("/archive")))
    site.write(
        "/archive", f"{title}｜雪クラブ Yuki Club",
        f"中島みゆきの資料室。オールナイトニッポンなどのラジオ出演{len(data['radio'])}件、テレビ{len(data['tv'])}件、"
        f"劇場版などの映画{len(data['movies'])}件、展覧会や「歌縁」などのイベント{len(data['events'])}件、著書{len(books)}冊を年代順に掲載。",
        f'{breadcrumb()}<h1>中島みゆき 資料室</h1>'
        '<p class="lead">作品と書籍、ラジオ・テレビの出演、劇場版、展覧会などのイベントを、新しい順に掲載しています。</p>'
        f'<nav class="tabs" aria-label="資料室の分類">{tabs}</nav>'
        + "".join(f'<section id="archive-{kind}"><h2>{ARCHIVE_TYPES[kind]}</h2>{body}</section>' for kind, body in parts.items())
        + ARCHIVE_SCRIPT + note,
        [breadcrumb_ld(("資料室", "/archive"))],
    )
    for kind, items in {"releases": books, **data}.items():
        for item in items:
            if item.get("id"):
                write_archive_item(site, kind, item, songs)


def write_archive_item(site, kind, item, songs):
    path = f'/archive/{kind}/{item["id"]}'
    label = "書籍" if kind == "releases" else ARCHIVE_TYPES[kind]
    count = f'全{item["count"]}回' if item.get("count") else ""
    facts = "".join(
        f"<dt>{name}</dt><dd>{escape(value)}</dd>"
        for name, value in (
            ("日付", archive_period(item)), ("出版社" if kind == "releases" else "放送局・会場", item.get("place")),
            ("時間", item.get("time")), ("回数", count),
        ) if value
    )
    people = "ゲスト" if kind == "radio" else "出演"
    rows, year = [], ""
    entries = archive_entries(item)
    for entry in entries:
        if len(entries) > 40 and entry["date"][:4] != year:
            year = entry["date"][:4]
            rows.append(f'<li class="part">{year}年</li>')
        head = "　".join(filter(None, (entry.get("label"), entry.get("place"), "再放送・再上映" if entry.get("rerun") else "")))
        lines = filter(None, (f'{people}：{entry["people"]}' if entry.get("people") else "", entry.get("note")))
        body = "\n".join(lines)
        rows.append(
            f"<li><strong>{archive_period(entry)}</strong>{f'<small>{escape(head)}</small>' if head else ''}"
            + (f'<p>{escape(body)}</p>' if body else "") + archive_songs(entry.get("songs"), songs) + "</li>"
        )
    note, about = item.get("note") or "", item.get("about") or ""
    name = item["title"] if re.search("中島みゆき|夜会", item["title"]) else f'{item["title"]}｜中島みゆき'
    member = MEMBER_NOTE.format("ログインすると、写真や曲の歌詞、ファンのコメントも見られます。", escape(login_url(path)))
    site.write(
        path, f"{name} {label}",
        "。".join(filter(None, (f'{item["title"]}（{"、".join(archive_facts(item))}）', note.rstrip("。"),
                               f"放送・公演など{len(entries)}件の記録を掲載" if kind != "releases" and len(entries) > 1 else ""))) + "。",
        f'{breadcrumb(("資料室", "/archive"), (ARCHIVE_TYPES[kind], f"/archive?type={kind}"))}<h1>{escape(item["title"])}</h1>'
        + (f'<p class="lead">{escape(note)}</p>' if note else "")
        + f'<dl class="facts">{facts}</dl>'
        + section("紹介", f'<p class="intro">{escape(about)}</p>' if about else "")
        + section("曲目", archive_songs(item.get("songs"), songs))
        + section("記録", f'<ul class="records">{"".join(rows)}</ul>' if rows else "")
        + member,
        [breadcrumb_ld(("資料室", "/archive"), (item["title"], path))],
    )


def generate_pages():
    shell = (WEB / "index.html").read_text(encoding="utf-8")
    if "APP_TITLE_START" not in shell:
        raise ValueError("build/web/index.html 不是 Flutter 剛建置的版本，請重新建置")
    # App 本體：登入、聊天等沒有公開頁的網址由 firebase.json 導到這裡，不讓搜尋引擎收錄。
    (WEB / "app.html").write_text(
        shell.replace("<head>", '<head>\n  <meta name="robots" content="noindex">', 1), encoding="utf-8"
    )

    concerts = load_concerts()
    yakais = load_yakais()
    lives = load_other_lives()
    releases = load_releases()
    released = {}
    for item in sorted(
        json.loads((ROOT / "assets/releases.json").read_text(encoding="utf-8"))["releases"],
        key=lambda item: item["date"],
    ):
        for track in item["tracks"]:
            released.setdefault(track_song(track), item["date"])
    included, performed, staged = {}, {}, {}
    for item in reversed(releases):
        for track in item["tracks"]:
            included.setdefault(track_song(track), []).append((item, track))
    for concert_id, concert in concerts:
        for setlist in concert.get("setlists") or []:
            for item in setlist.get("items") or []:
                song = item if isinstance(item, str) else item.get("song")
                if song and concert_id not in performed.setdefault(song, []):
                    performed[song].append(concert_id)
    for yakai_id, _, items in yakais:
        for kind, _, _, song in items:
            if kind != "section" and yakai_id not in staged.setdefault(song, []):
                staged[song].append(yakai_id)
    all_songs = json.loads((ROOT / "songs.json").read_text(encoding="utf-8"))["allSongs"]
    songs = dict.fromkeys(song for song in all_songs if song in included or song in performed or song in staged)

    # flutter build 不會清掉上次產生的公開頁，先刪除，避免停用的網址又被部署。
    for previous in WEB.glob("**/*.html"):
        if 'id="public-page"' in previous.read_text(encoding="utf-8"):
            previous.unlink()
    site = PublicSite(shell)
    write_home(site, concerts, yakais, songs, releases, performed)
    write_concerts(site, concerts, lives, songs)
    write_other_lives(site, lives, songs)
    write_yakais(site, yakais, songs)
    write_songs(site, songs, included, performed, staged, concerts, yakais, lives, released)
    write_releases(site, releases, songs)
    write_archive(site, releases, songs)

    locations = "\n".join(f"  <url><loc>{escape(ORIGIN + path)}</loc></url>" for path in site.paths)
    (WEB / "sitemap.xml").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
        f"{locations}\n</urlset>\n",
        encoding="utf-8",
    )
    (WEB / "robots.txt").write_text(f"User-agent: *\nSitemap: {ORIGIN}/sitemap.xml\n", encoding="utf-8")
    print(f"已產生 {len(site.paths)} 個公開頁：演唱會 {len(concerts)}、其他現場 {len(lives)}、夜会 {len(yakais)}、歌曲 {len(songs)}、作品 {len(releases)}、"
          f"資料室 {sum(path.startswith('/archive') for path in site.paths)}", flush=True)


def generate_concert_index():
    entries = []
    for asset in sorted(CONCERTS.glob("*.json")):
        if not re.fullmatch(r"[0-9]{4}_[0-9]+", asset.stem):
            raise ValueError(f"演唱會檔名須符合 YYYY_index.json：{asset.name}")
        concert = json.loads(asset.read_text(encoding="utf-8"))
        title = concert.get("title")
        if not isinstance(title, str) or not title.strip():
            raise ValueError(f"演唱會缺少 title：{asset.name}")
        # 第一場的日期，「現場」頁用來排序
        date = min((show["date"] for show in concert.get("shows") or []), default=None)
        entries.append({"id": asset.stem, "title": title, "date": date})
    (ROOT / "assets/concert_index.json").write_text(
        json.dumps(entries, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )


def slim_releases():
    # legacyArchive（舊網站原文封存）占檔案八成但 App 用不到，不放進網站，開歌曲頁才不會停頓。
    asset = WEB / "assets/assets/releases.json"
    releases = json.loads(asset.read_text(encoding="utf-8"))["releases"]
    asset.write_text(
        json.dumps({"releases": releases}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--no-pub", action="store_true", help="使用已安裝的 Flutter 依賴")
    args = parser.parse_args()
    generate_concert_index()
    command = [
        "flutter", "build", "web", "--release", "--wasm",
        "--dart-define=PUBLIC_CONCERTS=true",
        f"--dart-define=YUKI_ASK_URL={os.environ.get('YUKI_ASK_URL', ASK_URL)}",
    ]
    if args.no_pub:
        command.append("--no-pub")
    subprocess.run(command, cwd=ROOT, check=True)
    slim_releases()
    generate_pages()


if __name__ == "__main__":
    main()
