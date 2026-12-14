#!/usr/bin/env python3
"""Run actual catalog/formatter in Luau CLI; no Roblox or mocked finances."""
import json, re, shutil, subprocess
from pathlib import Path
ROOT=Path(__file__).resolve().parents[2]
tools=ROOT/'.tools/luau-0.744'
def tool(name):
 return str(tools/name) if (tools/name).is_file() else shutil.which(name)
audit=ROOT/'.research/art-v3'
audit.mkdir(parents=True,exist_ok=True)
metadata=json.loads((ROOT/'scripts/localization/catalog.json').read_text())
rows=metadata['entries']
by_key={r['key']:r['source']for r in rows}
# Parse actual runtime source, rather than guessing formatting call sites by
# regex. Verify string.format arity and every comparison's source literal.
format_calls=[];comparisons=[];ascii_display=[]
unsafe_patterns=[]
def localized_expression(node):
 if isinstance(node,list):return any(localized_expression(value) for value in node)
 if not isinstance(node,dict) or node.get('type')=='AstExprFunction':return False
 if node.get('type')=='AstExprCall':
  func=node.get('func',{})
  owner=func.get('expr',{}).get('local',{}).get('name')
  if owner in ('Text','L10n','L','T') and func.get('index') in ('text','display','format','plural','source'):
   return True
 return any(localized_expression(value) for value in node.values())
def inspect_pattern(node,file):
 func=node.get('func',{})
 method=func.get('index')
 if method not in ('match','gmatch','gsub','find'):return
 args=node.get('args',[])
 if not node.get('self'):
  if func.get('expr',{}).get('global')!='string':return
  args=args[1:]
 if method=='find' and len(args)>=3 and args[2].get('value') is True:return
 # Both a Lua pattern and a gsub replacement interpret punctuation in translations.
 # A function replacement returns literal text; a plain find also treats it literally.
 for role,value in zip(('pattern','replacement') if method=='gsub' else ('pattern',),args):
  if localized_expression(value):
   unsafe_patterns.append((file,node['location'],method,role))
def presentation_literals(node):
 if not isinstance(node,dict):return []
 tag=node.get('type')
 if tag=='AstExprConstantString':return [node.get('value','')]
 if tag=='AstExprGroup':return presentation_literals(node.get('expr'))
 if tag=='AstExprIfElse':return presentation_literals(node.get('trueExpr'))+presentation_literals(node.get('falseExpr'))
 if tag=='AstExprBinary' and node.get('op')in('Concat','Or','And'):
  return presentation_literals(node.get('left'))+presentation_literals(node.get('right'))
 if tag=='AstExprCall'and node.get('func',{}).get('index')=='format'and node.get('func',{}).get('expr',{}).get('global')=='string':
  return presentation_literals((node.get('args')or [{}])[0])
 return []
def walk(node,file):
 if isinstance(node,list):
  for v in node:walk(v,file)
 elif isinstance(node,dict):
  if node.get('type')=='AstExprCall':
   func=node.get('func',{})
   inspect_pattern(node,file)
   if func.get('index')=='format'and func.get('expr',{}).get('global')=='string'and node.get('args'):
    first=node['args'][0]
    if first.get('type')=='AstExprCall'and first.get('func',{}).get('index')in('text','source'):
     key=first['args'][0].get('value')
     if key in by_key:format_calls.append((key,len(node['args'])-1,file,node['location']))
  if node.get('type')=='AstExprBinary'and node.get('op')in('CompareEq','CompareNe'):
   for side in ('left','right'):
    value=node.get(side,{})
    if value.get('type')=='AstExprCall'and value.get('func',{}).get('index')in('text','source'):
     key=value['args'][0].get('value')
     if key in by_key:comparisons.append((file,node['location'],key,by_key[key]))
  if node.get('type')=='AstStatAssign':
   for var,value in zip(node.get('vars',[]),node.get('values',[])):
    if var.get('index')in('Text','ActionText','ObjectText','PlaceholderText'):
     for text in presentation_literals(value):
      if re.search('[A-Za-z]',text):ascii_display.append((file,node['location'],text))
  for value in node.values():walk(value,file)
if not tool('luau-ast') or not tool('luau'):
 raise SystemExit('Both luau and luau-ast are required in PATH or .tools/luau-0.744')
for path in sorted((ROOT/'src').rglob('*.luau')):
 if path.parent.name=='CatalogData' or path.name in ('Sources.luau','English.luau'):continue
 file=path.relative_to(ROOT).as_posix()
 result=subprocess.run([tool('luau-ast'),str(ROOT/file)],capture_output=True,text=True,encoding="utf8",errors="replace",check=True)
 walk(json.loads(result.stdout),file)
assert not unsafe_patterns,('Localized text used as a Lua pattern or gsub replacement',unsafe_patterns)
# A naked format directive is never translated or dropped by lookup. Literal
# percentages do not enter string.format unless the existing call site did so.
format_pattern=re.compile(r'%(?:[-+ #0]*)(?:[0-9]+)?(?:\.[0-9]+)?([cdiouxXeEfgGqs%])')
for key,count,file,location in format_calls:
 specs=[m[1]for m in format_pattern.finditer(by_key[key])if m[1]!='%']
 assert len(specs)==count,(file,location,by_key[key],specs,count)
(ROOT/'.research/art-v3/localization-ast-audit.json').write_text(json.dumps({'format_calls':format_calls,'comparison_sources':comparisons,'ascii_display_assignments':ascii_display},ensure_ascii=False,indent=2))
# DEV is an explicitly untranslated tester-only button. Players' identifiers,
# fictional product names and technical IDs belong in data, not in user text.
# DEV badge is a developer tool; STOP is the international road-sign word.
allowed_display={("src/client/game/DevPanel.luau","DEV"),("src/server/world/DrivingSchoolScene.luau","STOP")}
unexpected=[(file,line,label) for file,line,label in ascii_display if (file,label) not in allowed_display]
assert not unexpected,('Unlocalized literal in a runtime text property',unexpected)
assert not any(len(row['source'])>1000 for row in rows),'Technical JSON must not enter native entries'
assert not any(row['source']=='СР63'for row in rows),'Persisted document series must not be translated'
constants=(ROOT/'src/shared/civic/DocumentConstants.luau').read_text()
assert 'PassportSeries = "СР63"'in constants
def runtime_catalog(name):
 code=(ROOT/f'src/shared/localization/{name}.luau').read_text()
 code=code.replace('require("./CatalogData/', 'require("../../src/shared/localization/CatalogData/')
 return re.sub(r'require\(script\.Parent\.CatalogData\.(\w+)\)',
               lambda m:'require("../../src/shared/localization/CatalogData/'+m[1]+'")',code)
sources=runtime_catalog('Sources')
text=(ROOT/'src/shared/localization/Text.luau').read_text()
needle='local Sources: { [string]: string } = require(script.Parent.Sources)'
assert text.count(needle)==1
text=text.replace(needle,'local Sources: { [string]: string } = __TestSources')
english=runtime_catalog('English')
text=re.sub(r'require\(script.Parent.English\)', '__TestEnglish', text)
text=re.sub(r'require\(script.Parent.(LocaleRules|LocaleKeys|DisplayCatalog)\)', lambda m:'require("../../src/shared/localization/'+m[1]+'")', text)

pieces=['local __Catalog = (function()\n'+sources+'\nend)()\n', 'local __TestEnglish = table.clone((function()\n'+english+'\nend)())\n',
'''local __TestSources = table.clone(__Catalog)
__TestSources["Fixture.Named"] = "{name} / {amount} / {missing}"
__TestEnglish["Fixture.Named"] = "English {amount}, {name}, {missing}"
__TestSources["Fixture.Dynamic"] = "%d • %s"
__TestEnglish["Fixture.Dynamic"] = "%d / %s"
local Text = (function()
'''+text+'\nend)()\n']
for key,count,file,location in format_calls:
 specs=[m[1]for m in format_pattern.finditer(by_key[key])if m[1]!='%']
 for n in (0,1,2,5,11,21,101):
  args=[json.dumps(str(n))if spec in('s','q')else str(n+.25)if spec in('f','e','E','g','G')else str(n)for spec in specs]
  tail=(', '+', '.join(args))if args else''
  pieces.append('assert(string.format(Text.text('+json.dumps(key)+')'+tail+') == string.format('+json.dumps(by_key[key],ensure_ascii=False)+tail+'))\n')
for row in rows:
 pieces.append('assert(Text.text('+json.dumps(row['key'])+') == '+json.dumps(row['source'],ensure_ascii=False)+')\n')
pieces.append('''
assert(not pcall(function() Text.text("Missing.Key") end), "unknown key must fail loudly")
assert(Text.format("Fixture.Named", { name = "100%", amount = 50 }) == "100% / 50 / {missing}", "named fallback must preserve percent and unknown arguments")
Text.setTranslator({ FormatByKey = function(_self, key, args)
 if key == "Fixture.Named" then return args and "native named" or "native source" end
 error("locale entry missing")
end })
assert(Text.text("Fixture.Named") == "native source")
assert(Text.source("Fixture.Named") == "{name} / {amount} / {missing}", "server source must ignore native translations")
assert(Text.format("Fixture.Named", {}) == "native named")
''')
first=rows[0]
pieces.append('assert(Text.text('+json.dumps(first['key'])+') == '+json.dumps(first['source'],ensure_ascii=False)+', "native miss must fall back to Russian")\n')
pieces.append('''Text.setTranslator({ FormatByKey = function() return "" end })
assert(Text.format("Fixture.Named", {name="RU",amount=7}) == "RU / 7 / {missing}")
Text.setTranslator(nil)
assert(Text.text("Fixture.Named") == "{name} / {amount} / {missing}")
print("PASS localization: Russian sources, missing-key rejection, native format integration and failure/empty fallback, named arguments and literal percent")
''')
snapshot=(ROOT/'src/shared/localization/SnapshotText.luau').read_text()
snapshot=re.sub(r'local Text\s*=\s*require\(script.Parent.Text\)', 'local Text = injectedText', snapshot)
pieces.append('local injectedText = Text\nlocal Snapshot = (function()\n'+snapshot+'\nend)()\n')
pieces.append("""
local notices = {}
local disconnect = Text.changed(function(value) table.insert(notices,value) end)
local function checkPrintedMoney()
 for _, amount in {0, -150, 1550, 10000, 120305, 1550.25} do
  local printed=Text.money(amount)
  assert(Text.display(printed)==printed, "Currency changed under a second display pass: "..printed)
  assert(Text.display("• "..printed.." / "..printed)=="• "..printed.." / "..printed, "Currency in a card changed")
 end
 assert(Text.display(" ₽")==" ₽")
 local due=Text.format("Text.be1360e08638",{amount=1550})
 assert(Text.display(due)==due)
 local wage=Text.source("Text.e73def2e507d").."1200"..Text.source("Text.b1df99c1ce63")
 local tram=string.format(Text.source("Text.327bb50a95b4"),1200)
 for _,item in {wage,tram} do
  local actual=Text.display(Snapshot.pack({Title=item}).Title)
  assert(actual:find(Text.money(1200),1,true) and not actual:find("1200 ₽",1,true),actual)
 end
 local code="2026 | 0654321 | 42357 · "
 local combined=Text.display(code..wage)
 assert(combined:sub(1,#code)==code and combined:find(Text.money(1200),1,true),combined)
end
local function fuelAtPump()
 return Text.format("Text.6b1d766be00f",{model="Volna", amount=Text.number(8,2),capacity=Text.number(45)})
end
Text.setLocale("en")
checkPrintedMoney()
assert(fuelAtPump()=="Volna · 8.00 / 45 L")
assert(Text.format("Text.0c327c4fa17d",{seconds=Text.number(9,1)})=="≈ 9.0 s")
assert(Text.display("ЛОЛО ПИЦЦА")=="DUDO PIZZA" and Text.display("Лоло Пицца")=="Dudo Pizza")
assert(Text.display("ЛОЛО ПИЦЦА (Cafe_Terrace)")=="Dudo Pizza")
assert(Text.display("Деталь «Синий»: выбери такой же контейнер")=="Part “Blue”: choose the matching container")
assert(Text.format("Fixture.Named", {name="Player",amount=23000}) == "English 23,000, Player, {missing}")
assert(Text.display(Text.message("Fixture.Named",{name="100%", amount=5000, missing=0})) == "English 5,000, 100%, 0")
assert(Text.money(25000) == "25,000 ₽" and Text.distance(1500)=="1.5 km")
assert(Text.format("Text.b9205bac5e6d",{stop="Банкомат"})=="Next stop: ATM","Authored stop names must localize")
assert(Text.format("Fixture.Named",{name="Банкомат",amount=1000,missing=0})=="English 1,000, Банкомат, 0","Never translate a player name as a place")
assert(Text.plural(22,"Stop")=="22 stops" and Text.plural(1.5,"Minute")=="1.5 minutes" and Text.distance(999.9)=="1 km")
for _,n in {0,2,5,11,21} do assert(Text.plural(n,"Token")==tostring(n).." tokens") end
assert(Text.plural(1,"Token")=="1 token")
local reward=Text.format("Text.b6dfbe7e3e73",{money=Text.money(2500),xp=10,tokens=Text.plural(2,"Token")})
assert(Text.display(reward)=="2,500 ₽ · 10 XP · 2 tokens")
local raw={Title="24 • Sam", Passport={FullName="Банк"}, DriverName="Банк", Id="Банк", Action="Банк"}
local wire=Snapshot.pack(raw)
assert(type(wire.Title)=="table" and wire.Passport==raw.Passport)
local displayed=Snapshot.read(wire)
for _,example in {
 {string.format(Text.source("Text.d369754068b4"),Text.source("Text.9143eb5dcc80")), "The foreman needs “Boards”."},
 {string.format(Text.source("Text.d5703b549490"),Text.source("Text.22a1f4af02c4")), "Sort the letters marked “Centre”."},
 {string.format(Text.source("Text.dcbb2352bc3f"),Text.source("Text.9e267f870991")), "Choose a part for this fault: “Flat battery”."},
 {Text.source("Text.fa969c728c73").." 2","Entrance 2"},
 {Text.source("Text.3ab73abee3c7").." 3","Recipient 3"},
 {Text.source("Text.b0cedecc718e").." 1","Bin 1"},
 {Text.source("Text.6fb2a857c537")..Text.source("Text.76528d25af5a")..Text.source("Text.d52115634622").." 2.", "Job “Builder” unlocks at level 2."},
 {Text.source("Text.83c523cf3ef8").." 280"..Text.source("Text.67d71d2c029b"), "Ride requested. Maximum fare: 280 ₽. Held only after a driver accepts."},
} do
 assert(Text.display(Snapshot.pack({Title=example[1]}).Title)==example[2],example[1].." → "..Text.display(example[1]))
end
assert(displayed.Title=="24 / Sam" and displayed.Passport.FullName=="Банк" and displayed.DriverName=="Банк" and displayed.Id=="Банк" and displayed.Action=="Банк")
assert(raw.Title=="24 • Sam", "Packing mutated the server's snapshot")

Text.setLocale("ru")
checkPrintedMoney()
assert(fuelAtPump()=="Volna · 8,00 / 45 л")
assert(Text.format("Text.0c327c4fa17d",{seconds=Text.number(9,1)})=="≈ 9,0 с")
assert(Text.display("ЛОЛО ПИЦЦА")=="ДУДО ПИЦЦА" and Text.display("Лоло Пицца")=="Дудо Пицца")
assert(Text.money(25000) == "25 000 ₽" and Text.distance(1500)=="1,5 км")
assert(Text.plural(22,"Stop")=="22 остановки" and Text.plural(1.5,"Minute")=="1,5 минуты" and Text.distance(999.9)=="1 км")
for n,w in {[0]="жетонов",[1]="жетон",[2]="жетона",[5]="жетонов",[11]="жетонов",[21]="жетон"} do
 assert(Text.plural(n,"Token")==tostring(n).." "..w)
end
reward=Text.format("Text.b6dfbe7e3e73",{money=Text.money(2500),xp=10,tokens=Text.plural(2,"Token")})
assert(Text.display(reward)=="2 500 ₽ · опыт: 10 · 2 жетона")
for _,locale in {"ru","en"} do
 Text.setLocale(locale)
 local function arrival()
  return Text.format("Text.0bbeef8bb716",{driver="Sam",distance=Text.distance(106),time=Text.plural(21,"Second")})
 end
 local plain=arrival()
 Text.setPseudo(true)
 local expanded=arrival()
 assert(expanded=="["..plain..string.rep("~",math.ceil(utf8.len(plain)*.4)).."]","Nested arguments padded twice")
 assert(Text.text("Fixture.Named"):match("~+%]$"))
 -- A HUD notice travels through a translated snapshot, then through the GUI binding.
 -- School theory and feedback previously turned each matching letter into a scooter name.
 for _,key in {"Text.ed87dbbf162a","Text.6058b48adcf8","Text.7586ea983a50","Text.80739340bd06"} do
  local rendered=Snapshot.read(Snapshot.pack({Notice=Text.source(key)})).Notice
  local expected=Text.text(key)
  assert(rendered==expected)
  for _=1,4 do rendered=Text.display(rendered);assert(rendered==expected,"Notice expanded again: "..key) end
  if key=="Text.80739340bd06" then
   assert(rendered:find(if locale=="ru" then "Дудо Пицца" else "Dudo Pizza",1,true),"Old pickup name")
  end
 end
 local arbitrary="Foo [%s] ~ 30% (x-y) + ."
 assert(Text.display(Text.display(arbitrary))==arbitrary,"Arbitrary notice interpreted as a pattern")
 Text.setPseudo(false)
end
disconnect();assert(notices[1]=="en" and notices[2]=="ru")
""")
output=ROOT/'.research/art-v3/localization-tests.luau';output.parent.mkdir(parents=True,exist_ok=True);output.write_text(''.join(pieces))
subprocess.run([tool('luau'),str(output)],check=True,cwd=ROOT)
print('PASS',len(rows),'production keys; AST',len(format_calls),'real format call sites at counts 0/1/2/5/11/21/101;',len(comparisons),'Russian comparison sources audited;',len(ascii_display),'ASCII text assignments reviewed separately')
