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
    """songs.json 以底線代替空格；"You_don"t_know" 的引號是舊資料的撇號。"""
    return song.replace("_", " ").replace('"', "'")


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
    return table(("日程", "会場", "地域", "時間", "セットリスト", "備考"), rows, "dated")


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
JA = {
    "lang": "ja", "home": "/", "nav_label": "メインメニュー",
    "nav_concerts": "コンサート", "nav_songs": "楽曲", "nav_releases": "作品", "login_label": "ログイン",
    "footer_unofficial": "当サイトは中島みゆきさんの非公式ファンサイトです。営利を目的とせず、ご本人、株式会社ヤマハミュージックエンタテインメントホールディングスおよび関連会社とは一切関係ありません。",
    "footer_rights": "楽曲・歌詞・映像・写真等の著作権は、株式会社ヤマハミュージックエンタテインメントホールディングスおよび各権利者に帰属します。",
    "footer_site": "サイトのデザイン・機能・当サイトが編集した内容",
}
HOMES = {
    "/": {
        **JA,
        "title": "中島みゆき 非公式ファンサイト｜雪クラブ Yuki Club",
        "description": "中島みゆきさんの非公式ファンサイト「雪クラブ Yuki Club」。コンサートのセットリストと公演日程、楽曲の収録作品、アルバムの曲目を調べられます。ファン同士で語り合えるチャットルームも。2023年開設。",
        "eyebrow": "中島みゆき 非公式ファンサイト",
        "h1": "中島みゆきさんの歌を、<wbr>もっと深く。",
        "lead": "雪クラブ Yuki Club は、中島みゆきさんを愛するファンが2023年から運営している非公式ファンサイトです。{concerts}のコンサート、{songs}曲、{releases}の作品をつなげて、「あの曲はどの公演で歌われた？」「どのアルバムに入っている？」をすぐに調べられます。",
        "join": "ログイン・無料登録", "browse": "コンサートを見る",
        "cards": ("コンサート", "{concerts}公演のセットリスト・日程・会場", "楽曲", "{songs}曲の収録作品と、歌われたコンサート", "作品", "{releases}作品の発売日・曲目・作詞作曲"),
        "recent": "コンサートのセットリスト", "new": "新しい作品", "top": "コンサートでよく歌われた曲",
        "about": "雪クラブについて",
        "about_text": ("会員登録（無料）をすると、歌詞やファンのコメント、掲示板、チャットルーム、ミニゲーム「雪の世界」も利用できます。日本語・中国語・英語に対応しており、日本・台湾をはじめ、どなたでも参加できます。",
                       '公式のファンクラブではありません。最新情報やチケットは、<a href="https://www.miyuki.jp/">中島みゆき公式サイト</a>をご確認ください。'),
    },
    "/zh": {
        "lang": "zh-Hant", "home": "/zh", "nav_label": "主選單",
        "nav_concerts": "演唱會", "nav_songs": "歌曲", "nav_releases": "作品", "login_label": "登入",
        "footer_unofficial": "本站是中島美雪的非官方粉絲團，不以營利為目的，與中島美雪本人、Yamaha Music Entertainment Holdings, Inc. 及相關公司沒有隸屬或合作關係。",
        "footer_rights": "歌曲、歌詞、影像、照片等作品的著作權，屬於 Yamaha Music Entertainment Holdings, Inc. 及各權利人。",
        "footer_site": "網站設計、功能與本站整理編寫的內容",
        "title": "中島美雪 非官方粉絲網站｜Yuki Club 雪クラブ",
        "description": "中島美雪（中島みゆき）的非官方粉絲網站 Yuki Club 雪クラブ。查詢歷年演唱會歌單與場次、歌曲收錄在哪些專輯，並和其他歌迷在聊天室交流。支援中文、日文、英文，2023 年成立。",
        "eyebrow": "中島美雪 非官方粉絲網站",
        "h1": "更靠近<wbr>中島美雪的歌",
        "lead": "Yuki Club（雪クラブ）是由中島美雪（中島みゆき）的歌迷從 2023 年開始經營的非官方粉絲網站。我們把 {concerts} 場演唱會、{songs} 首歌和 {releases} 張作品串在一起，讓你馬上查到一首歌在哪些演唱會唱過、收錄在哪張專輯。",
        "join": "登入・免費註冊", "browse": "看演唱會歌單",
        "cards": ("演唱會", "{concerts} 場演唱會的歌單、日期與場地", "歌曲", "{songs} 首歌的收錄作品與演唱紀錄", "作品", "{releases} 張作品的發行日、曲目與詞曲作者"),
        "recent": "演唱會歌單", "new": "最新作品", "top": "演唱會最常唱的歌",
        "about": "關於 Yuki Club",
        "about_text": ("免費註冊後，還能看歌詞、歌迷留言，使用留言板、聊天室和小遊戲「雪的世界」。網站支援中文、日文與英文，歡迎台灣、日本和各地的歌迷加入。演唱會、歌曲與作品的公開資料頁目前以日文呈現。",
                       '我們不是官方歌迷俱樂部。最新消息與票務請以<a href="https://www.miyuki.jp/">中島美雪官方網站</a>為準。'),
    },
    "/en": {
        "lang": "en", "home": "/en", "nav_label": "Main menu",
        "nav_concerts": "Concerts", "nav_songs": "Songs", "nav_releases": "Releases", "login_label": "Sign in",
        "footer_unofficial": "An unofficial, non-profit fan site for Miyuki Nakajima. Not affiliated with or endorsed by Miyuki Nakajima, Yamaha Music Entertainment Holdings, Inc., or related companies.",
        "footer_rights": "Songs, lyrics, videos and photos belong to Yamaha Music Entertainment Holdings, Inc. and their respective owners.",
        "footer_site": "Site design, features and original compiled content",
        "title": "Miyuki Nakajima Unofficial Fan Site | Yuki Club",
        "description": "Yuki Club is an unofficial fan site for Japanese singer-songwriter Miyuki Nakajima (中島みゆき). Browse concert setlists and dates, songs and albums, and chat with other fans. Since 2023.",
        "eyebrow": "Miyuki Nakajima unofficial fan site",
        "h1": "Closer to the songs of Miyuki Nakajima",
        "lead": "Yuki Club (雪クラブ) is an unofficial fan site run since 2023 by fans of the Japanese singer-songwriter Miyuki Nakajima (中島みゆき). It links {concerts} concerts, {songs} songs and {releases} releases, so you can quickly find where a song was performed and which album it is on.",
        "join": "Sign in / Join free", "browse": "Browse concerts",
        "cards": ("Concerts", "Setlists, dates and venues for {concerts} concerts", "Songs", "Releases and live performances for {songs} songs", "Releases", "Dates, track lists and credits for {releases} releases"),
        "recent": "Concert setlists", "new": "Latest releases", "top": "Most performed in concert",
        "about": "About Yuki Club",
        "about_text": ("With a free account you can also read lyrics and fan comments, and use the message board, chat room and the Yuki World mini game. The site is available in Japanese, Chinese and English, and fans everywhere are welcome. The public concert, song and release pages are currently in Japanese.",
                       'This is not the official fan club. For news and tickets, please see the <a href="https://www.miyuki.jp/">official Miyuki Nakajima website</a>.'),
    },
}


def login_url(path):
    return "/login" if path in HOMES else "/login?" + urlencode({"next": path})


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

    def write(self, path, title, description, content, json_ld, *, text=JA, app=True, alternates=""):
        description = re.sub(r"\s+", " ", description).strip()
        if len(description) > 160:
            description = description[:159] + "…"
        graph = {"@context": "https://schema.org", "@graph": json_ld}
        page = self.template.format(
            **{key: value for key, value in text.items() if key.startswith(("nav_", "footer_", "login_"))},
            lang=text["lang"], home=text["home"], title=escape(title), description=escape(description),
            canonical=escape(ORIGIN + path), origin=ORIGIN, alternates=alternates,
            json_ld=json.dumps(graph, ensure_ascii=False).replace("<", "\\u003c"),
            login=escape(login_url(path)), content=content, year=date.today().year,
            head_script=HEAD_SCRIPT if app else "", app=self.app if app else "",
        )
        file = WEB / ("index.html" if path == "/" else unquote(path).lstrip("/") + ".html")
        file.parent.mkdir(exist_ok=True)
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


def load_releases():
    releases = json.loads((ROOT / "assets/releases.json").read_text(encoding="utf-8"))["releases"]
    public = [
        release for release in releases
        if any(not any(fan in source for fan in FAN_SOURCES) for source in release["sources"])
    ]
    return sorted(public, key=lambda release: (release["date"], release["id"]), reverse=True)


def write_homes(site, concerts, songs, releases, performed):
    counts = {"concerts": len(concerts), "songs": len(songs), "releases": len(releases)}
    alternates = "\n  ".join(
        f'<link rel="alternate" hreflang="{lang}" href="{ORIGIN}{path}">'
        for path, lang in [(path, text["lang"]) for path, text in HOMES.items()] + [("/", "x-default")]
    )
    concert_rows = "".join(
        f'<li><small>{cid[:4]}</small><a href="/concerts/{cid}">{escape(concert["title"])}</a></li>'
        for cid, concert in concerts[:8]
    )
    release_rows = "".join(
        f'<li><small>{item["date"][:4]}</small><a href="/releases/{item["id"]}">{escape(item["title"])}</a></li>'
        for item in releases[:8]
    )
    ranking = sorted((song for song in songs if song in performed), key=lambda song: -len(performed[song]))
    chips = "".join(f"<li>{song_link(song, songs)}</li>" for song in ranking[:18])
    for path, text in HOMES.items():
        languages = "".join(
            f'<b>{name}</b>' if href == path else f'<a href="{href}" hreflang="{HOMES[href]["lang"]}">{name}</a>'
            for href, name in zip(HOMES, ("日本語", "中文", "English"))
        )
        cards = "".join(
            f'<a class="card" href="{href}"><strong>{name}</strong><span>{note.format(**counts)}</span></a>'
            for href, name, note in zip(("/concerts", "/songs", "/releases"), text["cards"][::2], text["cards"][1::2])
        )
        about = "".join(f'<p class="lead">{line}</p>' for line in text["about_text"])
        content = (
            f'<div class="hero"><div><p class="eyebrow">{text["eyebrow"]}</p><h1>{text["h1"]}</h1>'
            f'<p class="lead">{text["lead"].format(**counts)}</p><div class="actions">'
            f'<a class="button" href="/login" rel="nofollow">{text["join"]}</a>'
            f'<a class="button outline" href="/concerts">{text["browse"]}</a></div><p class="languages">{languages}</p></div>'
            f'<img src="/public-hero.jpg" width="512" height="512" alt=""></div>'
            f'<div class="cards">{cards}</div><div class="columns">'
            + section(text["recent"], f'<ul class="rows">{concert_rows}</ul>')
            + section(text["new"], f'<ul class="rows">{release_rows}</ul>')
            + "</div>"
            + section(text["top"], f'<ul class="chips">{chips}</ul>')
            + section(text["about"], about)
        )
        json_ld = [
            {
                "@type": "WebSite", "@id": ORIGIN + "/#website", "url": ORIGIN + "/", "name": "雪クラブ Yuki Club",
                "alternateName": ["Yuki Club", "雪クラブ", "中島みゆき 非公式ファンサイト", "中島美雪 非官方粉絲網站"],
                "description": text["description"], "inLanguage": ["ja", "zh-Hant", "en"],
                "publisher": {"@id": ORIGIN + "/#organization"},
            },
            {
                "@type": "Organization", "@id": ORIGIN + "/#organization", "name": "Yuki Club", "url": ORIGIN + "/",
                "logo": ORIGIN + "/icons/Icon-512.png", "foundingDate": "2023",
                "sameAs": ["https://x.com/miyuki_yukiclub", "https://www.instagram.com/miyuki.yukiclub"],
            },
        ]
        # /zh、/en 不是 App 的網址，會員從這裡按登入會回到 App 首頁。
        site.write(path, text["title"], text["description"], content, json_ld,
                   text=text, app=path == "/", alternates=alternates)


def write_concerts(site, concerts, songs):
    title = f"{TITLE_PREFIX}一覧・セットリスト"
    rows = "".join(
        f'<li><small>{cid[:4]}</small><a href="/concerts/{cid}">{escape(concert["title"])}</a></li>'
        for cid, concert in concerts
    )
    site.write(
        LIST_PATH, f"{title}｜雪クラブ Yuki Club",
        f"中島みゆきのコンサート{len(concerts)}公演の一覧（{concerts[-1][0][:4]}〜{concerts[0][0][:4]}年）。公演日程、会場、セットリストを掲載。",
        f'{breadcrumb()}<h1>{title}</h1><p class="lead">{len(concerts)}公演のセットリスト、日程、会場を掲載しています。</p>'
        f'<ul class="rows">{rows}</ul>',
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


def track_song(track):
    return (track.get("songId") or "").replace("You_don't_know", 'You_don"t_know')


def write_releases(site, releases, songs):
    rows = "".join(
        f'<li><small>{item["date"][:4]}</small><span><a href="/releases/{item["id"]}">{escape(item["title"])}</a> '
        f'<small>{CATEGORIES.get(item["category"], "")}</small></span></li>'
        for item in releases
    )
    title = "中島みゆき 作品一覧（アルバム・シングル・映像作品）"
    site.write(
        "/releases", f"{title}｜雪クラブ Yuki Club",
        f"中島みゆきのアルバム、シングル、映像作品など{len(releases)}作品の一覧。発売日、曲目、作詞・作曲・編曲を掲載。",
        f'{breadcrumb()}<h1>{title}</h1><p class="lead">{len(releases)}作品を新しい順に掲載しています。</p><ul class="rows">{rows}</ul>',
        [breadcrumb_ld(("作品", "/releases"))],
    )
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
            f"{name}（{item['date']}発売、{kind}）の収録曲一覧。{first}など{len(tracks)}トラック。作詞・作曲・編曲も掲載。",
            f'{breadcrumb(("作品", "/releases"))}<h1>{escape(item["title"])}</h1><dl class="facts">'
            f'<dt>アーティスト</dt><dd>{escape(item["artist"])}</dd><dt>種類</dt><dd>{kind}</dd>'
            f'<dt>発売日</dt><dd><time datetime="{item["date"]}">{item["date"]}</time></dd>'
            f'<dt>出典</dt><dd><a href="{escape(official)}">公式情報を見る</a></dd></dl>'
            + section("収録曲", partial + table(("No.", "曲名", "作詞 / 作曲", "編曲"), track_rows, "numbered")),
            [breadcrumb_ld(("作品", "/releases"), (item["title"], path))],
        )


def write_songs(site, songs, included, performed, concerts):
    titles = {cid: concert["title"] for cid, concert in concerts}
    names = "".join(f"<li>{song_link(song, songs)}</li>" for song in songs)
    title = "中島みゆき 楽曲一覧"
    site.write(
        "/songs", f"{title}｜収録作品・コンサート演奏記録｜雪クラブ Yuki Club",
        f"中島みゆきの楽曲{len(songs)}曲の一覧。曲ごとに、収録アルバム・シングルと、歌われたコンサートを調べられます。",
        f'{breadcrumb()}<h1>{title}</h1><p class="lead">{len(songs)}曲の収録作品と、歌われたコンサートを掲載しています。</p>'
        f'<ul class="name-list">{names}</ul>',
        [breadcrumb_ld(("楽曲", "/songs"))],
    )
    for song in songs:
        path = song_path(song)
        name = song_name(song)
        entries = included.get(song, [])
        shows = performed.get(song, [])
        credit = {
            key: next((track[key] for _, track in entries if track.get(key)), "") for key in ("lyricist", "composer")
        }
        facts = "".join(
            f"<dt>{label}</dt><dd>{escape(credit[key])}</dd>"
            for key, label in (("lyricist", "作詞"), ("composer", "作曲")) if credit[key]
        )
        release_rows = list(dict.fromkeys(
            (f'<time datetime="{item["date"]}">{item["date"]}</time>',
             f'<a href="/releases/{item["id"]}">{escape(item["title"])}</a>',
             CATEGORIES.get(item["category"], ""), escape(track.get("arranger") or ""))
            for item, track in entries
        ))
        works = list(dict.fromkeys(item["title"] for item, _ in entries))
        summary = "、".join(filter(None, (
            f"『{works[0]}』" + (f"など{len(works)}作品に収録" if len(works) > 1 else "に収録") if works else "",
            f"{len(shows)}のコンサートで演奏" if shows else "",
        )))
        concert_rows = "".join(
            f'<li><small>{cid[:4]}</small><a href="/concerts/{cid}">{escape(titles[cid])}</a></li>' for cid in shows
        )
        note = MEMBER_NOTE.format("ログインすると、この曲の歌詞やファンのコメントを見られます。", escape(login_url(path)))
        json_ld = {"@type": "MusicComposition", "name": name, "url": ORIGIN + path}
        for key in ("lyricist", "composer"):
            if credit[key]:
                json_ld[key] = {"@type": "Person", "name": credit[key]}
        site.write(
            path, f"{name}｜中島みゆき 収録アルバム・コンサート演奏記録",
            f"中島みゆきの楽曲「{name}」。{summary}。収録アルバム・シングルの発売日と、歌われたコンサートの一覧。",
            f'{breadcrumb(("楽曲", "/songs"))}<h1>{escape(name)}</h1>'
            f'<p class="lead">中島みゆきの楽曲。{escape(summary)}。</p>'
            + (f'<dl class="facts">{facts}</dl>' if facts else "")
            + section("収録作品", table(("発売日", "作品", "種類", "編曲"), release_rows, "dated"))
            + section("歌われたコンサート", f'<ul class="rows">{concert_rows}</ul>' if concert_rows else "")
            + note,
            [breadcrumb_ld(("楽曲", "/songs"), (name, path)), json_ld],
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
    releases = load_releases()
    included, performed = {}, {}
    for item in reversed(releases):
        for track in item["tracks"]:
            included.setdefault(track_song(track), []).append((item, track))
    for concert_id, concert in concerts:
        for setlist in concert.get("setlists") or []:
            for item in setlist.get("items") or []:
                song = item if isinstance(item, str) else item.get("song")
                if song and concert_id not in performed.setdefault(song, []):
                    performed[song].append(concert_id)
    all_songs = json.loads((ROOT / "songs.json").read_text(encoding="utf-8"))["allSongs"]
    songs = dict.fromkeys(song for song in all_songs if song in included or song in performed)

    for folder in ("concerts", "songs", "releases"):
        for previous in (WEB / folder).glob("*.html"):
            previous.unlink()
    site = PublicSite(shell)
    write_homes(site, concerts, songs, releases, performed)
    write_concerts(site, concerts, songs)
    write_songs(site, songs, included, performed, concerts)
    write_releases(site, releases, songs)

    locations = "\n".join(f"  <url><loc>{escape(ORIGIN + path)}</loc></url>" for path in site.paths)
    (WEB / "sitemap.xml").write_text(
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
        f"{locations}\n</urlset>\n",
        encoding="utf-8",
    )
    (WEB / "robots.txt").write_text(f"User-agent: *\nSitemap: {ORIGIN}/sitemap.xml\n", encoding="utf-8")
    print(f"已產生 {len(site.paths)} 個公開頁：演唱會 {len(concerts)}、歌曲 {len(songs)}、作品 {len(releases)}", flush=True)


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
