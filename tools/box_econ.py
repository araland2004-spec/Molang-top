#!/usr/bin/env python3
"""상자 경제 계산기: 하루 젤리가 어디서 얼마나 들어오고, 상자 몰랑이을 며칠에 모으나 (docs/밸런스-기준.md 2026-12-16 밤 4).
   python3 tools/box_econ.py   — 값은 data/economy.json·growth.json 과 같은 숫자를 아래 NOW 에 적어요(바꿔 보고 좋으면 json 에).
   판 표본 = balance_bot.gd 결과 tools/balance_runs_20261216_meet.txt"""
import os,random,statistics as st
runs={}
for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'balance_runs_20261216_meet.txt')):
    if l.startswith('RUN'):
        p=l.strip().split('|'); runs.setdefault(p[1],[]).append((int(p[2]),int(p[3]),{int(a.split(':')[0]):int(a.split(':')[1]) for a in p[5].split(',')}))
meet={1:3,2:30,3:60,4:75,5:85,6:85,7:60,8:35,9:15,10:5,11:2}; base={1:16,2:15,3:10,4:8,5:6,6:5,7:4,8:3,9:2}
RAR=[0]*8+[1]*6+[2]*7+[3]+[0,0,1,2]      # 끝 넷 = 첫눈 시즌 (data/seasons.json)
ALL=len(RAR)
QUEST=[30,20,20,20,30,50,40,60,50,100,80,100,60,150]
# profile: name, skill, endless/day, stage clears/day until 50, sessions, ads watched/day, hours away total
PROF=[('가볍게','0.30',2,1,2,1),('보통','0.60',4,2,3,3),('열심히','0.90',8,3,5,3)]
def sim(C,prof,days=60,seed=0):
    R=random.Random(seed); _,sk,ne,ns,sess,nads=prof
    dex={};lv={};own=[0]*ALL;dup=0;jelly=100;stage=0;att=0;log=[];boxes=0;full=None;q=0;daily=0;totals={}
    def farm():
        r=sum(l*(C['fb']+t*C['ft']) for t,l in lv.items()); return r*(1+.05*lv.get(8,0)+.10*lv.get(13,0))
    def add(k,v):
        nonlocal jelly; jelly+=v; day[k]=day.get(k,0)+v
    def level():
        for t,n in dex.items():
            while lv.get(t,0)<10:
                l=lv.get(t,0); need=meet.get(t,1)+base.get(t,1)*l*(l+1)//2
                if n>=need: lv[t]=l+1
                else: break
    gem=lambda n: n*max(C['gmin'],farm()*C['gh'])
    for d in range(days):
        day={}
        paid=0
        for g in range(ne):
            th,sc,m=R.choice(runs[sk])
            for t,c in m.items(): dex[t]=dex.get(t,0)+c
            if paid<C['paid']:
                paid+=1; j=C['game'](sc,th)*(1+.03*lv.get(5,0)+.05*lv.get(11,0)); add('판',j)
                if paid<=C.get('x2n',0) and nads>1: add('광고',min(C['x2cap'],j))
            level()
        th,sc,m=R.choice(runs[sk]); daily+=1
        add('오늘의판',C['dbase']+C['game'](sc,0))
        if daily%7==0: add('출석·미션',gem(30))
        for _ in range(ns):
            if stage<50:
                stage+=1; add('스테이지',(C['st'][1] if stage%5==0 else C['st'][0]) if stage<=20 else (C['st'][3] if stage%5==0 else C['st'][2]))
        att+=1; add('출석·미션',[50,60,0,80,100,0,0][(att-1)%7]*C['att']+gem([0,0,10,0,0,10,30][(att-1)%7]))
        add('출석·미션',C['mis']+gem(10))
        if d%1==0 and q<14 and d%(1 if q<6 else 3)==0: add('퀘스트',gem(QUEST[q])); q+=1
        add('섬',farm()*min(24,C['cap']*min(sess,2)*.85))
        if nads>=1: add('섬',farm()*C['cap']*.5) if nads>=3 else None
        add('무료선물',max(C['free'][0],farm()*C['free'][1]))
        for _ in range(min(nads,C['adn'])): add('광고',min(C['ad'][2],max(C['ad'][0],farm()*C['ad'][1])))
        nb=0
        while True:
            own_n=sum(1 for x in own if x); p=C['price'](own_n)
            if jelly<p or own_n>=ALL: break
            jelly-=p; boxes+=1; nb+=1; v=R.random()*100; rr=2 if v>95 else 1 if v>70 else 0
            pool=[i for i in range(ALL) if RAR[i]==rr]
            if own_n<3 or dup>=2:
                miss=[i for i in pool if not own[i]]; pool=miss or [i for i in range(ALL) if not own[i]]
            i=R.choice(pool)
            if own[i]: jelly+=p*.3; dup+=1
            else: dup=0
            own[i]+=1
        c=sum(1 for x in own if x)
        if c==ALL and full is None: full=d+1
        log.append((day,nb,c,farm(),len(lv),sum(lv.values()),jelly))
    return log,full,boxes
def show(C,n=12):
    for p in PROF:
        rs=[sim(C,p,90,s) for s in range(n)]
        print('##',p[0],'| 다 모음(일)',sorted([r[1] or 999 for r in rs])[n//2],'| 상자',st.mean(r[2] for r in rs))
        for D in (1,3,7,14,30):
            ks={}
            for r in rs:
                for k,v in r[0][D-1][0].items(): ks[k]=ks.get(k,0)+v/n
            T=sum(ks.values()); print(f"  {D:2}일 하루 {T:5.0f} | "+' '.join(f"{k} {v:.0f}({v/T*100:.0f}%)" for k,v in ks.items())+f" | 종류 {st.mean(r[0][D-1][2] for r in rs):.1f} 데려온 {st.mean(r[0][D-1][4] for r in rs):.1f} Lv합 {st.mean(r[0][D-1][5] for r in rs):.0f} 시간당 {st.mean(r[0][D-1][3] for r in rs):.0f}")
STEPS=[(0,200),(4,300),(8,500),(12,800),(16,1200)]
def price(n): return [b for a,b in STEPS if n>=a][-1]
def game(sc,th): return min(260,sc//120)+40
NOW=dict(fb=.1,ft=.05,gmin=3,gh=0,paid=8,game=game,dbase=20,st=(40,60,60,150),att=1,mis=100,cap=12,free=(30,0),ad=(100,0,100),adn=3,x2n=2,x2cap=150,price=price)
if __name__=='__main__': show(NOW,30)
