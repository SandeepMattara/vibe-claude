#!/usr/bin/env python3
"""Đóng gói bộ luận giải gốc của tuvi-ai-three.vercel.app thành MỘT script cổ điển
`Flutter/assets/tuvi/engine/tuvi_engine.js` để app chạy trong flutter_js (JavaScriptCore/QuickJS).

Chỉ dùng thư viện chuẩn Python 3. Cách chạy:

    python3 crawler/tuvi_bundle.py              # tải lại module từ web rồi đóng gói
    python3 crawler/tuvi_bundle.py --offline    # đóng gói từ data/raw/tuvi sẵn có
    python3 crawler/tuvi_bundle.py --test       # đóng gói xong chạy thử bằng jsc của macOS

Nguyên tắc: KHÔNG sửa logic. Mỗi module ES được bọc thành một hàm trong registry nhỏ
(`import` -> `__req`, `export` -> gán vào `__exp`), phần API ở `tuvi_engine_api.js` chỉ gọi lại
đúng các hàm gốc và trả JSON.
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "data" / "raw" / "tuvi"
OUT = ROOT / "Flutter" / "assets" / "tuvi" / "engine" / "tuvi_engine.js"
API_SRC = Path(__file__).resolve().parent / "tuvi_engine_api.js"
FIXTURES = Path(__file__).resolve().parent / "tuvi_fixtures"
BASE = "https://tuvi-ai-three.vercel.app"
JSC = "/System/Library/Frameworks/JavaScriptCore.framework/Versions/Current/Helpers/jsc"

# Module gốc mà API cần trực tiếp; phần phụ thuộc được dò tự động qua câu lệnh import.
ENTRY = [
    "traditional-interpretation.js",
    "detailed-interpretation.js",
    "bazi-interpretation.js",
    "bazi-reasoning.js",
    "palace-dossier.js",
    "case-interpretation.js",
    "life-topic-interpretation.js",
    "rule-reading.js",
    "rule-engine.js",
    "forecast-report.js",
    "fortune-ui.js",  # tên dễ nhầm: đây là trường phái / đại vận Bát Tự / kỳ vận, không phải xin xăm
    "spouse-prompt.js",
    "relationship-reading.js",
    "confirmed-chart.js",
    "chart-svg.js",
    "calendar-personal.js",
    "app.js",  # chỉ trích các hàm thuần (xem EXTRACT)
]

# Lớp tính lá số trên máy (thay /api/chart) + hai thư viện do chủ dự án tải sẵn vào crawler/vendor.
LOCAL_CHART = Path(__file__).resolve().parent / "tuvi_chart_local.js"
VENDOR = [Path(__file__).resolve().parent / "vendor" / n for n in ("iztro.min.js", "lunar.js")]

# Module dính DOM/canvas/OCR/mạng: không bao giờ được lọt vào bundle.
FORBIDDEN = {
    "app.js", "auto-reading.js", "consultation.js", "relationship-ui.js", "utilities-ui.js",
    "local-ocr.js", "chart-image-crop.js", "chart-template.js", "privacy-notice.js",
    "birth-form.js", "request-json.js", "calendar-book.js", "fortune-reveal.js",
}

# Module lẫn DOM nhưng có khai báo thuần cần dùng: chỉ trích NGUYÊN VĂN các khai báo top-level
# theo tên (hàm nhiều dòng lấy tới hết khối), bỏ phần còn lại. `header` cấp các biến tự do mà
# đoạn trích tham chiếu (thay cho trạng thái trang / `document` của web).
EXTRACT = {
    "image-import.js": {"names": ["branches", "norm", "canonicalBranch"], "header": ""},
    "app.js": {
        "names": [
            "ALL_KEYS", "TOPICS", "PALACE_NAMES", "normalize", "findPalace", "fmtStars",
            "MOBILE_PALACE_ORDER", "POS_TO_BRANCH_INDEX", "fourPalaceContext", "topicData",
            "portraitPrompt", "fileStem", "baziReasoningForExport", "exportData", "reportText",
        ],
        "header": """import {makeRuleReading,ruleReadingText,ORIGINAL_READING_SOURCE} from './rule-reading.js';
import {forecastReportToText} from './forecast-report.js';
import { buildSpousePortraitPrompt, SPOUSE_PROMPT_RULESET } from './spouse-prompt.js';
import { makeTraditionalReading } from './traditional-interpretation.js';
import { DETAILED_RULESET } from './detailed-interpretation.js';
import { BAZI_READING_RULESET } from './bazi-interpretation.js';
import { PALACE_DOSSIER_RULESET } from './palace-dossier.js';
import {makeLifeTopicReading, LIFE_READING_RULESET} from './life-topic-interpretation.js';
// Trạng thái trang của web (biến module trong app.js) — app nạp lại trước mỗi lần gọi.
let result=null,forecastInfo=null,portraitMode='everyday',answerByTopic=new Map(),__year=2026,__auto={};
const getAutoReadings=()=>__auto;
// Web đọc năm tham chiếu từ ô chọn #forecastYear; ở đây trả đúng giá trị app truyền vào.
const $=()=>({value:__year});
export function setState(s){result=s.result||null;forecastInfo=s.forecastInfo||null;portraitMode=s.portraitMode||'everyday';__year=s.referenceYear||'';__auto=s.autoReadings||{};answerByTopic=new Map(Object.entries(s.answers||{}));}
""",
    },
}

IMPORT_RE = re.compile(r"""^[ \t]*import\s*(.*?)\s*from\s*['"]\./([^'"]+)['"]\s*;?[ \t]*$""", re.M)
SIDE_IMPORT_RE = re.compile(r"""^[ \t]*import\s*['"]\./([^'"]+)['"]\s*;?[ \t]*$""", re.M)
EXPORT_DECL_RE = re.compile(
    r"^([ \t]*)export\s+((?:async\s+)?function\*?|const|let|var|class)\s+([A-Za-z_$][\w$]*)", re.M)
EXPORT_LIST_RE = re.compile(r"^[ \t]*export\s*\{([^}]*)\}\s*(?:from\s*['\"]\./([^'\"]+)['\"])?\s*;?[ \t]*$", re.M)
EXPORT_DEFAULT_RE = re.compile(r"^[ \t]*export\s+default\s+", re.M)


def fetch(path: str) -> bytes:
    req = urllib.request.Request(f"{BASE}/{path}", headers={"User-Agent": "tuvi-bundle/1.0"})
    with urllib.request.urlopen(req, timeout=40) as res:
        return res.read()


def imports_of(src: str) -> list[str]:
    found = [m.group(2) for m in IMPORT_RE.finditer(src)]
    found += [m.group(1) for m in SIDE_IMPORT_RE.finditer(src)]
    found += [m.group(2) for m in EXPORT_LIST_RE.finditer(src) if m.group(2)]
    return found


def download_all() -> None:
    """Tải app.js và mọi module nó import (đệ quy) về data/raw/tuvi."""
    RAW.mkdir(parents=True, exist_ok=True)
    (RAW / "home.html").write_bytes(fetch(""))
    queue, seen = ["app.js"], set()
    while queue:
        name = queue.pop()
        if name in seen:
            continue
        seen.add(name)
        data = fetch(name)
        target = RAW / name
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(data)
        for dep in imports_of(data.decode("utf-8")):
            if dep not in seen:
                queue.append(dep)
    print(f"Đã tải {len(seen)} module về {RAW}")


def extract_declarations(src: str, spec: dict) -> str:
    """Lấy nguyên văn các khai báo top-level theo tên rồi xuất chúng ra.

    Một khai báo = dòng mở đầu ở cột 0 + các dòng tiếp theo thụt lề hoặc chỉ gồm `}`.
    """
    lines = src.split("\n")
    out = [spec.get("header", "")]
    for name in spec["names"]:
        pattern = re.compile(rf"^(?:export\s+)?(?:const|let|var|(?:async\s+)?function)\s+{re.escape(name)}\b")
        start = next((i for i, line in enumerate(lines) if pattern.match(line)), None)
        if start is None:
            raise SystemExit(f"Không tìm thấy khai báo {name} để trích")
        end = start + 1
        while end < len(lines) and (lines[end][:1] in (" ", "\t") or lines[end].strip() == "}"):
            end += 1
        block = "\n".join(lines[start:end])
        out.append(re.sub(r"^export\s+", "", block))
    out.append("export {" + ",".join(spec["names"]) + "};")
    return "\n".join(out) + "\n"


def binding_list(spec: str) -> str:
    """`{a, b as c}` -> `{a, b: c}` (destructuring)."""
    inner = spec.strip()[1:-1]
    parts = []
    for item in inner.split(","):
        item = item.strip()
        if not item:
            continue
        m = re.fullmatch(r"([\w$]+)\s+as\s+([\w$]+)", item)
        parts.append(f"{m.group(1)}: {m.group(2)}" if m else item)
    return "{" + ", ".join(parts) + "}"


def transform(name: str, src: str) -> str:
    exports: list[tuple[str, str]] = []  # (tên xuất, biểu thức cục bộ)

    def on_import(m: re.Match) -> str:
        spec, dep = m.group(1).strip(), m.group(2)
        req = f"__req({json.dumps(dep)})"
        if spec.startswith("{"):
            return f"const {binding_list(spec)} = {req};"
        if spec.startswith("*"):
            return f"const {spec.split('as')[1].strip()} = {req};"
        if "," in spec:  # import d, {a} from
            default, rest = spec.split(",", 1)
            return f"const {default.strip()} = {req}.default; const {binding_list(rest)} = {req};"
        return f"const {spec} = {req}.default;"

    src = IMPORT_RE.sub(on_import, src)
    src = SIDE_IMPORT_RE.sub(lambda m: f"__req({json.dumps(m.group(1))});", src)

    def on_decl(m: re.Match) -> str:
        exports.append((m.group(3), m.group(3)))
        return f"{m.group(1)}{m.group(2)} {m.group(3)}"

    src = EXPORT_DECL_RE.sub(on_decl, src)

    def on_list(m: re.Match) -> str:
        dep = m.group(2)
        prefix = ""
        for item in m.group(1).split(","):
            item = item.strip()
            if not item:
                continue
            mm = re.fullmatch(r"([\w$]+)\s+as\s+([\w$]+)", item)
            local, exported = (mm.group(1), mm.group(2)) if mm else (item, item)
            if dep:
                exports.append((exported, f"__req({json.dumps(dep)}).{local}"))
            else:
                exports.append((exported, local))
        return prefix

    src = EXPORT_LIST_RE.sub(on_list, src)
    src = EXPORT_DEFAULT_RE.sub("__exp.default = ", src)

    leftover = re.search(r"^[ \t]*(import|export)\b(?!\s*\()", src, re.M)
    if leftover:
        line = src[leftover.start():src.find("\n", leftover.start())][:120]
        raise SystemExit(f"{name}: còn câu lệnh module chưa chuyển được: {line}")

    tail = "".join(f"__exp[{json.dumps(e)}] = {local};\n" for e, local in exports)
    return (f"__def({json.dumps(name)}, function (__req, __exp) {{\n\"use strict\";\n"
            f"{src}\n{tail}}});\n")


PRELUDE = r"""/* TỆP SINH TỰ ĐỘNG bởi crawler/tuvi_bundle.py — không sửa tay.
 * Nguồn: %(base)s (module ES gốc, giữ nguyên logic). */
var TuviEngine = (function () {
"use strict";
// Bù các hàm mà QuickJS (Android) hoặc JavaScriptCore đời cũ có thể thiếu.
var __g = typeof globalThis !== 'undefined' ? globalThis : this;
if (typeof __g.structuredClone !== 'function') __g.structuredClone = function (v) { return v === undefined ? v : JSON.parse(JSON.stringify(v)); };
if (!Array.prototype.at) Object.defineProperty(Array.prototype, 'at', { value: function (n) { n = Math.trunc(n) || 0; if (n < 0) n += this.length; return this[n]; }, writable: true, configurable: true });
if (!String.prototype.at) Object.defineProperty(String.prototype, 'at', { value: function (n) { n = Math.trunc(n) || 0; if (n < 0) n += this.length; return n < 0 || n >= this.length ? undefined : this.charAt(n); }, writable: true, configurable: true });
if (!String.prototype.replaceAll) Object.defineProperty(String.prototype, 'replaceAll', { value: function (a, b) { return typeof a === 'string' ? this.split(a).join(b) : this.replace(a, b); }, writable: true, configurable: true });
if (!Object.hasOwn) Object.hasOwn = function (o, k) { return Object.prototype.hasOwnProperty.call(o, k); };
if (!Object.fromEntries) Object.fromEntries = function (it) { var o = {}; for (var e of it) o[e[0]] = e[1]; return o; };
if (!Array.prototype.flatMap) Object.defineProperty(Array.prototype, 'flatMap', { value: function (f, t) { return Array.prototype.concat.apply([], this.map(f, t)); }, writable: true, configurable: true });
if (!Array.prototype.findLast) Object.defineProperty(Array.prototype, 'findLast', { value: function (f, t) { for (var i = this.length - 1; i >= 0; i--) if (f.call(t, this[i], i, this)) return this[i]; }, writable: true, configurable: true });

var __defs = {}, __cache = {};
function __def(name, factory) { __defs[name] = factory; }
function __req(name) {
  if (__cache[name]) return __cache[name];
  var factory = __defs[name];
  if (!factory) throw new Error('Thiếu module ' + name);
  var exp = __cache[name] = {};
  factory(__req, exp);
  return exp;
}
"""

POSTLUDE = r"""
return __req('@api').default;
})();
if (typeof globalThis !== 'undefined') globalThis.TuviEngine = TuviEngine;
"""


# "TVAI Vietnamese calendar adapter": iztro đổi lịch bằng lịch Trung Quốc (UTC+8). Server của web
# thay hai hàm đổi lịch của iztro bằng lịch Việt Nam UTC+7; ở đây làm y như vậy bằng cách chèn một
# móc (hook) vào đầu hai hàm. Móc chỉ chạy khi tuvi_chart_local.js đã đăng ký hàm VN.
IZTRO_HOOKS = {
    "solar2lunar=function(e){":
        "solar2lunar=function(e){var __v=globalThis.__tvaiSolar2Lunar&&globalThis.__tvaiSolar2Lunar(e);if(__v)return __v;",
    "lunar2solar=function(e,t){":
        "lunar2solar=function(e,t){var __v=globalThis.__tvaiLunar2Solar&&globalThis.__tvaiLunar2Solar(e,t);if(__v)return __v;",
    "return{yearly:y,monthly:d,daily:f,hourly:F,":
        "var __h=globalThis.__tvaiGanZhi&&globalThis.__tvaiGanZhi(e,n,t,y,d);if(__h){y=__h[0];d=__h[1]}"
        "return{yearly:y,monthly:d,daily:f,hourly:F,",
}


def patch_iztro(code: str) -> str:
    for old, new in IZTRO_HOOKS.items():
        if code.count(old) != 1:
            raise SystemExit(f"iztro.min.js: không tìm thấy đúng một chỗ '{old}' để gắn lịch Việt Nam")
        code = code.replace(old, new)
    return code


def build() -> dict:
    order: list[str] = []
    state: dict[str, int] = {}
    sources: dict[str, str] = {}

    def load(name: str) -> str:
        src = (RAW / name).read_text(encoding="utf-8")
        if name in EXTRACT:
            src = extract_declarations(src, EXTRACT[name])
        return src

    def visit(name: str, chain: tuple[str, ...]) -> None:
        if state.get(name) == 2:
            return
        if state.get(name) == 1:
            raise SystemExit("Vòng import: " + " -> ".join(chain + (name,)))
        if name in FORBIDDEN and name not in EXTRACT:
            raise SystemExit(f"Module DOM {name} bị kéo vào bundle qua: " + " -> ".join(chain))
        state[name] = 1
        sources[name] = load(name)
        for dep in imports_of(sources[name]):
            visit(dep, chain + (name,))
        state[name] = 2
        order.append(name)

    for entry in ENTRY:
        visit(entry, ())

    api = API_SRC.read_text(encoding="utf-8")
    for dep in imports_of(api):
        if dep not in sources and dep != "tuvi_chart_local.js":
            raise SystemExit(f"tuvi_engine_api.js import {dep} nhưng module này không có trong ENTRY")

    # Thư viện UMD chạy ở phạm vi toàn cục: iztro gắn `self.iztro`, lunar.js gắn Solar/Lunar/... vào `this`.
    vendor = ["/* --- thư viện bên thứ ba (MIT), nguyên văn từ crawler/vendor --- */\n"
              "var self = typeof self !== 'undefined' ? self : globalThis;\n"]
    for path in VENDOR:
        code = path.read_text(encoding="utf-8")
        if path.name == "iztro.min.js":
            code = patch_iztro(code)
        vendor.append(f"/* {path.name} */\n" + code + "\n;\n")
    parts = vendor + [PRELUDE % {"base": BASE}]
    parts.append(transform("tuvi_chart_local.js", LOCAL_CHART.read_text(encoding="utf-8")))
    for name in order:
        parts.append(transform(name, sources[name]))
    parts.append(transform("@api", api))
    parts.append(POSTLUDE)
    text = "".join(parts)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(text, encoding="utf-8")

    all_modules = sorted(p.name for p in RAW.glob("*.js"))
    info = {
        "bundled": [m for m in order if m not in EXTRACT],
        "extractedOnly": sorted(EXTRACT),
        "excluded": [m for m in all_modules if m not in order],
        "bytes": len(text.encode("utf-8")),
    }
    print(f"Bundle: {OUT} — {info['bytes'] / 1024:.0f} KB, {len(order)} module")
    print("  Gồm:", ", ".join(info["bundled"]))
    print("  Chỉ trích hàm thuần:", ", ".join(info["extractedOnly"]))
    print("  Loại:", ", ".join(info["excluded"]))
    return info


def run_test() -> int:
    test = Path(__file__).resolve().parent / "tuvi_engine_test.js"
    if not Path(JSC).exists():
        print("Không thấy jsc của macOS, bỏ qua kiểm thử.")
        return 0
    args = [JSC, str(test), "--", str(OUT)]
    args += [str(FIXTURES / n) for n in
             ("chart_male_1990.json", "chart_male_1990_forecast.json", "chart_female_1995.json",
              "chart_lunar_leap_2001.json", "chart_female_1984_h00.json", "chart_male_2000_h22.json",
              "chart_female_1975.json")]
    done = subprocess.run(args, capture_output=True, text=True)
    print(done.stdout)
    if done.stderr.strip():
        print(done.stderr, file=sys.stderr)
    ok = done.returncode == 0 and "ALL OK" in done.stdout
    print("KIỂM THỬ:", "ĐẠT" if ok else "LỖI")
    return 0 if ok else 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="không tải lại từ web")
    parser.add_argument("--test", action="store_true", help="chạy thử bundle bằng jsc")
    args = parser.parse_args()
    if not args.offline:
        download_all()
    build()
    return run_test() if args.test else 0


if __name__ == "__main__":
    sys.exit(main())
