from playwright.sync_api import sync_playwright
from urllib.parse import urlsplit
from pathlib import Path
import os,sys
base='https://3.136.153.127'
files=Path(os.environ['TEMP'])/'PainelB929/www'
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
   if req.url.startswith(base+'/') and path=='/api/atributos' and req.method=='POST':
    posts.append(req.post_data)
    return route.fulfill(json=dict(ok=True,pontos=0,zen=959000))
   if req.method!='GET' or not req.url.startswith(base+'/'):return route.abort()
   if path=='/api/painel':return route.fulfill(json=mock)
   if path=='/hard.js' and '--live' not in sys.argv:return route.fulfill(path=str(files/'hard.js'))
   return route.continue_()
  p.route('**/*',handle)
  try:
   p.goto(base+'/#painel')
   p.locator('[href="#planejar/personagem-41"]').first.click()
   p.locator('#plSalvar').click()
   p.get_by_text('Pontos aplicados em MagoTeste').first.wait_for()
   assert posts==['41\n0\n100\n1000000\n20\n30\n40\n60\n0\n25\n25\n25\n25\n0'],posts
   p.goto(base+'/#planejar/personagem-42')
   p.locator('#pl_comando').wait_for()
   for word in ['addstr','addagi','addvit','addene','addcmd','f','a','v','e','c']:
    p.locator('#plChat').fill('/'+word+' 3')
    p.locator('#plLer').click()
    assert p.locator('#plSalvar').count()==1
    assert p.locator('#plResultado button[data-copy]').get_attribute('data-copy')=='/'+dict(addstr='f',addagi='a',addvit='v',addene='e',addcmd='c').get(word,word)+' 3'
   p.locator('#plChat').fill('/addstr -5')
   p.locator('#plLer').click()
   assert not p.locator('#plSalvar').count()
   assert p.locator('#plPessoa').input_value()=='1'
   p.locator('#plModo').select_option('exato')
   p.locator('#pl_forca').fill('101')
   assert not p.locator('#plSalvar').count()
   p.locator('#pl_comando').fill('3')
   p.locator('#pl_forca').fill('0')
   p.locator('#plSalvar').wait_for()
   p.goto(base+'/#comandos')
   box=p.locator('[data-atributo="/addstr"]')
   box.locator('input').fill('32')
   assert box.locator('button').get_attribute('data-copy')=='/addstr 32'
   assert not errors,errors
   print(width,'OK')
  except:
   print(errors,p.locator('body').inner_text()[-550:]);raise
  p.close()
 b.close()
