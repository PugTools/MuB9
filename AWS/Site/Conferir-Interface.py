"""Navegação em perfil descartável. Só GET no endereço público do projeto."""
import argparse
from pathlib import Path
from urllib.parse import urlsplit
from playwright.sync_api import sync_playwright

base = "https://3.136.153.127"
parser = argparse.ArgumentParser()
parser.add_argument("--preview", type=Path)
parser.add_argument("--out", type=Path, required=True)
parser.add_argument("--pages", nargs="+", default=["inicio", "painel", "cadastro", "downloads"])
parser.add_argument("--widths", nargs="+", type=int, default=[1440, 390])
args = parser.parse_args()
args.out.mkdir(parents=True, exist_ok=True)
files = {"/": "index.html", "/cadastro": "cadastro.html", **{f"/{file}": file for file in
    ["hard.js", "portal.js", "hard.css", "portal.css", "arte2.jpg", "arte3.jpg", "favicon.ico"]}}
errors = []

with sync_playwright() as p:
    browser = p.chromium.launch(channel="msedge", headless=True)
    context = browser.new_context(locale="pt-BR", timezone_id="America/Sao_Paulo", service_workers="block")
    cache = {}
    def route_request(route):
        req = route.request
        path = urlsplit(req.url).path
        if req.method != "GET" or not req.url.startswith(base+"/") or path.startswith("/baixar"):
            errors.append("Pedido inesperado " + path)
            return route.abort()
        if args.preview and path in files:
            return route.fulfill(path=str(args.preview / files[path]))
        if path.startswith("/api/") and path not in ("/api/painel", "/api/central"):
            if path not in cache:
                res = route.fetch(timeout=35000)
                cache[path] = (res.status, res.headers.get("content-type", "application/json"), res.body())
            status, mime, data = cache[path]
            return route.fulfill(status=status, content_type=mime, body=data)
        return route.continue_()
    context.route("**/*",route_request)
    for width in args.widths:
        page = context.new_page()
        height = 915 if width > 760 else 844
        page.set_viewport_size({"width":width,"height":height})
        page.set_default_timeout(26000)
        page.on("pageerror", lambda err: errors.append(str(err)[:150]))
        page.on("response",lambda res: errors.append(str(res.status)+" "+urlsplit(res.url).path)
                if res.status >= 400 and not (res.status == 401 and res.url.endswith("/api/painel")) else None)
        for key in args.pages:
            url = base + ("/cadastro" if key=="cadastro" else "/#"+key)
            page.goto(url,wait_until="domcontentloaded")
            page.wait_for_timeout(230)
            if key=="inicio":
                page.locator("#worldB9 .stats, #worldB9 .notice, #worldB9 .b9-metrics").first.wait_for()
                page.get_by_text("Consultando a programação…", exact=True).wait_for(state="hidden")
                menu = page.locator("#mainMenu")
                button = page.locator("#menuB9")
                if width <= 1080:
                    button.click()
                    menu.wait_for(state="visible")
                    if button.get_attribute("aria-expanded") != "true":
                        errors.append(f"{width} menu não abriu")
                if menu.evaluate("e=>e.scrollWidth > e.clientWidth + 1 || Array.from(e.children).some(a=>a.getBoundingClientRect().right>innerWidth)"):
                    errors.append(f"{width} links fora da tela")
                if width <= 1080:
                    page.keyboard.press("Escape")
                    menu.wait_for(state="hidden")
                    button.click()
                    menu.locator('a[href="#inicio"]').click()
                    menu.wait_for(state="hidden")
                    page.evaluate("scrollTo(0,0)")
            elif key=="cadastro":
                page.locator("#submit").wait_for()
            else:
                page.locator("main:not([aria-busy]) h1").first.wait_for()
            page.evaluate("Promise.all(Array.from(document.images, i=>i.decode().catch(()=>null)))")
            page.wait_for_timeout(170)
            broken = page.evaluate("Array.from(document.images).filter(i=>!i.naturalWidth).length")
            excess = page.evaluate("document.documentElement.scrollWidth-innerWidth")
            failed = page.locator("main h1").first.inner_text().strip() in ("Consulta indisponível","Página não encontrada")
            if broken or excess>1 or failed:
                errors.append(f"{width} {key} imagem={broken}, excesso={excess}, falha={failed}")
            print(width,key,"OK" if not (broken or excess>1 or failed) else "verificar",flush=True)
            page.screenshot(path=str(args.out/f"{key}-{width}.png"), animations="disabled")
        page.close()
    browser.close()
if errors:
    print(errors)
    raise SystemExit(1)

