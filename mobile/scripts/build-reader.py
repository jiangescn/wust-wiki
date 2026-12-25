"""Package Wiki's generated article components and assets for Android's local renderer."""
import json
import os
import re
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

from reader_images import reader_images

mobile = Path(__file__).resolve().parents[1]
site = Path(os.environ.get("WIKI_READER_SITE", mobile.parent / ".output/public")).resolve()
images = reader_images(site)
# A distant map must not hold up the article's load event on a slow connection.
lazy_image = re.compile(r'<img\b(?=[^>]*\bsrc="/(?:' + '|'.join(map(re.escape, images)) + r')")(?![^>]*\bloading=)')
catalog = json.loads((mobile / "assets/native.json").read_text(encoding="utf-8"))["articles"]
native = {"/study/clubs", "/navigation", "/study/status", "/study/curriculum", "/study/grades", "/study/contest", "/life/nearby"}
routes = sorted(set(catalog) - native | {"/previews/example"})
output = mobile / "android/app/src/main/assets/wiki-reader.zip"
with ZipFile(output.with_suffix(".partial"), "w", compression=ZIP_DEFLATED) as bundle:
    for name in ("_nuxt", "_fonts", "fonts", "images", "__nuxt_content", "raw"):
        for file in sorted((site / name).rglob("*")):
            if file.is_file() and file.suffix not in (".map", ".apk"):
                relative = file.relative_to(site).as_posix()
                if relative not in images:
                    bundle.write(file, relative)
    for name in ("favicon.svg", "xiyou-channel-qr.svg"):
        bundle.write(site / name, name)
    for route in routes:
        folder = site / route.lstrip("/")
        html = (folder / "index.html").read_text(encoding="utf-8")
        html = lazy_image.sub('<img loading="lazy"', html)
        target = ("main.blog-showcase" if route in ("/blog-components", "/previews/example")
                  else "main.xupt-coder-page" if route in ("/coder", "/coder/blog")
                  else "article.md-tech")
        style = f"""<style id="app-article">
        #__nuxt:has({target}) > :not(:has({target})):not({target}),
        #__nuxt :has({target}) > :not(:has({target})):not({target}) {{display:none!important}}
        #__nuxt :has({target}) {{margin:0!important;padding:0!important;min-height:0!important;display:block!important}}
        article.md-tech {{padding:8px 16px 32px}}
        .dormitory-lookup,.bed-demo {{display:none!important}}
        /* Preserve the preview's LinkList spacing before Vue loads the scoped Link styles. */
        .xupt-coder .link-list .link.card {{margin:0}}
        .blog-showcase article.md-tech {{padding:0}} .showcase-header,.xupt-coder-page .wiki-breadcrumbs {{display:none!important}}
        html {{scroll-padding-top:8px;background:#f3f5fc;color-scheme:light;--reader-action:#dbe6ff;--reader-ink:#0c317f}}
        html.dark {{background:#10131c;color-scheme:dark;--reader-action:#233f79;--reader-ink:#e1eaff}}
        html[data-wiki-classic] {{background:#fafafa}}
        html.dark[data-wiki-classic] {{background:#1b1b1f}}
        body {{background:inherit}}
        html[data-reader-pending] body {{opacity:0!important}}
        .blog-showcase .showcase-layout {{min-width:0}}
        .blog-showcase :is(.showcase-main,.showcase-aside) {{max-width:100%}}
        .app-component-tools {{display:flex;justify-content:flex-end;margin:.25rem 0}}
        button.app-component-action {{
          box-sizing:border-box;min-height:48px;padding:.5rem 1rem;border:0;
          border-radius:28px;background:var(--reader-action);color:var(--reader-ink);font:inherit;
          font-size:.875rem;font-weight:600;transition:border-radius .13s ease
        }}
        button.app-component-action:active {{border-radius:12px}}
        html[data-wiki-classic] button.app-component-action {{
          min-height:44px;padding:.25rem .75rem;border:1px solid var(--c-border);
          border-radius:.75rem;background:var(--c-bg-1);color:var(--c-primary);font:inherit;font-size:.875rem
        }}
        html[data-wiki-classic] button.app-component-action:active {{background:var(--c-primary-soft)}}
        button.app-component-action:focus-visible {{outline:2px solid var(--reader-ink);outline-offset:2px}}
        @media (prefers-reduced-motion:reduce) {{
          button.app-component-action {{transition:none}}
          .blog-components * {{animation-duration:0s!important;transition-duration:0s!important}}
        }}
        </style>"""
        # Nuxt restores its own interactive Vue tree. Keep both its SSR markup and route payload.
        html = html.replace("</head>", style + '<script src="/app-reader.js"></script></head>', 1)
        bundle.writestr(route.lstrip("/") + "/index.html", html)
        bundle.write(folder / "_payload.json", route.lstrip("/") + "/_payload.json")
    script = (mobile / "scripts/reader-links.js").read_text(encoding="utf-8")
    bundle.writestr("app-reader.js", script.replace("/* reader-images */", json.dumps(["/" + p for p in images])))
output.with_suffix(".partial").replace(output)
print(f"{len(routes)} article routes in {output.name}, {output.stat().st_size:,} bytes")
