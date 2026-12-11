#!/usr/bin/env python3
"""make_download_list: the data a user downloads by hand, and where it goes.

12.4.0. The servers, ICGEM above all, refuse automated downloads often
enough that shLowLevel.downloadData cannot be relied on. This script reads
the servers' own listings ONCE, here, and writes docs/downloadList.csv:
one row per file (or per archive, for ICGEM) with its URL and the folder
of the data pool it belongs in. shLowLevel.downloadList reads that file
and says, on the user's machine, which rows the pool still lacks.

Columns of the CSV (UTF-8, comma-separated, RFC 4180 quoting):
  product  the dataCatalogue id (tn, ddk, loveNumbers, itsgMonthly,
           itsgDaily, itsgSinex, itsgBackground, icgemSeries, gax,
           gravis, mascon)
  set      what the row belongs to (release, series, variant)
  kind     "file": save under the name in column file;
           "archive": an ICGEM series archive (.zip), saved under the
           name the server gives it - it is read as downloaded, never
           unpacked (docs/DATA_POOL.md section 2);
           "folder": every file of the server folder at url (the ITSG
           daily solutions, one row per year)
  url      the address to download
  folder   the folder below the data pool, "/"-separated
  file     the name to save the file as ("" for an archive)
  note     what else to know (for an archive: how many files it holds)

Where a file goes is the downloadData lanes' rule, read from their code:
  TN         GravityField/TN                         (fetchTN)
  DDK        GravityField/DDK                        (fetchDDK)
  Love       GravityField/loveNumbers                (fetchLoveNumbers)
  ITSG       GravityField/series/itsg/<server path>  (fetchITSG, 12.0.0)
  ICGEM      GravityField/series/<tag>               (fetchICGEM)
  GAX        GravityField/series/GAX/<tag>/<product> (fetchGAX, 12.2.0)
  GravIS     GravityField/GravIS                     (fetchGravIS)
  mascon     GravityField/mascon                     (fetchMascon)
An ICGEM series page lists several variants (60x60, 96x96, unfiltered,
DDK1..8, GAX_products/<P>) whose files share their names. One variant -
files directly under the series, else the unfiltered one of the highest
degree - is the series and goes to series/<tag>, where the readers look;
every other variant goes to series/<tag>/<variant>, which they do not
read unless pointed at it, so no month is read twice.

Usage: python3 tools/dev/make_download_list.py [--cache DIR] [--pause S]
  --cache DIR  keep every fetched page in DIR and reuse it
  --pause S    seconds between two ICGEM requests (default 3)

Developed by Matthias Weigelt with the help of Claude, 2026-12-11.
"""
import argparse
import csv
import hashlib
import html as H
import os
import re
import sys
import time
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "docs", "downloadList.csv")

ICGEM = "https://icgem.gfz.de"
ITSG = "https://ftp.tugraz.at/pub/ITSG/GRACE"
TN = "https://isdc-data.gfz.de/grace-fo/DOCUMENTS/TECHNICAL_NOTES"
GRAVIS = "https://isdc-data.gfz.de/grace/GravIS/COST-G"
BASINS = "https://gravis.gfz.de/basins"
DDK = "https://raw.githubusercontent.com/strawpants/GRACE-filter/master/data/DDK"
LOVE = "https://ftp.tugraz.at/pub/ITSG/groops/data/loading"
MASCON = "https://download.csr.utexas.edu/outgoing/grace/RL0603_mascons"

# fetchTN's files
TN_FILES = ["TN-13_GEOC_CSR_RL06.3.txt", "TN-13_GEOC_GFZ_RL06.3.txt",
            "TN-13_GEOC_JPL_RL06.3.txt", "TN-14_C30_C20_SLR_GSFC.txt"]
# shLowLevel.ddkNames(), DDK1..DDK8
DDK_FILES = ["Wbd_2-120.a_%sp_4" % s for s in
             ["1d14", "1d13", "1d12", "5d11", "1d11", "5d10", "1d10", "5d9"]]
# fetchLoveNumbers' files
LOVE_FILES = ["loadLoveNumbers_Gegout97.txt", "loadLoveNumbers_ak135.txt",
              "loadLoveNumbers_CF_ak135.txt", "loadLoveNumbers_CM_ak135.txt",
              "deformationLoveNumbers_CE_Gegout97.txt",
              "deformationLoveNumbers_CE_ak135.txt",
              "deformationLoveNumbers_CF_ak135.txt",
              "deformationLoveNumbers_CM_Gegout97.txt",
              "deformationLoveNumbers_CM_ak135.txt"]
# fetchMascon's default file
MASCON_FILE = "CSR_GRACE_GRACE-FO_RL0603_Mascons_all-corrections.nc"
# fetchGravIS' folders and name patterns
GRAVIS_SETS = [
    ("aux", "Level-2B/aux_data", r"^GRAVIS-2B_COSTG_\d+_.+\.(dat|gz)$"),
    ("tws", "Level-3/TWS", r"^GRAVIS-3_COSTG_\d+_TWS_GRID_.+\.nc$"),
    ("obp", "Level-3/OBP", r"^GRAVIS-3_COSTG_\d+_OBP_GRID_.+\.nc$"),
    ("ais", "Level-3/ICE/AIS", r"^GRAVIS-3_COSTG_\d+_AIS_.+\.(nc|asc)$"),
    ("gis", "Level-3/ICE/GIS", r"^GRAVIS-3_COSTG_\d+_GIS_.+\.(nc|asc)$"),
]
# the ITSG sub-folders a lane reads, and the product each one is
ITSG_PRODUCTS = [
    (re.compile(r"^monthly/monthly_n\d+/"), "itsgMonthly"),
    (re.compile(r"^monthly/normals_SINEX/monthly_n\d+/"), "itsgSinex"),
    (re.compile(r"^monthly/monthly_background/"), "itsgBackground"),
    (re.compile(r"^daily_kalman/daily_n\d+/\d{4}/"), "itsgDaily"),
]

HREF = re.compile(r'href="([^"?#][^"]*)"')


class Fetcher:
    """GET with an optional page cache and a pause before ICGEM requests."""

    def __init__(self, cache, pause):
        self.cache, self.pause = cache, pause
        if cache:
            os.makedirs(cache, exist_ok=True)

    def get(self, url):
        if self.cache:
            key = hashlib.sha1(url.encode()).hexdigest()
            path = os.path.join(self.cache, key + ".html")
            if os.path.isfile(path) and os.path.getsize(path) > 0:
                with open(path, encoding="utf-8", errors="replace") as fh:
                    return fh.read()
        if url.startswith(ICGEM):
            time.sleep(self.pause)
        req = urllib.request.Request(url, headers={"User-Agent": "shAnalysis"})
        for attempt in range(4):
            try:
                with urllib.request.urlopen(req, timeout=180) as r:
                    text = r.read().decode("utf-8", errors="replace")
                break
            except Exception as exc:  # noqa: BLE001 - reported, then retried
                print("  retry %d %s: %s" % (attempt + 1, url, exc),
                      file=sys.stderr)
                time.sleep(10 * (attempt + 1))
        else:
            raise SystemExit("cannot read %s" % url)
        if self.cache:
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(text)
        return text


def listing(fetch, url):
    """Names in an Apache index: (dirs, files), relative, unquoted."""
    dirs, files = [], []
    for h in HREF.findall(fetch.get(url.rstrip("/") + "/")):
        if h.startswith("/") or h.startswith("http") or h.startswith(".."):
            continue
        name = urllib.parse.unquote(H.unescape(h))
        (dirs if name.endswith("/") else files).append(name.rstrip("/"))
    return sorted(set(dirs)), sorted(set(files))


def row(product, set_, kind, url, folder, file="", note=""):
    return {"product": product, "set": set_, "kind": kind, "url": url,
            "folder": folder, "file": file, "note": note}


def fixed_rows():
    out = []
    for f in TN_FILES:
        out.append(row("tn", "TN", "file", TN + "/" + f, "GravityField/TN", f))
    for k, f in enumerate(DDK_FILES, 1):
        out.append(row("ddk", "DDK%d" % k, "file", DDK + "/" + f,
                       "GravityField/DDK", f))
    for f in LOVE_FILES:
        out.append(row("loveNumbers", "GROOPS", "file", LOVE + "/" + f,
                       "GravityField/loveNumbers", f))
    out.append(row("mascon", "CSR RL06.3", "file", MASCON + "/" + MASCON_FILE,
                   "GravityField/mascon", MASCON_FILE,
                   "about 0.2 GB; rewritten monthly under this name"))
    for b in ["GIS", "AIS", "rivbas"]:
        out.append(row("gravis", "basins", "file", BASINS + "/" + b,
                       "GravityField/GravIS", "basins_%s.json" % b,
                       "the server gives no file name: save as shown"))
    return out


def gravis_rows(fetch):
    out = []
    for name, sub, pat in GRAVIS_SETS:
        _, files = listing(fetch, GRAVIS + "/" + sub)
        for f in files:
            if re.match(pat, f):
                note = "rewritten monthly under this name" \
                    if name in ("aux", "tws", "obp") else ""
                out.append(row("gravis", name, "file",
                               GRAVIS + "/" + sub + "/" + f,
                               "GravityField/GravIS", f, note))
    return out


def itsg_rows(fetch):
    out = []
    releases, _ = listing(fetch, ITSG)

    def walk(rel, sub):
        dirs, files = listing(fetch, ITSG + "/" + rel + "/" + sub)
        for f in files:
            path = sub + f
            for rx, product in ITSG_PRODUCTS:
                if rx.match(path):
                    out.append(row(
                        product, rel + "/" + sub.rstrip("/"), "file",
                        ITSG + "/" + urllib.parse.quote(rel + "/" + path),
                        "GravityField/series/itsg/" + rel + "/" +
                        sub.rstrip("/"), f))
                    break
        for d in dirs:
            nxt = sub + d + "/"
            # descend only where a product folder can still lie below
            if reachable(nxt):
                walk(rel, nxt)

    for rel in releases:
        if rel.startswith("ITSG-Grace"):
            walk(rel, "")
    # a daily year is ~365 files: one "folder" row per year instead
    folded, seen = [], {}
    for r in out:
        if r["product"] != "itsgDaily":
            folded.append(r)
            continue
        if r["set"] not in seen:
            seen[r["set"]] = row(
                "itsgDaily", r["set"], "folder",
                r["url"].rsplit("/", 1)[0] + "/", r["folder"], "", "")
            seen[r["set"]]["n"] = 0
            folded.append(seen[r["set"]])
        seen[r["set"]]["n"] += 1
    for r in seen.values():
        r["note"] = ("%d files: every file of this folder"
                     " (wget -r -np -nd -A gfc URL)" % r.pop("n"))
    return folded


def reachable(prefix):
    """True if some product folder lies at or below PREFIX."""
    return bool(re.match(
        r"^(monthly/|monthly/monthly_n\d+/|monthly/normals_SINEX/"
        r"|monthly/normals_SINEX/monthly_n\d+/|monthly/monthly_background/"
        r"|daily_kalman/|daily_kalman/daily_n\d+/|daily_kalman/daily_n\d+/"
        r"\d{4}/)$", prefix))


def icgem_tag(path):
    """fetchICGEM's series folder name, from listICGEM's split of PATH."""
    segs = [s for s in path.split("/") if s]
    if len(segs) >= 3:
        grp, ctr, ser = segs[0], segs[1], "/".join(segs[2:])
    else:
        grp, ser = segs[0], segs[1]
        ctr = re.sub(r"^[\d_]+|[\d_]+$", "", grp)
    return re.sub(r"[^\w\-.]", "_", grp + "_" + ctr + "_" + ser, flags=re.A)


def gax_tag(path):
    """fetchGAX's tag of a series path."""
    return re.sub(r"[^\w\-.]", "_", path.replace("/", "_"), flags=re.A)


def degree(variant):
    """The maximum degree a variant's name states: 96x96, n96, 96."""
    m = re.search(r"(\d+)x\d+", variant) or \
        re.search(r"(?:^|[/_-])n?(\d{2,3})(?:/unfiltered)?$", variant)
    return int(m.group(1)) if m else 0


def primary_variant(groups):
    """The variant that is the series: files directly under it, else the
    unfiltered one of the highest degree, else the only one."""
    if "" in groups:
        return ""
    plain = [g for g in groups if not g.startswith("GAX_products")]
    unf = [g for g in plain if re.search(r"unfiltered", g, re.I)]
    pool = unf or [g for g in plain if not re.search(r"DDK", g, re.I)]
    if pool:
        return max(pool, key=lambda g: (degree(g), g))
    return plain[0] if len(plain) == 1 else None


def icgem_rows(fetch):
    out = []
    cat = fetch.get(ICGEM + "/sl/temporal")
    paths = []
    for m in re.findall(r'href="/sp/([^"]+)"', cat):
        p = H.unescape(m)
        p = urllib.parse.unquote(p)
        if p not in paths:
            paths.append(p)
    for k, path in enumerate(paths, 1):
        print("  ICGEM %d/%d %s" % (k, len(paths), path), file=sys.stderr)
        page = fetch.get(ICGEM + "/sp/" + urllib.parse.quote(path))
        links = set()
        for h in re.findall(r'href="(/getseries/[^"]+)"', page):
            links.add(urllib.parse.unquote(H.unescape(h))[len("/getseries/"):])
        # a link is a file unless another link lies below it (a variant
        # folder); not every series names its files .gfc (CHZU)
        groups = {}
        for rel in links:
            if not rel.startswith(path + "/"):
                continue
            if any(o.startswith(rel + "/") for o in links):
                continue
            sub, _, name = rel[len(path) + 1:].rpartition("/")
            if "." in name and not re.search(r"\.(gfc|gz)$", name):
                continue                    # release notes, readme files
            groups.setdefault(sub, []).append(name)
        tag = icgem_tag(path)
        # a year sub-folder (daily series) is part of its variant
        variant = {g: re.sub(r"(^|/)\d{4}$", "", g) for g in groups}
        primary = primary_variant(set(variant.values()))
        for sub in sorted(groups):
            names = sorted(set(groups[sub]))
            url = ICGEM + "/getseries/" + urllib.parse.quote(
                path + ("/" + sub if sub else ""))
            span = "%d files, %s ... %s" % (len(names), names[0], names[-1])
            m = re.match(r"^GAX_products/([^/]+)$", sub)
            if m:
                out.append(row("gax", path + " " + m.group(1), "archive", url,
                               "GravityField/series/GAX/%s/%s" %
                               (gax_tag(path), m.group(1)), "", span))
                continue
            v = variant[sub]
            if v == primary:
                folder = "GravityField/series/" + tag
                note = span + "; the series the readers read"
            else:
                folder = "GravityField/series/%s/%s" % (tag, v)
                note = span + "; a variant, read only when pointed at"
            if sub == "" and len(groups) > 1:
                # the series archive would hold every variant below too:
                # its own files one by one instead
                for n in names:
                    out.append(row(
                        "icgemSeries", path, "file", ICGEM + "/getseries/" +
                        urllib.parse.quote(path + "/" + n), folder, n,
                        "the series' own files; the series archive would "
                        "also hold every variant"))
                continue
            out.append(row("icgemSeries", path + ("/" + sub if sub else ""),
                           "archive", url, folder, "", note))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cache", default="")
    ap.add_argument("--pause", type=float, default=3.0)
    a = ap.parse_args()
    fetch = Fetcher(a.cache, a.pause)
    rows = fixed_rows()
    print("GravIS ...", file=sys.stderr)
    rows += gravis_rows(fetch)
    print("ITSG ...", file=sys.stderr)
    rows += itsg_rows(fetch)
    print("ICGEM ...", file=sys.stderr)
    rows += icgem_rows(fetch)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0]), lineterminator="\n")
        w.writeheader()
        w.writerows(rows)
    by = {}
    for r in rows:
        by[r["product"]] = by.get(r["product"], 0) + 1
    print("%d rows -> %s" % (len(rows), os.path.relpath(OUT, ROOT)))
    for p in sorted(by):
        print("  %-15s %d" % (p, by[p]))


if __name__ == "__main__":
    main()
