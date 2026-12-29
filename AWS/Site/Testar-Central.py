from playwright.sync_api import sync_playwright
from urllib.parse import urlsplit
from pathlib import Path
import os,sys
base='https://3.136.153.127'
files=Path(os.environ['TEMP'])/'CentralB929/www'
hero=dict(nome='MagoTeste',ficha='41',classe=0,pontos=100,zen=1000000,nivel=200,master=0,resets=0,forca=20,agilidade=30,vitalidade=40,energia=60,comando=0,ruud=0,gremory=0)
mock=dict(conta=dict(plano=0,sessao=0,gp=0,wcoinC=0,wcoinP=0,zenBau=0),personagens=[hero,dict(hero,ficha='42',classe=64,nome='LordeTeste')],login='B9Teste',chamados=[],vip=dict(al=0,nome='Free',estado='Ativo'))
with sync_playwright() as pw:
 b=pw.chromium.launch(channel='msedge',headless=True)
 for width in [1366,390]:
  p=b.new_page(viewport={'width':width,'height':850},service_workers='block')
  p.set_default_timeout(9000)
  errors=[]; posts=[]
  p.on('pageerror',lambda err:errors.append(str(err)))
  p.on('dialog',lambda d:d.accept())
  def handle(route):
   req=route.request
   path=urlsplit(req.url).path
   if req.url.startswith(base+'/') and path=='/api/central' and req.method=='POST':
    posts.append(req.post_data)
    return route.fulfill(json=dict(ok=True,mensagem='OK'))
   if req.method!='GET' or not req.url.startswith(base+'/'):return route.abort()
   if path=='/api/central':
    lote=dict(id='1'*32,qtd=1,item=7181,atributos='Bless')
    return route.fulfill(json=dict(ativo=True,instalado=True,personagens=[dict(hero,custo=1000000,feitos=0,pontosReset=500)],saldo=[dict(livre=True,zen=5000,gp=0,taxaDireta=3,taxaLeilao=5)],premios=[],depositos=[],banco=[lote],ofertas=[dict(lote,modo='direta',minimo=500,taxa=3,fim='2027-01-01T00:00:00Z')],vendas=[],extrato=[]))
   if path=='/api/painel':return route.fulfill(json=mock)
   if path in ['/hard.js','/hard.css','/'] and '--live' not in sys.argv:return route.fulfill(path=str(files/(path[1:] or 'index.html')))
   return route.continue_()
  p.route('**/*',handle)
  try:
   p.goto(base+'/#painel')
   for tab,op in [('reset','programar'),('banco','anunciar'),('mercado','comprar')]:
    p.goto(base+'/#central/'+tab)
    f=p.locator('form[data-op="'+op+'"]')
    f.wait_for()
    assert p.locator('.b9-dock [aria-current=page]').get_attribute('href')=='#central/'+tab
    assert p.evaluate('document.documentElement.scrollWidth<=innerWidth+1'),tab
    if tab=='reset':
     p.locator('.b9-more summary').click()
     p.locator('.b9-more a[href="#senha"]').wait_for()
     p.locator('.b9-more summary').click()
     if '--capture' in sys.argv:p.screenshot(path=str(Path(os.environ['TEMP'])/'b9hud'/f'hud-{width}.png'))
    if op=='anunciar':
     f.locator('input[name=num]').fill('500')
     assert '485' in f.locator('output').inner_text()
    with p.expect_request(lambda r:r.method=='POST'):
     f.locator('button[type=submit]').click()
    p.wait_for_timeout(300)
    values=posts[-1].split('\n')
    assert len(values)==9 and values[0]==op and values[-1]=='confirmo',values
    assert values[4]==('1000000' if op=='programar' else '500')
   assert not errors,errors
   print(width,'OK')
  except Exception:
   print(errors,p.locator('body').inner_text()[-400:])
   raise
  finally:p.close()
 b.close()
