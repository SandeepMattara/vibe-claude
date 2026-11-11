#!/usr/bin/env python3
"""Crawl lại bản thô của hai website vào data/raw/ (bước 1 của mọi lần cập nhật dữ liệu).

    python3 crawler/site_crawl.py            # cả hai site
    python3 crawler/site_crawl.py locdaunam  # chỉ locdaunam.com
    python3 crawler/site_crawl.py tuvi       # chỉ site tử vi

Sau đó chạy các script `<feature>_*.py` trong thư mục này để sinh lại asset JSON cho app.
Chỉ dùng thư viện chuẩn của Python 3.
"""
import json
import os
import re
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, 'data', 'raw')
UA = {'User-Agent': 'Mozilla/5.0 (Macintosh) Chrome/126'}

LDN = 'https://locdaunam.com'
# Trang không có trong sitemap nhưng app cần.
LDN_EXTRA = ['/chinh-sach-quyen-rieng-tu', '/tro-choi-dan-gian/caro', '/tro-choi-dan-gian/bau-cua']
TUVI = 'https://tuvi-ai-three.vercel.app/'


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=40).read()


def save(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as f:
        f.write(data)


def crawl_locdaunam():
    out = os.path.join(RAW, 'locdaunam')
    sitemap = get(LDN + '/sitemap.xml').decode('utf-8')
    urls = re.findall(r'<loc>([^<]+)', sitemap) + [LDN + p for p in LDN_EXTRA]
    save(os.path.join(out, 'urls.txt'), '\n'.join(urls).encode())

    chunks, seen = {}, set()
    for url in urls:
        path = url.replace(LDN, '') or '/'
        if path in seen:
            continue
        seen.add(path)
        try:
            data = get(url)
        except Exception as e:  # trang lỗi thì bỏ qua, không dừng cả lượt crawl
            print('FAIL', url, e)
            continue
        name = (path.strip('/').replace('/', '__') or 'home') + '.html'
        save(os.path.join(out, 'pages', name), data)
        html = data.decode('utf-8', 'replace')
        for c in set(re.findall(r'/_next/static/[^"\\ ]+?\.js', html)):
            chunks.setdefault(c, []).append(path)
        for c in set(re.findall(r'/_next/static/[^"\\ ]+?\.css', html)):
            save(os.path.join(out, 'css', os.path.basename(c)), get(LDN + c))
        print(f'{len(data):>8} {path}')

    # Tải chunk JS, lần theo cả chunk được nạp lười (lazy) bên trong.
    queue, done = list(chunks), set()
    while queue:
        c = queue.pop()
        if c in done:
            continue
        done.add(c)
        fn = os.path.join(out, 'js', os.path.basename(c))
        if not os.path.exists(fn):
            try:
                save(fn, get(LDN + c))
            except Exception as e:
                print('FAIL', c, e)
                continue
        src = open(fn, encoding='utf-8', errors='replace').read()
        for x in set(re.findall(r'static/immutable/chunks/[a-z0-9_~.-]+\.js', src)):
            x = '/_next/' + x
            if x not in done:
                chunks.setdefault(x, []).append('lazy:' + os.path.basename(c))
                queue.append(x)
    with open(os.path.join(out, 'chunkmap.json'), 'w') as f:
        json.dump(chunks, f, indent=0)
    print('locdaunam:', len(seen), 'trang,', len(done), 'chunk JS')


def crawl_tuvi():
    out = os.path.join(RAW, 'tuvi')
    home = get(TUVI)
    save(os.path.join(out, 'home.html'), home)
    entry = re.search(r'src="/(app\.js)[^"]*"', home.decode('utf-8', 'replace'))
    queue, seen = [entry.group(1) if entry else 'app.js'], set()
    while queue:
        m = queue.pop()
        if m in seen:
            continue
        seen.add(m)
        try:
            data = get(TUVI + m)
        except Exception as e:
            print('FAIL', m, e)
            continue
        save(os.path.join(out, m), data)
        src = data.decode('utf-8', 'replace')
        for x in re.findall(r'''(?:from|import)\s*\(?\s*['"]\./([^'"?]+)''', src):
            x = os.path.normpath(os.path.join(os.path.dirname(m), x))
            if x not in seen:
                queue.append(x)
    print('tuvi:', len(seen), 'module JS')


if __name__ == '__main__':
    which = sys.argv[1:] or ['locdaunam', 'tuvi']
    if 'locdaunam' in which:
        crawl_locdaunam()
    if 'tuvi' in which:
        crawl_tuvi()
