"""Offline HTML for reviewing the first chapter. Run from anywhere with Python 3, bs4 and Pillow."""
from pathlib import Path
import base64, json, math, io, re, hashlib, collections
from PIL import Image, ImageDraw
BASE=Path(__file__).resolve().parent
SRC=BASE.parent
ROOT=SRC.parents[2]
read=lambda f: json.loads(f.read_text(encoding='utf-8-sig'))
save=lambda f,d: (BASE/f).write_text(json.dumps(d,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
from bs4 import BeautifulSoup
def read_routes(file):
 soup=BeautifulSoup(Path(file).read_text(encoding="utf-8"),"html.parser")
 edges={}
 for board in soup.select(".board"):
  for a,b,rev,*gate in json.loads(board["data-edges"]):
   edges[a,b]=gate[0] if gate else ''
   if rev:edges[b,a]=''
 for css,key in [('a.portal[data-from]','data-from'),('a[data-return-from]','data-return-from')]:
  for link in soup.select(css):
   edges[link[key],link["href"][1:]]=''
 for a in soup.select("a[data-unlock]"):edges[a.find_parent("article")["id"],a["href"][1:]]=a['data-unlock']
 return edges

graphfile=ROOT/'docs/chapter_one_density/chains.html'
data=json.loads(graphfile.read_text(encoding='utf-8').split('const data = ')[1].split(';\n')[0])
atlas=read(SRC/'manifest.json')
rooms={r['id']:r for r in atlas['rooms']}
dialogue=read(SRC/'dialogue/west.json')+read(SRC/'dialogue/blue.json')
dialogs={d['id']:d for d in dialogue}
stage=read(SRC/'staging/manifest.json')
raw=read(BASE/'violet.json')|read(BASE/'passes.json')|read(BASE/'blue.json')
assert raw.keys()==rooms.keys(), raw.keys()^rooms.keys()
catalog={}
pictures={}
def image(key,path,color='#17181e',size=110):
    if path.suffix=='.jpg':
        b=path.read_bytes()
        with Image.open(path) as a:
            assert a.format=='JPEG' and max(a.size)<=1600 and len(b)<=204800
    else:
        im=Image.open(path).convert('RGBA')
        im.thumbnail((size,size),Image.Resampling.LANCZOS)
        matte=Image.new('RGB',im.size,color)
        matte.paste(im,mask=im.getchannel('A'))
        out=io.BytesIO()
        matte.save(out,'JPEG',quality=92,optimize=True)
        b=out.getvalue()
    pictures[key]='data:image/jpeg;base64,'+base64.b64encode(b).decode()
for key,path,col in [('map','prologue/items/rolled_map_scroll_alpha','#191b20'),('plan','prologue/items/rolled_blueprint_scroll_alpha','#191b20'),
 ('pry','items/kovyryalka_driven','#424550'),('Ф','prologue/resonators/resonator_purple_tyrian_alpha_cropped','#211632'),
 ('LMB','ui/input_prompts/mouse_left','#191b20'),('RMB','ui/input_prompts/mouse_right','#191b20'),('E','ui/input_prompts/keyboard_e','#191b20')]:
    image('@'+key,ROOT/('godot/assets/'+path+'.png'),col)
image('@С',SRC/'props/camp-blue.png','#0c1e39')
image('@book',SRC/'props/ferry-journal.png','#191b20')
contract=(ROOT/'godot/scripts/ui/SceneUiContract.gd').read_text('utf-8')
rects={k:[int(float(n)) for n in v.split(',')] for k,v in re.findall(r'const (\w+)_RECT := Rect2\(([^)]+)\)',contract)}
assert rects['GAMEPLAY']==[16,84,1076,568] and rects['ARENA']==[80,84,1012,568]
edges=read_routes(ROOT/'docs/chapter_one_movement_graph.html')
assert len(edges)==69
for r,v in rooms.items():
    if v['parent']:
        edges[v['parent'],r]='';edges[r,v['parent']]=''
# The strategy is chosen before the final field, the decision is committed there.
extra={('ferry','shore'):'ferry',('secret','iout'):'seen:iout',('line','battle'):'',('line','race'):'race_start',
 ('battle','after'):'line/gold,grey',('race','after'):'line/other',('fight','return'):'rescue',
 ('vout','camp'):'ferry',('iout','hub'):'camp'}
edges.update(extra)
edges['traces','war']='war/other'
edges['iout','secret']='slab'
edges['secret','iout']='slab'
edges['battle','line']='withdraw'
edges['siege','town']='bridge'
edges['sea','vout']='sea'
edges['song','port']='moored'
edges['line','road']='notstarted'
edges['line','battle']='notstarted'
gdesc={'ferry':'Закончить переправу или договориться с Рахном об обходе.','seen:iout':'Короткий путь открывается со стороны выхода из города.',
 'song/other':'Отдать швартов.','song/gold,grey':'Выйти с кормчими по песне или по ориентирам.',
 'song':'Вернуться в порт после выхода с кормчими или морского испытания.','camp':'Передать условия у ворот или вернуть письмо Рахну.',
 'cat':'Закончить работу во дворе собора.','war/other':'После разрушения реликвий семьи отодвинут засов.',
 'court':'Получить распоряжение у трона.','race_start':'Запустить механизм у боковой дороги. Осмотр старт не включает.',
 'line/gold,grey':'Остановить наступление у постов или закрыть горловину.','line/other':'Закончить круг отменённой гонки.',
 'rescue':'Дождаться вмешательства Крона и отойти по его сигналу.'}
gdesc.update(slab='Открыть плиту со стороны города смешанным резонансом или Ковырялкой.',withdraw='Вернуться к старту можно до фиксации обороны.',bridge='Опустить мосток за воротком в галерее.',sea='Провести судно у буя и повернуть румпель.',notstarted='После запуска заезда нужно пройти круг.')
gdesc['moored']='Судно уже отходит. Завершите отплытие, затем вернитесь в порт с выхода.'
assert len(edges)==90
# Directed links are keyed by both endpoints, never by their order in the graph.
# Each centre and size is a percentage of the rendered crop, not the source bitmap.
passages=read(BASE/'passages.json')
assert {(a,b) for a,items in passages.items() for b in items}=={(a,b) for a,b in edges if not rooms[a]['parent']}
def passage(k,b,gate,bounds,taken):
    ax,ay,w,h=bounds
    if rooms[k]['parent']:
        # Dismiss towards the viewer, clear of the seal on close-up 07.
        assert rooms[k]['parent']==b
        x,y=pickpin(ax+w*(.36 if k=='zoom-07' else .5),ay+h*.95,bounds,taken,49)
        width,height=82,48
        side,hint,shape='back','Вернуться к общему виду',[]
    else:
        side,u,v,sx,sy,hint,*shape=passages[k][b]
        assert side in ('L','R','T','B','TL','TR','BL','BR','Z')
        assert (side=='Z')==(rooms[b]['parent']==k)
        x,y=round(ax+w*u/100),round(ay+h*v/100)
        width,height=2*round(w*sx/200),2*round(h*sy/200)
        assert all(math.hypot(x-i,y-j)>=46 for i,j in taken),(k,b,x,y)
        taken.append((x,y))
    left,top=x-width//2,y-height//2
    assert min(width,height)>=48 and ax<=left and ay<=top and left+width<=ax+w and top+height<=ay+h,(k,b)
    # The same polygon drives pointer hit-testing and painted highlights.
    polygon=shape[0] if shape else [[9,0],[91,0],[100,13],[100,87],[91,100],[9,100],[0,87],[0,13]]
    return dict(to=b,gate=gate,why=gdesc[gate] if gate else '',side=side,pin=[x,y],
                hit=[left,top,width,height],polygon=polygon,landmark=hint)
def clamp(x,a,b):return max(a,min(b,x))
def frame(r,room,items):
    aw,ah=room['size']
    ax,ay,w,h=rects['ARENA' if room['kind']=='arena' else 'GAMEPLAY']
    bounds=[ax,ay,w,h]
    if room['kind']=='arena':
        return bounds,[ax,ay,w,h]
    # Preserve the aspect ratio. Reframe vertically while keeping the interactions within the safe rectangle.
    lo=min([max(0,t['y']-min(t['h']/2,4)) for t in items]+[18])/100
    hi=max([min(100,t['y']+min(t['h']/2,4)) for t in items]+[82])/100
    k=max(h/ah,min(w/aw,(h-12)/max(1,(hi-lo)*ah)))
    dw,dh=round(aw*k),round(ah*k)
    yoff=clamp((dh-h)*.51,max(0,dh*hi-h+5),min(dh-h,dh*lo-5))
    return bounds,[round(ax+(w-dw)/2),round(ay-clamp(yoff,0,dh-h)),dw,dh]
def pickpin(x,y,bounds,taken,step=36):
    ax,ay,w,h=bounds
    tx,ty=x,y
    for radius in range(0,241,6):
        for j in range(16):
            a=math.pi*(j/8-.5)
            px=round(clamp(tx+radius*math.cos(a),ax+19,ax+w-19))
            py=round(clamp(ty+radius*math.sin(a),ay+19,ay+h-19))
            if all(math.hypot(px-i,py-k)>=step for i,k in taken):
                taken.append((px,py));return [px,py]
    raise ValueError([x,y])
def action_regions(room,items):
    k=room['id'];bounds,box=frame(k,room,items)
    room.update(bounds=bounds,art=box)
    ax,ay,w,h=bounds;left,top,dw,dh=box
    taken=[]
    for i,t in enumerate(items):
        t['id']=k+'.'+str(i+1).zfill(2)
        x=round(left+dw*t['x']/100);y=round(top+dh*t['y']/100)
        t['target']=[x,y]
        assert ax<=x<=ax+w and ay<=y<=ay+h,(k,t['name'],x,y,bounds)
        t['pin']=pickpin(x,y,bounds,taken)
        dx,dy=max(10,round(t['w']*dw/200)),max(10,round(t['h']*dh/200))
        x0,y0=max(ax,x-dx),max(ay,y-dy)
        t['hit']=[x0,y0,min(ax+w,x+dx)-x0,min(ay+h,y+dy)-y0]
    room['routes']=[]
    for (a,b),gate in edges.items():
        if a==k:
            door=passage(k,b,gate,bounds,taken)
            x,y,w,h=door['hit']
            for other in items+room['routes']:
                p,q,u,v=other['hit']
                if x+w<=p or p+u<=x or y+h<=q or q+v<=y:
                    continue
                # A staircase may run around a fastening. Check the actual clickable
                # silhouette against the item, keeping separate boxes for exits.
                assert 'id' in other,(k,b,other.get('to'))
                mask=Image.new('1',(w,h))
                ImageDraw.Draw(mask).polygon([(round(w*i/100),round(h*j/100)) for i,j in door['polygon']],fill=1)
                assert not mask.crop((p-x,q-y,p+u-x,q+v-y)).getbbox(),(k,b,other['id'])
            room['routes'].append(door)

labels={'2.1':'Осмотр','2.2':'Подбор','2.3':'Разговор','2.4':'Механизм','wave':'Приёмник','gear':'Личное','handoff':'Передача'}
legacy={'Рахн':'2.3','Приёмный блок':'wave','Тормоз':'2.4','Журнал':'gear','Паром':'2.4'}
for idx,(k,room) in enumerate(rooms.items(),1):
    meta=data['screens'][k]
    room['index']=idx
    if 'navigation' in room:
        room.update(room.pop('navigation'))
        room.pop('clean',None)  # paired with the old composition in the album
    plate=room['kind']=='story' and 'clean' in room
    room['code']=room['role'] if room['role'].startswith(('КП','№')) else room['role'].split(' · ')[-1] if room['kind']=='arena' else {'violet':'Ф','indigo':'СФ','blue':'С'}[room['disc']]+'–'+str(idx).zfill(2)
    room['dialogue']=[x['id']for x in dialogue if x['room']==k]
    items=raw[k]
    prev={i['name']:i for i in meta['items']} if k!='ferry' else {n:dict(name=n,group=g) for n,g in legacy.items()}
    assert not set(prev)-{t['name']for t in items}, (k,set(prev)-{t['name']for t in items})
    for g in room['goods']:
        catalog[g['name']]=dict(room=k,targets=[])
        image('i:'+g['name'],SRC/g['jpg'])
    room['goods']=[g['name'] for g in room['goods']]
    image(k,SRC/(('chroma_review/preview/'+k+'-fitted.jpg') if plate else room.get('staged',room['jpg'])))
    if room['kind']=='zoom':image(k+':empty',SRC/room['jpg'])
    # Whole-scene plates stay in the source album. Only staged pick-ups are masked in close-ups.
    coords={n:(x*100,y*100)for n,x,y in room.get('anchors',[])}
    for t in items:
        n=t['name'];was=prev.get(n,{})
        t['group']=was.get('group',t.get('group','2.4'))
        if t.get('wave') or t.get('pair'):
            t['group']='wave'
        t['label']=labels[t['group']]
        t['info']=was.get('action','')
        t['links']=[s for s in was.get('links',[]) if s in rooms]
        if n in coords:t['x'],t['y']=coords[n]
        placed=next((x for x in stage if x['room']==k and x['name']==n),None)
        if placed:
            pw,ph=placed['backgroundWidth']/100,placed['backgroundHeight']/100
            t.update(x=round((placed['x']+placed['width']/2)/pw,2),y=round((placed['y']+placed['height']/2)/ph,2),w=round(placed['width']/pw,2),h=round(placed['height']/ph,2))
        assert t.get('look') and t.get('fail') and t.get('revisit'),(k,n)
        t['use']=t.get('use') or {}
        if t.get('wave'):assert t['waveText']
        if t.get('pair'):assert t['pairText']
    room['items']=items
    action_regions(room,items)
    if room['kind']=='zoom':room['placement']=[z for z in stage if z['room']==k]
    room.pop('props',None)
    if k=='ferry':room['notes']=[]
    else:room['notes']=meta.get('notes',[])
catalog['Распоряжение для караула']=dict(room='court',targets=[])
for t in rooms['song']['items']:
    if 'Строки песни и ориентиры' in t['use']:
        t['use']['Журнал']=t['use'].pop('Строки песни и ориентиры')
rooms['camp']['items'][2]['do']='Снять Синий со стойки. В Чертеже теперь можно поставить его на любую из трёх вершин.'
rooms['zoom-06']['items'][1]['use']['Слепок второго клейма']='Здесь футляр защитит только на будущую дорогу. Если кромка воска уже смята, паз её не восстановит.'

for r in rooms.values():
    for t in r['items']:
        for name,effect in t['use'].items():
            if name in catalog:catalog[name]['targets'].append(dict(id=t['id'],room=r['id'],target=t['name'],effect=effect))
            else:raise ValueError((t['id'],name))
for n,g in catalog.items():
    if not g['targets']:assert n.startswith('Вставка') or n.endswith('Резонатор') or n=='Лента победителя',n
assert len(rooms)==46
pack=dict(rooms=rooms,goals=atlas['outcomes'],inventory=catalog,dialogs=dialogs,rules=data['rules'],hud=rects,chains=data['chains'])
pack['pairs']=read(BASE/'pairs.json')
for n,spec in read(BASE/'items.json').items():
    catalog[n].update(spec)
catalog['Распоряжение для караула'].update(inspect='Внизу стоит знак трона. Бумагу ждёт караул.',keep='Показать караулу на выходе из города.',skip='Приказ оформляется при любом решении у трона.')
catalog['Первый Синий Резонатор']['skip']='Для Ф+С годится любой Синий. Для С+С нужны оба. Без пары затвор можно подцепить вручную.'
decision_targets={'03':'ferry.02','04':'ferry.03','05':'ferry.01','07':'lev.01','08':'stores.01','09':'stores.05','11':'song.03','12':'song.03','13':'song.02','14':'gates.01','15':'gates.01','16':'camp.01','17':'zoom-05.03','18':'zoom-05.03','19':'court.04','24':'sluice.03','25':'sluice.03','26':'sluice.03','28':'war.03','29':'war.03','30':'war.02','31':'vault.01','32':'vault.01','33':'vault.02','21':'battle.04','22':'battle.01','23':'race.02'}
points={t['id']:t for room in rooms.values() for t in room['items']}
for n,g in pack['goals'].items():
    g['target']=decision_targets[n]
    c=next(c for c in dialogs[g['sid']]['choices'] if c.get('number')==n)
    g['condition']=c['when']
    g['verb']=c['label']
    assert g['target'] in points and g['target'].split('.')[0]==g['room']
    points[g['target']].setdefault('decisions',[]).append(n)
assert len(points)==185 and len(pack['goals'])==27
assert all(p['a'] in catalog and p['b'] in catalog and p['room'] in rooms for p in pack['pairs'])
assert all(t['name'] in catalog for t in points.values() if t['group']=='2.2')
save('action_map.json',pack)
def js(data):return json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')
html=(BASE/'page.in').read_text('utf-8').replace('__STYLE__',(BASE/'screen.css').read_text('utf-8')).replace('__JS__',(BASE/'desk.js').read_text('utf-8')).replace('__DATA__',js(pack)).replace('__PICTURES__',js(pictures))
(BASE/'index.html').write_bytes(html.encode())
allitems=[t for r in rooms.values() for t in r['items']]
print(len(edges),'edges', len(allitems),'points',len(pictures),'jpg',len(html.encode()),'bytes')
print(collections.Counter(t['group']for t in allitems))
print({a:sum(bool(t.get(a))for t in allitems)for a in ['pry','do','wave','pair','use','draft']})
print('uses',sum(len(t['use'])for t in allitems))
print('SHA256',hashlib.sha256(html.encode()).hexdigest())
