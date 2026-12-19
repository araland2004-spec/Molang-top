#!/usr/bin/env python3
"""키우기 경제 계산기 (스위치 features.json growth_econ · docs/밸런스-기준.md 2026-12-17 저녁).
젤리 = 키우는 데만(친구 레벨 · 섬 살리기 · 새 섬 · 연구 · 상자 조금 더), 상자 = 하루 선물. 값은 data/*.json 을 그대로 읽어요.
   python3 tools/growth_econ.py [씨앗 수]
판 표본 = balance_bot.gd 결과 tools/balance_runs_20261220_lift.txt(섬 0·10·20단계 10판씩, 원이 올라가 길어진 판 · 하루 첫 판은 아이템 5종) · 오늘의 판 점수는 balance_runs_20261220.txt
   ★ 식을 옮겨 적은 계산기라 게임과 다를 수 있어요 → 진짜 저장 코드로 사는 tools/econ_play.gd 와 맞춰 봐요(12-20 04시엔 첫 주 하루 젤리가 이쪽이 10~25% 적게 나왔어요)
   별빛 인사(growth.memory_price · memory_steps)는 다른 젤리 쓸 곳이 다 끝난 뒤에 사는 것으로 셈 · STAR=3000,6000,12000 이면 그 값으로 · STAR=0 이면 빼고
   LIFT=0 이면 예전처럼 섬 0단계 판만 · ECON=<파일> 이면 다른 economy.json 으로"""
import os,sys,json,random,statistics as st
H=os.path.dirname(os.path.abspath(__file__)); J=lambda n: json.load(open(os.path.join(H,'..','data',n)))
E=json.load(open(os.environ['ECON'])) if 'ECON' in os.environ else J('economy.json'); G=J('growth.json'); RV=J('revive.json')['steps']; V=E['growth']; RK=float(os.environ.get('RK') or V['pick_rv'])
STAR=[int(x) for x in os.environ['STAR'].split(',')] if 'STAR' in os.environ else [V.get('memory_price',0)]+V.get('memory_steps',[])
STAR=[x for x in STAR if x>0]
runs={}; key=''      # 열쇠 = 실력 + ('' 섬 0단계 · '/10' · '/20' · '/20i' 아이템 5종)
for l in open(os.path.join(H,'balance_runs_20261220_lift.txt')):
    if l.startswith('SET'):
        p=l.strip().split('|'); key='' if p[2]=='0' else '/'+p[2]+('' if p[3]=='-' else 'i')
    if l.startswith('RUN'):
        p=l.strip().split('|')
        if key and os.environ.get('LIFT')=='0': continue
        p[1]+=key; runs.setdefault(p[1],[]).append((int(p[2]),int(p[3]),{int(a.split(':')[0]):int(a.split(':')[1]) for a in p[5].split(',')}))
DAY=[int(l.split('score ')[1]) for l in open(os.path.join(H,'balance_runs_20261220.txt')) if l.startswith('DAY')]
meet={int(k):v for k,v in G['meet'].items()}
RAR=[0]*8+[1]*6+[2]*7+[3]+[0,0,1,2]; SEASON=set(range(22,26)); ALL=len(RAR)
QUEST=[30,20,20,20,30,50,40,60,50,100,80,100,60,150]
ISLE={1:'f',4:'f',11:'f',12:'f',14:'f',2:'m',3:'m',5:'m',10:'m'}
# 이름 · 실력 · 하루 무한 판 · 하루 스테이지 · 들어오는 횟수 · 젤리 광고 · 상자 광고
PROF=[('가볍게','0.30',2,1,2,1,1),('보통','0.60',4,2,3,3,1),('열심히','0.90',8,3,5,3,1)]
def deck(sk,rv,first):
    for k in (['/20i'] if first and rv>=17 else [])+(['/20'] if rv>=15 else ['/10'] if rv>=5 else []):
        if sk+k in runs: return runs[sk+k]
    return runs[sk]
def cost(c0,lv): return max(5,int(round(c0*V['lv_grow']**(lv-1)/5.0))*5)
def ms(lv): return (2 if lv>=5 else 1)*(2 if lv>=10 else 1)
def sim(prof,how,days=200,seed=0):
    R=random.Random(seed); _,sk,ne,ns,sess,nad,bad=prof
    n={};lv={};own=[0]*ALL;blv={};dup=0;jelly=0.0;rv=0;isles=0;res={'cap':0,'item':0};stage=0;stock=0;hi=0;M={};log=[];q=0;ups=0
    def rate():      # 하루 젤리
        r=sum(l*ms(l)*(V['num_base']+V['num_tier']*t) for t,l in lv.items())
        r+=sum(l*ms(l)*V['box_gain'][min(RAR[i],2)]*(1+V['family_pct']/100*min(V['family_max'],own[i]-1)) for i,l in blv.items())
        return r*(1+(V['revive_pct']*rv+V['isle_pct']*isles+5*lv.get(8,0))/100)+(24*(V.get('nest_hour',0)+V.get('nest_friend',0)*(len(lv)+len(blv))) if r>0 else 0)      # 둥지: 친구가 하나라도 있으면 시간당 nest_hour (save.gd farm_rate_f)
    def draw():
        nonlocal dup,stock
        rr=0;x=R.random()*100
        if x>95: rr=2
        elif x>70: rr=1
        have=sum(1 for o in own if o); room=[i for i in range(ALL) if own[i]<=V['family_max']]
        pool=[i for i in room if RAR[i]==rr] or room
        if not pool: return
        if have<ALL and (have<E['box']['first_new'] or dup>=[b for a,b in E['box_gift']['pity'] if have>=a][-1]):
            miss=[i for i in range(ALL) if not own[i]]; pool=[i for i in miss if RAR[i]==rr] or miss
        pool=pool+[i for i in pool if i in SEASON]*2
        i=R.choice(pool); own[i]+=1
        if own[i]==1: blv[i]=1;dup=0
        else: dup+=1
    for d in range(1,days+1):
        paid=0;inc={}
        def add(k,v):
            nonlocal jelly
            jelly+=v;inc[k]=inc.get(k,0)+v
        jb=1+(3*lv.get(5,0)+5*lv.get(11,0))/100
        for g in range(ne):
            th,sc,m=R.choice(deck(sk,rv,g==0))
            for t,c in m.items(): n[t]=n.get(t,0)+c
            if paid<E['endless']['paid_per_day']:
                paid+=1;v=(min(260,sc//E['endless']['flat_div'])+40)*jb;add('판',v)
                if paid<=E['ad_x2']['per_day'] and nad>1: add('광고',min(E['ad_x2']['max'],v))
        sc=R.choice(DAY);add('오늘의판',E['daily']['base']+min(E['endless']['flat_cap'],sc//E['endless']['flat_div']))
        for _ in range(6 if d==1 else ns):      # 첫날은 처음 안내로 6단계까지
            if stage<50: stage+=1;add('판',(60 if stage%5==0 else 40) if stage<=20 else (150 if stage%5==0 else 60))
        add('미션',[50,60,30,80,100,30,90][(d-1)%7]+130);add('선물',30);add('광고',min(nad,E['ad_reward']['per_day'])*E['ad_reward']['min'])
        if q<14 and d%(1 if q<6 else 3)==0: add('미션',QUEST[q]*3);q+=1
        cap=(G['farm_cap_h']+res['cap'])/24; add('섬',rate()*min(1,cap*min(sess,2)*.85))
        stock+=E['box_gift']['play']+E['box_gift']['mission']+bad*E['box_gift']['ad']+(E['box_gift']['quest_stage5'] if d==2 else 0)
        while stock>0: stock-=1;draw()
        for t in n:
            if t not in lv and n[t]>=meet.get(t,1): lv[t]=1
        bought=0;u=0
        while True:
            o=[]
            for t,l in lv.items():
                if l<10: o.append((cost(V['num_cost'][min(t,len(V['num_cost'])-1)],l),1,'lv',t))
            for i,l in blv.items():
                if l<10: o.append((cost(V['box_cost'][min(RAR[i],2)],l),1,'blv',i))
            if rv<len(RV): o.append((RV[rv]['cost'],{'살리기 먼저':50,'레벨 먼저':.02}.get(how,4),'rv',0))
            if isles<len(V['isle_cost']) and max(lv.values(),default=0)>=5: o.append((V['isle_cost'][isles],{'살리기 먼저':4,'레벨 먼저':.02}.get(how,8),'isle',0))
            if len(lv)>=5:
                for r in E['research']['list']:
                    if res[r['id']]<r['max']: o.append((round(r['cost']*r['grow']**res[r['id']],-1),{'레벨 먼저':.02}.get(how,1.5),'res',r['id']))
            have=sum(1 for x in own if x)
            if bought<E['box_gift']['buy_per_day'] and any(x<=V['family_max'] for x in own):
                o.append(([b for a,b in E['box']['steps'] if have>=a][-1],{'레벨 먼저':.02}.get(how,3),'box',0))
            if STAR and rv>=len(RV) and hi<len(STAR)*(len(lv)+len(blv)): o.append((STAR[hi//(len(lv)+len(blv))],1e-6,'star',0))      # 꾸미기라 늘 맨 나중. 싼 단계부터 모두에게
            if not o: break
            c,w,k,x=min(o,key=lambda a:a[0]/a[1])
            if jelly<c: break
            if how in('추천대로','추천+섬') and k in('lv','blv'):      # 게임의 「키우기 추천」(grow_pick.gd): 살 수 있는 친구 중 젤리를 가장 빨리 돌려주는 아이
                def back(a):
                    l=lv[a[3]] if a[2]=='lv' else blv[a[3]]
                    g=(V['num_base']+V['num_tier']*a[3]) if a[2]=='lv' else V['box_gain'][min(RAR[a[3]],2)]*(1+V['family_pct']/100*min(V['family_max'],own[a[3]]-1))
                    return a[0]/(g*((l+1)*ms(l+1)-l*ms(l)))
                c,w,k,x=min((a for a in o if a[2] in('lv','blv') and a[0]<=jelly),key=back)
                if how=='추천+섬' and rv<len(RV) and RV[rv]['cost']<=min(jelly,RK*c): c,k,x=RV[rv]['cost'],'rv',0      # 다음 섬 살리기 단계가 그 친구 값의 몇 배 안이면 섬부터
            jelly-=c
            if k=='lv': lv[x]+=1;u+=1
            elif k=='blv': blv[x]+=1;u+=1
            elif k=='rv': rv+=1
            elif k=='star': hi+=1
            elif k=='isle': isles+=1;M['섬%d'%isles]=d
            elif k=='res': res[x]+=1
            else: bought+=1;draw()
        have=sum(1 for x in own if x)
        for p,nm in((.5,'50%'),(.75,'75%'),(1,'전부')):
            if have>=p*ALL: M.setdefault('상자친구 '+nm,d)
        if rv>=10: M.setdefault('살리기10',d)
        if rv>=len(RV): M.setdefault('살리기 끝',d)
        if have==ALL and all(l>=10 for l in blv.values()) and all(l>=10 for l in lv.values()): M.setdefault('레벨 끝',d)
        if all(x>V['family_max'] for x in own): M.setdefault('가족 끝',d)
        if all(res[r['id']]>=r['max'] for r in E['research']['list']): M.setdefault('연구 끝',d)
        if STAR:
            for i,nm in enumerate(('별빛','무지개','은하수')):
                if i<len(STAR) and hi>=(i+1)*(len(lv)+len(blv)) and rv>=len(RV): M.setdefault(nm+' 다',d)
        T=sum(inc.values());log.append((T,inc.get('섬',0)/T,inc.get('광고',0)/T,u,have,len(lv),jelly,sum(own)))
        if all(k in M for k in('레벨 끝','가족 끝','살리기 끝','연구 끝')) and isles>=3: M.setdefault('모두 끝',d)
    return M,log
if __name__=='__main__':
    N=int(sys.argv[1]) if len(sys.argv)>1 else 20
    for how in('고루','추천대로','추천+섬','살리기 먼저','레벨 먼저'):
        for p in PROF:
            if how not in('고루','추천대로','추천+섬') and p[0]!='보통': continue
            rs=[sim(p,how,seed=s) for s in range(N)]
            ks=['섬1','섬2','섬3','상자친구 50%','상자친구 75%','상자친구 전부','살리기10','살리기 끝','연구 끝','레벨 끝','가족 끝','모두 끝','별빛 다','무지개 다','은하수 다']
            print('##',how,p[0],'|',' · '.join('%s %s일'%(k,int(st.median([r[0].get(k,999) for r in rs]))) for k in ks))
            if how in('고루','추천대로','추천+섬'):
                for D in(1,3,7,14,30,60,90,120,180):
                    z=[r[1][D-1] for r in rs if len(r[1])>=D]
                    if z: print('   %2d일 | 하루 %5d | 섬 %2d%% 광고 %2d%% | 그날 레벨 업 %2d | 상자친구 %4.1f 숫자친구 %4.1f | 남은 젤리 %d'%(D,st.mean(a[0] for a in z),100*st.mean(a[1] for a in z),100*st.mean(a[2] for a in z),st.mean(a[3] for a in z),st.mean(a[4] for a in z),st.mean(a[5] for a in z),st.mean(a[6] for a in z)))
