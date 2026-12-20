"""Exercise the prologue geography. Python 3.10+ and Node.js, no game assets required.

    python tools/qa/prologue_routes_r26.py

Navigation, names, pickups and reference walk labels come from the published HTML.
The HTML describes preconditions in Russian. Their executable interpretation lives in
World, separately from decision-making and from the three hand-written examples.
"""
import argparse
from collections import Counter, defaultdict, deque
import hashlib
import json
from pathlib import Path
import random
from statistics import median
import subprocess
from typing import NamedTuple

ROOT = Path(__file__).resolve().parents[2]
ATLAS = ROOT / 'docs/prologue_geography.html'
TEMPLATE = Path(__file__).with_name('prologue_report_r26.html')
EXTRACT = """
const fs=require('fs'),vm=require('vm'),[src,requests]=JSON.parse(fs.readFileSync(0,'utf8'))
function part(a,b){
 const start=src.indexOf(a),end=src.indexOf(b,start+1)
 if(start<0||end<0)throw Error('Missing atlas block: '+a)
 return src.slice(start,end)
}
const program=part('const places={','const pictures=')+
 part('const lines=[','const $=s=>')+part('const edges=[','const layers=')
const result=requests
 ? 'requests.map(([id,keys])=>stageView(id,keys))'
 : '({places,edges,phases,responses,lastCamp,aftView,quietHome,topics:lines.map(x=>x[0]),'+
   'examples:Object.fromEntries(Object.keys(variants).map(k=>[k,passage(k)]))})'
process.stdout.write(vm.runInNewContext(program+';JSON.stringify('+result+')',{requests},{timeout:3000}))
"""

ACTIONS = {
    'first':'Взять первый самодельный Ф со стола',
    'one':'Чертёж · установить первый Ф',
    'handle':'Забрать рукоять В–01',
    'pin':'Забрать клин В–03 под навесом',
    'glass':'Волна Ф · отпустить защёлку полога',
    'break':'К↷ · сорвать защёлку полога',
    'a1':'Пройти первый бой. Астарим свернул парус в грузовую сеть',
    'second':'Взять второй Ф со стойки',
    'two':'Чертёж · установить второй Ф',
    'part':'Снять В–02 с разгруженной стрелы',
    'a2':'Пройти второй бой. Астарим подвесил парус к рею',
    'turn':'Вставить рукоять и отвести тормоз',
    'rip':'К↷ · выломать стопор тормоза',
    'mount':'Перенести В–02 на привод у мачты',
    'fix':'Закрепить приёмник клином В–03',
    'third':'Получить от Астарима третий Ф',
    'three':'Чертёж · заполнить последнюю вершину',
    'a3':'Пройти третий бой. Последние источники гаснут. Астарим переносит оба тюка к койкам',
    'oath':'«Ну что, учитель, отправляемся?» Сходни сняты. Карта и клятва',
    'won':'Победить Астарима. Четыре реплики Бесцветного',
    'bundle':'Подойти к связке и забрать три Ф учителя',
    'replace':'Чертёж · заменить учебные приборы настоящими',
    'course':'Карта · выбрать Фиолетовый диск',
    'loose':'Отдать швартов',
    'fly':'5.2 · провести корабль между обломками. У берега рвётся парус',
    'stack':'Осмотреть тюки и зарисовки городов',
    'arch':'Осмотреть сети на двойной арке',
    'berths':'Осмотреть две койки и стекло у штурвала',
    'look':'Рассмотреть гнездо, ложе приёмника и паз под клин',
    'wreck':'Осмотреть тюки и остатки полога на кораллах',
    'faint':'Послать Ф в уцелевшее стекло на мели',
    'thread':'Осмотреть фиолетовые нити',
    'back':'Вернуться к кораблю с набережной',
    'check':'После пробы зайти в опустевший дом',
    'rahn':'Встретить Рахна. Остановиться до решения S1.1',
    'closed':'Полог снят, но для первого боя нужен Ф в Чертёже',
    'bow':'4.1 · поставить два Ф у носовой пары',
    'retreat':'Отступить с учебной площадки',
    'again':'Поражение в поединке. Начать бой заново',
}
FLAGS = {
    'firstShip':'На корабль до первого боя',
    'crankBack':'За рукоятью после осмотра ворота',
    'complete':'Все три детали до осмотра ворота',
    'direct':'Забрать В–02 до второго боя',
    'early':'Собрать привод до второго боя',
    'rattle':'Проба без клина · В–02 приподнимается',
    'empty':'Прокрутить пустой барабан до А–02',
    'braked':'Дать Ф/Ф при зажатом тормозе',
    'glassSkip':'К↷ вместо одиночного Ф на пологе',
    'brakeSkip':'К↷ вместо рукояти',
    'unused':'Взятая рукоять осталась в Сумке',
    'quiz':'Хотя бы одна тема опроса',
    'nets':'Увидеть сети на двойной арке',
    'after':'Вернуться в дом после пробы 4.1',
    'detour':'Вернуться к кораблю на мели',
}
BATTLES = ('a1','a2','a3')
DETAILS = ('table','boom','winch')
PARENTS = dict(table='home', boom='camp', winch='ship', a1='camp', a2='camp', a3='camp')
# States of the same physical deck, not extra locations.
def physical(node):
    return 'ship' if node in ('pair','solo') else node


class State(NamedTuple):
    at: str
    done: frozenset = frozenset()


class World:
    def atlas_data(self, requests=None):
        """The HTML and all agent journals use exactly the same scene projection."""
        args = json.dumps([self.src, requests], ensure_ascii=False).encode('utf8')
        return json.loads(subprocess.run(['node', '-e', EXTRACT], input=args,
                                         stdout=subprocess.PIPE, check=True).stdout)

    def __init__(self, src):
        self.sha = hashlib.sha256(src).hexdigest()
        self.src = src.decode('utf-8-sig')
        atlas = self.atlas_data()
        self.phases = [row[0] for row in atlas['phases']]
        self.signal = dict(atlas['responses'],space=atlas['lastCamp'],flyover=atlas['aftView'])
        self.quiet_home = atlas['quietHome']
        self.signal['test'] = '4.1 · ' + self.signal['test']
        self.signal['solo'] = '4.2 · Поставить пару у носа и свой Ф у штурвала. '+self.signal['solo']
        self.signal['cargo'] = 'Ф/Ф · '+self.signal['cargo']
        self.signal['sail'] = 'Ф/Ф · '+self.signal['sail']
        self.names = {k: v[:2] for k,v in atlas['places'].items()
                      if k not in ('pair','solo','far','bp','chart')}
        self.examples = atlas['examples']
        self.topics = {'q'+str(i): 'Опрос · '+t for i,t in enumerate(atlas['topics'])}
        self.edges = defaultdict(list)
        for a,b,direction,*_ in atlas['edges']:
            if b == 'far':  # boundary: stop at the first meeting with Rahn
                continue
            self.edges[a].append(b)
            if direction in (2,4):
                self.edges[b].append(a)
        self.items = {}
        for k,v in atlas['places'].items():
            for text in v[6].split('|'):
                if text.startswith('i '):
                    self.items[text.split()[1]] = k
        assert self.items == {'Р–01':'table','Р–02':'camp','Р–03':'ship','В–01':'table',
                              'В–02':'boom','В–03':'camp','Р–04…06':'duel'}, self.items
        assert len(self.names)==14 and len(self.topics)==5
        assert set(self.edges['camp']) == {'home','ship','boom',*BATTLES}
        assert 'с первым учебным Ф' in atlas['places']['a1'][4]
        assert 'после разгрузки' in atlas['places']['boom'][6]
        assert 'после подъёма паруса' in atlas['places']['ship'][5]

    def exits(self, s):
        """All legal edges. In the trial state the gangway remains open."""
        p,d = s
        for dest in self.edges[p]:
            if p=='duel' and 'course' not in d: continue
            if p=='solo' and 'solo' not in d: continue
            if p=='flight' and 'fly' not in d: continue
            if p in BATTLES and p not in d: continue  # retreat is an explicit action
            if p=='pair':
                if ('oath' in d) != (dest=='duel'): continue
            if dest=='pair' and 'a3' not in d: continue
            if dest in BATTLES:
                if dest in d: continue
                if dest=='a1' and not ('one' in d and d & {'glass','break'}): continue
                if dest=='a2' and 'cargo' not in d: continue
                if dest=='a3' and 'three' not in d: continue
            yield dest

    def choices(self, s):
        p,d = s
        if p in ('home','camp','ship',*DETAILS):
            for have,fit in [('first','one'),('second','two'),('third','three')]:
                if have in d and fit not in d: yield fit
        if p=='table':
            if 'first' not in d: yield 'first'
            if 'handle' not in d: yield 'handle'
        elif p=='camp':
            if 'pin' not in d: yield 'pin'
            if not d & {'break','glass'}:
                if 'one' in d: yield 'glass'
                yield 'break'
            if 'a1' in d and 'second' not in d: yield 'second'
        elif p=='boom':
            if 'cargo' in d:
                if 'part' not in d: yield 'part'
            elif {'a1','two'} <= d: yield 'cargo'
        elif p=='winch':
            if not d & {'turn','rip'}:
                if 'handle' in d: yield 'turn'
                yield 'rip'
            if 'part' in d and 'mount' not in d: yield 'mount'
            if {'mount','pin'} <= d and 'fix' not in d: yield 'fix'
            if {'fix','a2','two'} <= d and d & {'turn','rip'} and 'sail' not in d:
                yield 'sail'
        elif p=='ship':
            if 'sail' in d and 'third' not in d: yield 'third'
        elif p in BATTLES:
            if p not in d:
                yield p
                yield 'retreat'
        elif p=='pair':
            if 'test' not in d: yield 'test'
            elif 'oath' not in d: yield 'oath'
        elif p=='duel':
            if 'won' not in d: yield 'again'
            for k in ('won','bundle','replace','course'):
                if k not in d:
                    yield k
                    break
        elif p=='solo':
            if 'loose' not in d: yield 'loose'
            elif 'solo' not in d: yield 'solo'
        elif p=='flight' and 'fly' not in d:
            yield 'fly'

    def act(self, s, key):
        if key=='retreat': return State('camp',s.done)
        if key=='again': return s
        return State(s.at, s.done|{key})

    @staticmethod
    def feedback(s):
        """First visible response of the winch. A failed probe consumes no parts."""
        d = s.done
        if 'mount' not in d: return 'missing'
        if 'fix' not in d: return 'rattle'
        if not {'turn','rip'} & d: return 'braked'
        if 'a2' not in d: return 'empty'
        return 'raised' if 'sail' in d else 'sail'

    def next(self, s):
        for node in self.exits(s):
            yield '>'+node, State(node, s.done)
        for k in self.choices(s):
            yield k, self.act(s,k)

    def walk(self, s, sequence):
        for k in sequence.split():
            legal = dict(self.next(s))
            assert k in legal, (s,k,list(legal))
            s = legal[k]
        return s

def exhaustive(world):
    """Exact solvability from every reachable state, with free document actions."""
    start = State('home')
    dist, queue, prev = {start:1}, deque([start]), defaultdict(set)
    wins = set()
    while queue:
        state = queue.popleft()
        if state.at=='ferry': wins.add(state)
        for action, dst in world.next(state):
            prev[dst].add(state)
            cost = int(physical(dst.at)!=physical(state.at))
            if dist[state]+cost < dist.get(dst,10**6):
                dist[dst] = dist[state]+cost
                (queue.append if cost else queue.appendleft)(dst)
    viable, queue = set(wins), deque(wins)
    while queue:
        for p in prev[queue.popleft()]:
            if p not in viable:
                viable.add(p)
                queue.append(p)
    # Compare the atlas response against actual available operations for every
    # reachable arrangement, including the states missed by sample playthroughs.
    layouts=[s for s in dist if s.at=='winch']
    views=world.atlas_data([['winch', sorted(s.done|{'left'})] for s in layouts])
    assert {v['feedback'] for v in views}=={'missing','rattle','braked','empty','sail','raised'}
    for s,v in zip(layouts,views,strict=True):
        assert v['feedback']==world.feedback(s)
        assert (v['feedback']=='sail') == ('sail' in world.choices(s))
        assert ('В–02 в Сумке' in v['mechanism']) == ('part' in s.done and 'mount' not in s.done)
        assert ('В–03 в Сумке' in v['mechanism']) == ('pin' in s.done and 'fix' not in s.done)
        assert ('Рукоять на столе' in v['home']) == ('handle' not in s.done)
    assert wins and set(world.names)=={physical(s.at) for s in dist}
    common = frozenset.intersection(*(s.done for s in wins))
    assert set('first one a1 second two cargo part pin mount fix a2 sail third three '
               'a3 test oath won bundle replace course loose solo fly'.split()) == common
    minima = {}
    for state in wins:
        key = ('К↷' if 'break' in state.done else 'Ф')+' / '+('К↷' if 'rip' in state.done else 'В–01')
        minima[key] = min(minima.get(key,10**6), dist[state])
    assert len(minima)==4
    # At the *same* first sight of the winch, how many future screen entries
    # would a lever save? Solve backwards twice, forbidding one brake action.
    def remaining(forbid):
        costs = dict.fromkeys(wins,0)
        queue = deque(wins)
        while queue:
            state = queue.popleft()
            for p in prev[state]:
                if forbid in state.done - p.done:
                    continue
                cost = int(physical(p.at)!=physical(state.at))
                if costs[state]+cost < costs.get(p,10**6):
                    costs[p] = costs[state]+cost
                    (queue.append if cost else queue.appendleft)(p)
        return costs
    manual, lever = remaining('rip'), remaining('turn')
    saving = {s: manual[s]-lever[s] for s in dist
              if s.at=='winch' and not {'turn','rip'} & s.done and 'sail' not in s.done}
    assert min(saving.values())>=0
    return dict(states=len(dist), dead=len(dist)-len(viable), min=min(minima.values()), drives=len(layouts),
                minima=dict(sorted(minima.items())), endings=len(wins)), saving


def reference(world, style):
    """Replay the author's rows as an independent control, restoring implicit exits."""
    s = State('home')
    path, inserts = ['home'], []
    rows = world.examples[style]
    assert [r['view']['phase'] for r in rows if 'change' in r['tag']]==world.phases
    checkpoints = {8:['hit','a1'],11:['flash','cargo'],31:['space'],32:['teacher','test']}
    if style=='early': checkpoints[14]=['turn','mount','rattle','fix','empty']
    for row in rows:
        dest = row['id']
        if dest not in ('bp','chart',s.at):
            if dest not in world.exits(s):
                mid = PARENTS.get(s.at,'ship' if dest=='pair' else None)
                assert mid is not None,(style,row,s)
                s = world.walk(s,'>'+mid)
                inserts.append(mid)
                path.append(mid)
            s = world.walk(s,'>'+dest)
            if path[-1]!=physical(dest): path.append(physical(dest))
        if row['n'] in checkpoints: assert row['ops']==checkpoints[row['n']]
        for op in row['ops']:
            if op in ('rattle','empty','braked'):
                assert s.at=='winch' and world.feedback(s)==op
            elif op=='hit': assert s.at=='a1' and 'one' in s.done
            elif op=='flash': assert s.at=='boom' and 'two' in s.done
            elif op=='teacher': assert s.at=='pair' and 'test' not in s.done
            elif op=='space': assert s.at=='camp' and 'a3' in s.done
            else: s=world.walk(s,op)
        assert s.done <= set(row['keys'])
        if s.at=='winch': assert row['view']['feedback']==world.feedback(s)
    assert s.at=='ferry'
    return len(rows),len(path),inserts


def check(world):
    walk = lambda s,code: world.walk(s,code)
    start = State('home')
    ship = walk(start,'>camp >ship')
    assert 'pair' not in world.exits(ship)
    c = walk(start,'>camp break')
    assert 'a1' not in world.exits(c)
    c = walk(c,'>home >table first handle one >home >camp pin')
    assert 'a1' in world.exits(c)
    assert walk(c,'>a1 retreat')==c
    c = walk(c,'>a1 a1 >camp second two >boom')
    assert 'part' not in world.choices(c)
    c = walk(c,'cargo part >camp >ship >winch turn mount fix')
    assert 'sail' not in world.choices(c)
    c = walk(c,'>ship >camp')
    assert walk(c,'>a2 retreat')==c
    c = walk(c,'>a2 a2 >camp >ship >winch sail >ship third >camp')
    assert 'a3' not in world.exits(c)
    c = walk(c,'three')
    assert walk(c,'>a3 retreat')==c
    c = walk(c,'>a3 a3 >camp >ship >pair')
    assert 'oath' not in world.choices(c)
    c = walk(c,'test')
    assert walk(c,'>ship >camp >home >table >home >camp >ship >pair')==c
    c = walk(c,'oath')
    assert set(world.exits(c))=={'duel'}
    c = walk(c,'>duel')
    assert walk(c,'again')==c and not list(world.exits(c))
    c = walk(c,'won bundle replace course >solo')
    assert not list(world.exits(c))
    c = walk(c,'loose')
    assert not list(world.exits(c))
    c = walk(c,'solo >flight fly >crash >bank')
    assert walk(c,'>crash >bank')==c
    assert walk(c,'>ferry').at=='ferry'
    assert not list(world.next(walk(c,'>ferry')))
    tests = [
        'Открытая защёлка без Р–01 в Чертёже не даёт войти в первый бой. Вернуться домой за прибором можно.',
        'Забрать В–02 до переноса груза нельзя. Ранняя сборка сохраняется, подъём паруса требует победы в А–02.',
        'Проверены отступления со всех трёх занятий, повтор поединка и возвращение с набережной к кораблю.',
        'После 4.1 можно дойти до домашнего стола и вернуться без повторного пуска. Сходни убирает только последняя реплика.',
        'Для 4.2 нужны подбор связки, замена тройки, выбор курса, снятие швартова и полный залп.',
    ]
    for key,name in [('normal','Типичный'),('early','Сбор заранее'),('lever','Ковырялка')]:
        n,v,via = reference(world,key)
        tests.append(f'{name} · {n} шагов журнала, {v} фактических входов. Восстановлены промежуточные переходы через '+', '.join(world.names[k][0] for k in via)+'.')
    return tests


class Style(NamedTuple):
    name: str
    desc: str
    take: float       # take loose parts before seeing their sockets
    look: float       # optional details and checking the empty home
    chat: float       # willingness to start and continue the oral quiz
    pry: float        # try K before ordinary method
    curiosity: float  # follow a new exit ahead of a familiar task
    rush: bool = False
    training: bool = False


STYLES = [
    Style('Путник','В первую очередь занимается текущей задачей. За деталями чаще возвращается.',.18,.20,.40,.10,.18),
    Style('Свидетель','Рассматривает дом и палубу, часто просит об опросе и возвращается после пробы.',.30,.88,.92,.04,.45),
    Style('Механик','Собирает детали заранее. Предпочитает исправный привод и пробует ранний пуск.',.98,.28,.55,.02,.30),
    Style('Исследователь','Старается сначала увидеть соседние экраны. Заглядывает обратно к кораблю на мели.',.64,.79,.65,.20,.92),
    Style('Сразу на борт','Сначала идёт по мосткам и сходням до мачты. Потом ищет знакомые детали.',.22,.25,.08,.15,.42,True),
    Style('С ломом','На обоих механических препятствиях первым делом пробует Ковырялку.',.22,.18,.10,1.,.20),
    Style('Боец','Идёт на настил, как только открыт следующий бой. Корабль оставляет на потом.',.50,.18,.12,.25,.12,training=True),
]


class Agent:
    """A local policy. Perceived exits are expanded on arrival, never from the log.

    Travel uses only the routes seen so far. A candidate action at a remote location
    is a remembered affordance, not a query to World.choices on an unseen room.
    """
    def __init__(self, world, style, seed):
        self.w, self.style, self.seed = world, style, seed
        self.rng = rng = random.Random(seed)
        self.state = State('home')
        self.log = [['home', [], 0]]
        self.history = Counter(home=1)
        self.winch = None
        self.known = defaultdict(list)
        self.flags = set()
        self.travel = []
        self.wait = 0
        self.seen_actions = set()
        samples = [rng.random() for _ in world.topics]
        self.quizzes = [q for q,r in zip(world.topics,samples)
                        if samples[0]<style.chat and r<style.chat]
        self.personal = {k for k in ['stack','arch','berths','wreck','thread','faint']
                         if rng.random()<style.look}
        self.early = {k for k in ['handle','pin','part'] if rng.random() < style.take}
        self.early_glass = rng.random() < style.pry
        self.early_brake = rng.random() < style.pry
        self.recheck = rng.random() < style.look**2
        self.revisit = rng.random() < style.curiosity*style.look
        self.try_wave = rng.random() < .65
        # An optional probe between inserting the receiver and securing it.
        # Independent random stream preserves the existing movement comparison.
        self.try_mount = random.Random(5000+seed).random() < style.curiosity
        self.try_drum = rng.random() < (.9 if style.name=='Механик' else .55)
        self.try_two = rng.random() < .4
        self.progress = 0
        self.searched = set()

    def note(self, key, useful=True):
        self.log[-1][1].append(key)
        self.seen_actions.add(key)
        if key in ('empty','braked','rattle'):
            self.flags.add(key)
        if useful and self.log[-1][2]:
            self.log[-1][2] = 1

    def go(self, dest):
        s = self.state
        assert dest in self.w.exits(s),(s,dest)
        self.state = State(dest,s.done)
        loc = physical(dest)
        if physical(s.at)!=loc:
            if loc=='ship' and 'a1' not in s.done: self.flags.add('firstShip')
            # Leaving a zoom/arena for its parent, or using a hub in transit,
            # does not count as a search. Returning empty to a zoom does.
            reason = 0 if not self.history[loc] else (
                2 if PARENTS.get(s.at)==loc or self.travel else 3)
            self.log.append([loc, [], reason])
            self.history[loc]+=1
        self.wait+=1

    def use(self, key):
        s = self.state
        assert key in self.w.choices(s),(s,key)
        if key=='handle' and 'look' in self.seen_actions:
            self.flags.add('crankBack')
        if key=='part' and 'a2' not in s.done: self.flags.add('direct')
        if key=='fix' and 'a2' not in s.done and {'turn','rip'} & s.done:
            self.flags.add('early')
        if key in ('turn','rip') and 'fix' in s.done and 'a2' not in s.done:
            self.flags.add('early')
        if key=='break': self.flags.add('glassSkip')
        if key=='rip':
            self.flags.add('brakeSkip')
            if 'handle' in s.done: self.flags.add('unused')
        if key=='a1':
            self.note('hit')
        elif key=='test':
            self.note('teacher')
            self.note('bow')
        elif key=='fly':
            self.note('flyover')
        self.note(key)
        self.state = self.w.act(s,key)
        self.progress+=1
        self.wait=0

    def observe(self):
        p,d = self.state
        if p=='camp' and 'a3' in d and 'space' not in self.seen_actions:
            self.note('space')
        for n in self.w.exits(self.state):
            if n not in self.known[p]: self.known[p].append(n)
        optional = {'home':['stack'],'camp':['arch'],'ship':['berths'],
                    'crash':['wreck','faint'],'bank':['thread']}
        for k in optional.get(p,[]):
            if k in self.personal and k not in self.seen_actions:
                self.note(k)
                if k=='arch': self.flags.add('nets')
        if p=='winch' and 'look' not in self.seen_actions:
            self.winch = self.state
            if {'handle','part','pin'}<=d: self.flags.add('complete')
            self.note('look')
        if p=='home' and 'test' in d and 'check' not in self.seen_actions:
            self.note('check')
            self.flags.add('after')
        if p=='crash' and self.history[p]>1 and 'back' not in self.seen_actions:
            self.note('back')
            self.flags.add('detour')
        if p=='camp' and 'break' in d and 'one' not in d and 'closed' not in self.seen_actions:
            self.note('closed',False)
        if p=='boom' and 'one' in d and 'cargo' not in d and self.try_wave:
            self.note('flash',False)
            self.try_wave=False
        if p=='winch':
            reaction=self.w.feedback(self.state)
            if self.try_mount and reaction=='rattle':
                self.note(reaction,False)
                self.try_mount=False
            if self.try_drum and reaction in ('braked','empty'):
                self.note(reaction,False)
                self.try_drum=False
        if p=='solo' and 'loose' in d and self.try_two:
            self.note('dark',False)
            self.try_two=False
        mentor = ('home' if not self.history['camp'] else
                  'camp' if 'second' not in d else 'ship')
        if self.quizzes and p==mentor and 'oath' not in d:
            if not self.style.rush or 'look' in self.seen_actions:
                self.note(self.quizzes.pop(0))
                self.flags.add('quiz')

    def routes(self):
        """First hop and path to each discovered room, excluding stale one-way exits."""
        p,d = self.state
        paths={p:[]}
        q=deque([p])
        while q:
            k=q.popleft()
            if k in (*BATTLES,'duel','solo','flight','ferry') and k!=p: continue
            for n in self.known[k]:
                if n in paths or n in d and n in BATTLES: continue
                if k==p and n not in self.w.exits(self.state): continue
                paths[n]=paths[k]+[n]
                q.append(n)
        return paths

    def decide(self):
        """Rank local options, open tasks the agent remembers, and unexplored exits."""
        p,d = self.state
        st = self.style
        legal = list(self.w.choices(self.state))
        exits = list(self.w.exits(self.state))
        if p in (*BATTLES,'duel','solo','flight'):
            return next((k for k in legal if k not in ('retreat','again')),None) or '>'+exits[0]
        if self.travel:
            return '>'+self.travel.pop(0)
        if st.rush and 'look' not in self.seen_actions:
            return '>'+{'home':'camp','camp':'ship','ship':'winch'}[p]
        if st.training:
            if p=='camp':
                for arena in BATTLES:
                    if arena in exits: return '>'+arena
            if p=='boom' and 'cargo' in d and 'a2' not in d:
                if 'part' in legal and 'part' in self.early: return 'part'
                return '>camp'
        if p=='pair' and 'test' in d and 'oath' not in d and self.recheck and 'check' not in self.seen_actions:
            return '>ship'
        if p=='bank' and self.revisit and 'back' not in self.seen_actions:
            return '>crash'
        if p=='bank': return '>ferry'
        if p=='crash': return '>bank'
        if 'oath' in d: return '>duel'
        if p=='pair': return legal[0]
        candidates=[]
        def add(score, key):
            candidates.append((score+self.rng.uniform(-12,12), key))
        recognized = 'look' in self.seen_actions
        # Delayed pickups are reconsidered once the corresponding slot has been seen.
        for key in legal:
            if key in ('one','two','three','first','second','third'):
                add(150,key)
            elif key in ('handle','pin','part'):
                if key=='handle' and 'rip' in d: continue
                if recognized or key in self.early:
                    add(115 if recognized else 105,key)
            elif key=='rip':
                if self.early_brake: add(155,key)
            elif key=='turn':
                if not self.early_brake: add(110,key)
            elif key=='break':
                if self.early_glass: add(135,key)
            elif key=='glass':
                if not self.early_glass: add(90,key)
            elif key in ('mount','fix','sail','cargo'): add(108,key)
        paths=self.routes()
        def intend(loc,score):
            if loc==p or loc not in paths: return
            add(score-4*len(paths[loc]),'@'+loc)
        # Only pursue exits that were revealed, even if the ideal solution is elsewhere.
        for n in paths:
            if n in BATTLES and n not in d: intend(n,98)
            elif n=='pair' and 'a3' in d: intend(n,130)
            elif not self.history[n]:
                score = (88 if n=='table' else 52)+55*st.curiosity
                if n=='boom' and 'two' in d: score=114
                if n=='winch' and 'cargo' in d: score=115
                intend(n,score)
        if 'test' in d and self.recheck and 'check' not in self.seen_actions:
            intend('home',190)
        if 'first' not in d: intend('table',94)
        if 'one' in d and not {'glass','break'}&d: intend('camp',92)
        if 'two' in d and 'cargo' not in d: intend('boom',107)
        if recognized:
            if not {'handle','turn','rip'}&d and not self.early_brake: intend('table',90)
            if 'pin' not in d: intend('camp',88)
            if 'cargo' in d and 'part' not in d: intend('boom',102)
            if (('handle' in d and not {'turn','rip'}&d)
                or ('part' in d and 'mount' not in d)
                or ({'mount','pin'}<=d and 'fix' not in d)
                or ({'fix','a2'}<=d and 'sail' not in d)):
                intend('winch',93)
        if 'three' in d and 'a3' not in d: intend('camp',104)
        if 'a3' in d: intend('ship',100)
        # A rare, unproductive recheck of a nearby object, at most once per progress state.
        for n in exits:
            if (n in DETAILS and self.history[n] and (self.progress,n) not in self.searched
                    and self.rng.random()<.075*st.curiosity):
                self.searched.add((self.progress,n))
                intend(n,130)
        if not candidates:
            # No route oracle. The least recently checked neighbouring screen gets a visit.
            if not exits: return None
            return '>'+min(exits,key=lambda n:self.history[physical(n)]+self.rng.random())
        _,what=max(candidates)
        if what.startswith('@'):
            self.travel=paths[what[1:]][:]
            return '>'+self.travel.pop(0)
        return what

    def run(self):
        reason=''
        for _ in range(240):
            if self.state.at=='ferry':
                self.note('rahn')
                break
            self.observe()
            if self.wait>=30:
                reason='30 переходов подряд без продвижения'
                break
            action=self.decide()
            if not action:
                reason='Нет доступного намерения'
                break
            if action.startswith('>'): self.go(action[1:])
            else: self.use(action)
        else:
            reason='Исчерпан запас решений'
        for i,(room,ops,status) in enumerate(self.log):
            if status==3 and not ops and 0<i<len(self.log)-1:
                if room in ('camp','ship','home','bank') and self.log[i-1][0]!=self.log[i+1][0]:
                    self.log[i][2]=2
        return dict(seed=self.seed,ok=self.state.at=='ferry',reason=reason,
                    log=self.log,flags=sorted(self.flags))


def attach_views(world, report):
    """Use the same presentation as the atlas, after all decisions are made.
    Deduplicate the resulting snapshots across routes and repeated visits.
    """
    changes = set('first handle pin glass break a1 second cargo part a2 turn rip mount '
                  'fix sail a3 test oath won solo fly'.split())
    queries = {}
    for profile in report['profiles']:
        for run in profile['runs']:
            flags = set()
            run['view'] = []
            for room, ops, _ in run['log']:
                if room=='camp': flags.add('left')
                for op in ops:
                    if op in ('empty','braked','rattle','sail'):
                        assert room=='winch' and world.feedback(State(room,flags))==op
                    if op in changes: flags.add(op)
                key = (room,tuple(sorted(flags)))
                run['view'].append(queries.setdefault(key,len(queries)))
    views=world.atlas_data(list(queries))
    for profile in report['profiles']:
        for run in profile['runs']:
            if not run['ok']: continue
            observed=[]
            for index,(room,ops,_) in zip(run['view'],run['log'],strict=True):
                v=views[index]
                if not observed or v['phase']!=observed[-1]:
                    observed.append(v['phase'])
                if 'space' in ops: assert v['phase']=='V' and room=='camp'
                if room=='flight': assert v['departed'] and v['phase']=='V'
                if 'check' in ops: assert room=='home' and v['phase']=='V' and v['local']==world.quiet_home
            assert observed==world.phases
    report['views']=views


def simulate(w, seeds):
    data, savings = exhaustive(w)
    data.update(sha=w.sha, rooms=w.names, actions={**ACTIONS,**w.topics,**w.signal}, tests=check(w),
                flags={**FLAGS, **{f'save{k}':f'Выгода К↷ у тормоза · {k} вх.'
                                  for k in sorted(set(savings.values()))}}, profiles=[])
    for st in STYLES:
        runs = []
        for seed in range(seeds):
            agent=Agent(w,st,seed)
            result=agent.run()
            if agent.winch is not None:
                result['flags'].append('save'+str(savings[agent.winch]))
            log=result['log']
            actions=[a for _,ops,_ in log for a in ops]
            assert all(a in data['actions'] for a in actions)
            if result['ok']:
                assert len(log)>=data['min']
                assert {x[0] for x in log}==set(w.names)
                assert all(actions.count(k)==1 for k in (
                    'first','one','a1','second','two','cargo','part','pin','mount',
                    'fix','a2','sail','third','three','a3','test','oath','won',
                    'bundle','replace','course','loose','solo','fly','rahn'))
                assert ('break' in actions) != ('glass' in actions)
                assert ('rip' in actions) != ('turn' in actions)
                assert ('handle' in actions) == ('turn' in actions or 'unused' in result['flags'])
                assert all(actions.count(k)==1 for k in ('hit','space','teacher','bow','flyover'))
                required='hit a1 cargo a2 sail a3 space teacher bow test oath won solo flyover fly'.split()
                assert [k for k in actions if k in required] == required
            runs.append(result)
        data['profiles'].append(dict(name=st.name,desc=st.desc,runs=runs,params=list(st[2:])))
    attach_views(w,data)
    data['tests'].extend([
        f"Проверены все состояния КП–03 ({data['drives']}). Ответ на пробу зависит от крепления, тормоза и подвески паруса.",
        'Во всех завершённых прогонах совпадают пять последовательных фаз. Мишень отвечает на попадание и после К↷. Проба начинается с одиночной волны Астарима. Возвращение на корабль её не повторяет.',
        'Вылет показывает опустевшую стоянку. Состояние дома и снятых деталей не сбрасывается при переходах.',
    ])
    data['notes']=[
        'Граф даёт переходы, имена, предметы и три контрольных журнала. Условия из описаний перенесены в правила Python. Ранее написанные журналы не подсказывают агенту путь.',
        'Профиль меняет склонность к раннему подбору, осмотрам, опросу, Ковырялке и новым выходам. Агент видит местные возможности, запоминает их и ходит по открытым связям. При 30 переходах без продвижения прогон останавливается.',
        'Один вход учитывается при смене экрана. Дом в начале и причал с Рахном в конце включены. Листы, реплики и смена состояния палубы отдельного входа не дают. Каждый бой и каждый крупный план учитываются отдельно.',
        'Возврат по делу содержит новое действие, наблюдение или разговор. Выход из крупного плана и пересечение хаба без действий считаются транзитом. Пустая повторная проверка или неудачная проба без дальнейшего результата отмечены отдельно.',
        'Перебор учитывает положение и действия, от которых зависит доступ. Осмотры, опрос, пустые пробы и осведомлённость агента в число состояний не входят. Минимум рассчитан по всем разрешённым переходам, включая возвраты.',
        'Выгода К↷ — разница двух кратчайших продолжений из одной позиции при первом осмотре КП–03. В одном обязателен поворот рукояти, в другом взлом тормоза. Эти значения не зависят от последующих блужданий.',
        'Каждый бой в основных сериях завершается победой за один вход. Агент умеет решать доступные задачи. Ранние пробы привода и повтор носовой пары заданы как проверки реакции механизма. Доли относятся к этой выборке. Оценить поведение реальных игроков, точность, время и видимость предметов можно только в игре.',
    ]
    return data


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--seeds', type=int, default=256)
    cli.add_argument('--out', type=Path, default=ROOT/'build/prologue-agents')
    args=cli.parse_args()
    if args.seeds<1: cli.error('Укажите хотя бы один прогон на профиль')
    data=simulate(World(ATLAS.read_bytes()),args.seeds)
    print('Состояния',data['states'],'без выхода',data['dead'],'минимумы',data['minima'])
    for p in data['profiles']:
        runs=p['runs']
        lengths=sorted(len(r['log']) for r in runs if r['ok'])
        print(p['name'],len(lengths),'/',len(runs), 'медиана',median(lengths) if lengths else None,
              Counter(f for r in runs for f in r['flags']))
    args.out.mkdir(exist_ok=True,parents=True)
    raw=json.dumps(data,ensure_ascii=False,separators=(',',':')).replace('</','<\\/')
    template=TEMPLATE.read_text(encoding='utf8')
    assert template.count('__REPORT__')==1
    (args.out/'runs.json').write_text(raw,encoding='utf8')
    (args.out/'report.html').write_bytes(template.replace('__REPORT__',raw).encode('utf8'))
    print(args.out/'report.html')
    if data['dead'] or any(not r['ok'] for p in data['profiles'] for r in p['runs']):
        raise SystemExit('Есть незавершённые состояния или прогоны, см. отчёт.')


if __name__=='__main__':
    main()
