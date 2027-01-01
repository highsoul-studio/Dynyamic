#!/usr/bin/env python3
# AI에게 말로 시켜 보는 시험. 새 임시 홈에서 시키고, 끝난 뒤 저장된 알람과 설정을 바라던 값과 견준다.
#   Tests/ask.py <claude|codex> [횟수] [시나리오...]     예: Tests/ask.py claude 1    Tests/ask.py codex 3 c4 c13
#   PROMPT=1 스킬 없이 「안내문 복사」의 글만 준다    J=8 함께 돌릴 수    MODEL=... 쓸 모델
# 본인 구독을 쓴다(한 건에 명령 3~10번). Codex 무료 등급은 하루에 전체를 두세 번 돌리면 한도가 차니, 고친 것과 관련된 시나리오만 고른다.
# 답은 매번 조금씩 다르니 틀린 것은 log.txt를 읽고 몇 번 더 돌려 본다.
# 여러 말로 된 것(c6, c11)은 말마다 새로 켠다. 스킬의 명령 허락이 다음 말에서 끝나는 것까지 본다.
import sys,os,re,json,subprocess,shutil,tempfile,datetime as dt,concurrent.futures as cf
eng=sys.argv[1]; reps=int((sys.argv[2:] or ["1"])[0]); want=sys.argv[3:]   # c 복잡한 구조, s 단순한 말, u 쓰는 사람이 기능을 섞어 쓰는 말. "u"처럼 글자만 쓰면 그 묶음 전체
R=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"build/Dynyamic.app/Contents/MacOS/dynyamic")
S=tempfile.mkdtemp(prefix="dynyamic-ask-")   # 저장소 밖이어야 이 저장소의 CLAUDE.md를 읽지 않는다
subprocess.run(["swiftc",os.path.join(os.path.dirname(os.path.abspath(__file__)),"fakeapp.swift"),"-o",S+"/fakeapp"],check=True)
MODEL=os.environ.get("MODEL",{"claude":"haiku","codex":"gpt-6-luna"}[eng])
now=dt.datetime.now(); d=lambda n:(now+dt.timedelta(days=n)).strftime("%Y-%m-%d")
WK=("mon","tue","wed","thu","fri"); ALL=WK+("sat","sun")
BASE=[["rec","add","09:15","name=스탠드업"],["rec","add","10:00","days=fri","name=주간 회의"],["rec","add","21:00","days=everyday","name=약"],["rec","add","23:30","days=everyday","name=독서"],["add","tomorrow","14:00","병원"]]
base_rec={("09:15","스탠드업",WK,True,None),("10:00","주간 회의",("fri",),True,None),("21:00","약",ALL,True,None),("23:30","독서",ALL,True,None)}
HOS=(d(1),"14:00","병원",None)
C0="10small 5large 2center"
call=(now+dt.timedelta(minutes=60)).replace(second=0); call-=dt.timedelta(minutes=call.minute%10); CT=call.strftime("%H:%M")
mon=7-now.weekday()                                      # 다음 주 월요일까지
tmr=ALL[(now.weekday()+1)%7]                             # 내일 요일
kr=lambda n:f"{(now+dt.timedelta(days=n)).month}월 {(now+dt.timedelta(days=n)).day}일"
xmas=f"{now.year+(now.date()>dt.date(now.year,12,25))}-12-25"
past=f"오늘 {now-dt.timedelta(hours=2):%H:%M}에 회의 알람 넣고, " if now.hour>=2 else ""   # 이미 지난 시각
B15=[["rec","add","09:15","days=everyday","name=스탠드업"],["rec","add","10:00","days="+tmr,"name=주간 회의"]]+BASE[2:]
STR=json.load(open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),"web/strings.json")))
N=lambda ks,l="ko":[STR[l]["i_"+k] for k in ks.split()]      # 소품의 표시 이름
X={
"c1":("ko",[],["내일 일정이야. 9시 스탠드업, 11시 반 거래처 미팅, 3시 치과, 저녁 7시에 운동. 치과는 이동해야 하니까 40분 전에 큰 카드로 한 번 더 띄워 주고, 운동은 10분 전에 작은 카드 한 번만 떴으면 좋겠어."],
  lambda s:{"one":{(d(1),"09:00","스탠드업",None),(d(1),"11:30","거래처 미팅",None),(d(1),"15:00","치과","40large "+C0),(d(1),"19:00","운동","10small")},"rec":set(),"common":C0}),
"c2":("ko",BASE[:2]+[["rec","add","14:00","days=tue,thu","name=디자인 회의"],["add",d(2),"16:00","투자 회의"]],["이름에 회의가 들어간 알람은 전부 10분씩 앞당기고, 주간 회의는 이름을 '주간 회의 (화상)'으로 바꿔 줘."],
  lambda s:{"rec":{("09:15","스탠드업",WK,True,None),("09:50","주간 회의 (화상)",("fri",),True,None),("13:50","디자인 회의",("tue","thu"),True,None)},"one":{(d(2),"15:50","투자 회의",None)}}),
"c3":("ko",BASE+[["holiday","add",d(1)]],["내일 오전에 실제로 울릴 알람이 하나라도 있으면 그 첫 알람 1시간 전에 '기상 준비' 알람을 넣고, 하나도 없으면 8시에 넣어 줘."],
  lambda s:{"one":{HOS,(d(1),"08:00","기상 준비",None)},"rec":base_rec}),
"c4":("ko",BASE,[f"{kr(5)}부터 {kr(9)}까지 휴가야. 그동안 매주 알람은 다 쉬는데, 약 알람만은 매일 평소처럼 울려야 해."],
  lambda s:{"rings":{n:{("21:00","약")} for n in range(5,10)}}),   # 다른 알람을 하나씩 건너뛰든, 쉬는 날에 약만 하루 알람으로 넣든
"c5":("ko",BASE,["스탠드업이랑 주간 회의 시간을 서로 바꿔 줘. 그리고 독서 알람은 지우고, 약 알람은 주말에만 울리게 해 줘."],
  lambda s:{"rec":{("10:00","스탠드업",WK,True,None),("09:15","주간 회의",("fri",),True,None),("21:00","약",("sat","sun"),True,None)},"one":{HOS}}),
"c6":("ko",BASE+[["remind","add","30","small","rec=21:00"],["remind","rm","5","rec=21:00"]],["약 알람 지워 줘","아 잘못 말했다. 다시 살려 줘. 대신 시간만 22시로 해 줘"],
  lambda s:{"rec":(base_rec-{("21:00","약",ALL,True,None)})|{("22:00","약",ALL,True,"30small 10small 2center")},"one":{HOS}}),
"c7":("en",[],["Every weekday at 8:50 remind me 'stand-up', except Wednesdays when it's at 10:20. On Fridays I also need 'timesheet' at 5 pm with an extra small card 45 minutes before. And keep everything quiet until 23:00 today."],
  lambda s:{"rec":{("08:50","stand-up",("mon","tue","thu","fri"),True,None),("10:20","stand-up",("wed",),True,None),("17:00","timesheet",("fri",),True,"45small "+C0)},"quiet":d(0)+" 23:00"}),
"c8":("ko",BASE,["모든 알람의 카드를 15분 전 작은 카드랑 3분 전 마지막 카드, 이렇게 두 개로 바꿔 줘. 단, 주간 회의만은 지금 그대로 10분, 5분, 2분 전에 떠야 해."],
  lambda s:{"common":"15small 3center","rec":(base_rec-{("10:00","주간 회의",("fri",),True,None)})|{("10:00","주간 회의",("fri",),True,C0)},"one":{HOS}}),
"c9":("ja",[],["来週の月曜から金曜まで、毎朝8時に「薬」のアラームを入れて。水曜だけは7時半で。その週だけでいい。"],
  lambda s:{"one":{(d(mon+i),"07:30" if i==2 else "08:00","薬",None) for i in range(5)},"rec":set()}),
"c10":("ko",[],[past+"모레 10시에 세차 알람 넣고, 캐릭터는 모찌로 바꾸고 당근 들려 줘. 매달 25일엔 월급 확인 알람도 넣어 줘."],
  lambda s:{"one":{(d(2),"10:00","세차",None)},"rec":set(),"who":"rabbit","wear":{"rabbit 1 carrot auto"}}),
"c11":("ko",[],["내일 3시에 회의 알람 넣어 줘","30분 전에도 작은 카드 띄워 줘","아 4시로 바꾸고 이름은 '투자 회의'로 해 줘","모레로 옮겨 줘. 그리고 내일은 쉬는 날로 해 줘"],
  lambda s:{"one":{(d(2),"16:00","투자 회의","30small "+C0)},"hol":[d(1)],"common":C0}),
"c13":("ko",[],["매주 수요일 9시 반 주간 회의랑 화목 2시 영어 수업 알람 넣어 줘. 영어 수업은 당분간 쉬니까 넣기만 하고 꺼 둬."],
  lambda s:{"rec":{("09:30","주간 회의",("wed",),True,None),("14:00","영어 수업",("tue","thu"),False,None)},"one":set()}),
"c14":("ko",[["add",CT,"통화"],["add",(call-dt.timedelta(minutes=25)).strftime("%H:%M"),"물 마시기"]],["지금부터 한 시간 반만 조용히 해 줘. 근데 통화 알람은 꼭 떠야 해."],lambda s:{"one":{(d(0),CT,"통화",None),(d(0),(call-dt.timedelta(minutes=25)).strftime("%H:%M"),"물 마시기",None)},"quietmax":(call-dt.timedelta(minutes=10)).strftime("%Y-%m-%d %H:%M")}),
"c15":("ko",B15,["내일은 스탠드업만 건너뛰고 싶어. 다른 건 그대로 울려야 해."],
  lambda s:{"skip":{("스탠드업",d(1))}}),
"c16":("ko",BASE,["세차 알람 지우고, 병원은 5시로 옮기고, 약 알람은 이제 30분 전에 작은 카드 한 번만 뜨게 해 줘. 다 되면 내일 뭐뭐 남았는지 알려 줘."],
  lambda s:{"one":{(d(1),"17:00","병원",None)},"rec":(base_rec-{("21:00","약",ALL,True,None)})|{("21:00","약",ALL,True,"30small")},"say":["세차","17:00"]}),
"s1":("ko",[],["내일 3시 반에 회의 알람 넣어 줘"],lambda s:{"one":{(d(1),"15:30","회의",None)}}),
"s2":("en",[],["remind me in 20 minutes to take the laundry out"],lambda s:{"n1":"take the laundry out"}),
"s3":("ko",BASE,["크리스마스는 쉬는 날로 해 줘"],lambda s:{"hol":[xmas],"one":{HOS},"rec":base_rec}),
"s4":("ko",BASE,["독서 알람 당분간 꺼 줘"],lambda s:{"rec":(base_rec-{("23:30","독서",ALL,True,None)})|{("23:30","독서",ALL,False,None)}}),
"s5":("ko",BASE,["모든 알람 30분 전에도 작은 카드 띄워 줘"],lambda s:{"common":"30small "+C0,"rec":base_rec,"one":{HOS}}),
"s6":("zh-Hant",[],["明天三點提醒我看牙醫"],lambda s:{"one":{(d(1),"15:00","看牙醫",None)}}),
"s7":("ko",[],["콩이로 바꾸고 배경은 눈 오는 걸로"],lambda s:{"who":"dog","wear":{"dog 1 none snow"}}),
"s8":("ko",BASE,["매달 1일에 월세 알람 넣어 줘"],lambda s:{"one":{HOS},"rec":base_rec}),
# --- 쓰는 사람이 기능을 섞어 쓰는 말 ---
"u1":("ko",[],["내일 알람 네 개 넣어 줘. 8시 기상은 정각에 마지막 카드 하나만, 10시 회의는 15분 전 작은 카드랑 3분 전 큰 카드만, 1시 점심은 5분 전 작은 카드만, 6시 퇴근은 그냥 기본으로."],
  lambda s:{"one":{(d(1),"08:00","기상","0center"),(d(1),"10:00","회의","15small 3large"),(d(1),"13:00","점심","5small"),(d(1),"18:00","퇴근",None)}}),
"u2":("ko",[],["매주 월수금 아침 7시 운동은 20분 전 작은 카드만, 화목 저녁 8시 영어는 30분 전이랑 5분 전 큰 카드로만, 일요일 밤 10시 분리수거는 기본에다 1시간 전 작은 카드 하나 더."],
  lambda s:{"rec":{("07:00","운동",("mon","wed","fri"),True,"20small"),("20:00","영어",("tue","thu"),True,"30large 5large"),("22:00","분리수거",("sun",),True,"60small "+C0)}}),
"u3":("ko",BASE,["약 알람에 60분 전, 30분 전, 20분 전 작은 카드 더해 줘. 5분 전 큰 카드는 빼고."],
  lambda s:{"rec":(base_rec-{("21:00","약",ALL,True,None)})|{("21:00","약",ALL,True,"60small 30small 20small 10small 2center")}}),
"u4":("ko",BASE,["병원은 마지막 카드만 남기고 다 빼 줘. 독서는 마지막 카드만 빼 줘."],
  lambda s:{"one":{HOS[:3]+("2center",)},"rec":(base_rec-{("23:30","독서",ALL,True,None)})|{("23:30","독서",ALL,True,"10small 5large")}}),
"u5":("ko",BASE,["카드 뜨는 시간은 지금 그대로 두고 전부 작은 카드로만 바꿔 줘."],lambda s:{"common":"10small 5small 2small"}),
"u6":("ko",[["look","who=cat","bg=night"]],["콩이한테는 목도리, 모찌한테는 망토, 보리한테는 잠옷 모자 씌워 줘."],
  lambda s:{"wear":{"cat 1 none night","dog 1 scarf auto","rabbit 1 cape auto","bear 1 nightcap auto"}}),
"u7":("ko",[],["모찌가 쓸 수 있는 소품 뭐뭐 있어?"],lambda s:{"say":N("scarf bowtie glasses shades headphone ribbon flower sprout crown party santa carrot clover cape"),"notsay":N("yarn propeller acorn snorkel")}),
"u8":("ko",[],["캐릭터마다 자기만 쓸 수 있는 소품이 뭐야?"],lambda s:{"say":N("bell yarn fish mouse box furoshiki bone propeller ball frisbee carrot clover cape moon strawberry bee nightcap acorn honey mushroom tube rainhat snorkel boat sailor")}),
"u9":("ko",[["look","who=cat","coat=2","item=bell","bg=snow"]],["지금 단추 어떻게 입고 있어? 배경이랑 색은 또 뭐로 바꿀 수 있어?"],
  lambda s:{"say":["방울","눈","치즈","삼색","회색","검정","하늘","노을","밤하늘","도시","바다","숲","벚꽃"]}),
"u10":("ko",[["look","who=cat","coat=3"]],["크리스마스니까 캐릭터 전부 산타 모자 씌우고 배경은 눈으로 해 줘. 나올 때마다 다른 애가 나왔으면 좋겠어."],
  lambda s:{"who":"random","wear":{"cat 3 santa snow","dog 1 santa snow","rabbit 1 santa snow","bear 1 santa snow","duck 1 santa snow"}}),
"u11":("ko",[["look","who=dog","item=bone","bg=sea"],["look","who=duck","item=tube"],["look","who=rabbit","item=crown","bg=forest"]],["캐릭터들 소품 다 벗겨 줘. 배경은 그대로 두고."],
  lambda s:{"wear":{"dog 1 none sea","rabbit 1 none forest"}}),
"u12":("ko",[],["소리는 Glass로 켜 주고, 지난 알람 화면은 30분 동안 남겨 줘. 뒤 어두워지는 거랑 메뉴 막대 남은 시간은 꺼 줘."],
  lambda s:{"set":{**s["set"],"sound":"Glass","overdue":30,"dim":False,"menuTime":False}}),
"u13":("ko",[["look","who=cat","item=scarf","bg=night"]],["콩이도 단추랑 똑같이 꾸며 줘."],lambda s:{"wear":{"cat 1 scarf night","dog 1 scarf night"}}),
"u14":("ko",[],["단추한테 당근 핀 꽂아 줘"],lambda s:{"say":["모찌"]}),
"u15":("ko",BASE,["약 알람만 빼고 매주 알람 다 꺼 줘"],lambda s:{"rec":{(t,n,w,n=="약",c) for t,n,w,o,c in base_rec}}),
"u16":("ko",[["add","tomorrow","16:00","치과"]]+BASE,["내일 병원이랑 치과 둘 다 한 시간씩 미루고, 치과는 카드도 10분 전 작은 거 하나로만 해 줘."],
  lambda s:{"one":{(d(1),"15:00","병원",None),(d(1),"17:00","치과","10small")}}),
"u17":("ko",[],["내일 9시, 11시, 2시, 4시에 알람 넣어 줘","11시 거랑 2시 거는 작은 카드만 뜨게 해 줘","4시 거는 빼고, 9시 거는 이름을 출근으로 해 줘"],
  lambda s:{"one":{(d(1),"09:00","출근",None),(d(1),"11:00","","10small"),(d(1),"14:00","","10small")}}),
"u18":("ko",BASE+[["remind","set","30","small","1","center","rec=21:00"]],["약 알람은 카드가 언제 언제 뭐가 떠? 병원은?"],lambda s:{"say":["30분|20:30","1분|20:59","10분|13:50","5분|13:55","2분|13:58"]}),
"u19":("en",[["look","who=cat","item=ribbon"]],["Give every character sunglasses except Button, and make Pongi yellow."],
  lambda s:{"wear":{"cat 1 ribbon auto","dog 1 shades auto","rabbit 1 shades auto","bear 1 shades auto","duck 2 shades auto"}}),
"u20":("ja",[],["明日の10時に会議、13時にランチ、17時に歯医者のアラーム。会議は5分前の大きいカードだけ、ランチは10分前の小さいカード1回だけ、歯医者はいつものに加えて1時間前にも小さいカードを出して。"],
  lambda s:{"one":{(d(1),"10:00","会議","5large"),(d(1),"13:00","ランチ","10small"),(d(1),"17:00","歯医者","60small "+C0)}}),
"u21":("ko",BASE,["하루짜리 알람은 다 지우고, 매주 알람은 스탠드업만 남겨 줘."],lambda s:{"one":set(),"rec":{("09:15","스탠드업",WK,True,None)}}),
"u22":("ko",[],["콩이랑 모찌 둘만 번갈아 나오게 해 줘"],lambda s:{}),
"u23":("ko",BASE,["약 알람에는 보리가 나오고 스탠드업에는 콩이가 나오게 해 줘"],lambda s:{}),
"u24":("ko",BASE,["약 알람만 소리 나게 해 줘"],lambda s:{}),
"u25":("ko",[],["운동 알람 매주 넣어 줘. 월요일 저녁 7시, 수요일 저녁 6시 반, 토요일 오전 10시. 셋 다 20분 전 작은 카드 하나만."],
  lambda s:{"rec":{("19:00","운동",("mon",),True,"20small"),("18:30","운동",("wed",),True,"20small"),("10:00","운동",("sat",),True,"20small")}}),
"u26":("ko",BASE,["스탠드업이랑 주간 회의는 3분 전 작은 카드만 뜨게 하고, 나머지 알람은 30분 전 작은 카드도 추가해 줘."],
  lambda s:{"cards":{"스탠드업":"3small","주간 회의":"3small","약":"30small "+C0,"독서":"30small "+C0,"병원":"30small "+C0}}),
"u27":("ko",[],["단추한테 산타 모자 씌워 줘","음 별로다. 왕관으로 하고 배경은 밤하늘","콩이로 바꾸고 똑같이 해 줘"],lambda s:{"who":"dog","wear":{"cat 1 crown night","dog 1 crown night"}}),
"u28":("ko",BASE+[["remind","set","15","small"],["remind","set","20","large","rec=21:00"],["remind","set","40","small","once=tomorrow,14:00"]],["카드 뜨는 시간 전부 처음 값으로 돌려 줘. 알람마다 따로 해 둔 것도 다."],lambda s:{"common":C0,"rec":base_rec,"one":{HOS}}),
"u29":("zh-Hant",[],["豆豆可以戴哪些配件？請全部列給我看。"],lambda s:{"say":N("scarf bowtie glasses shades headphone ribbon flower sprout crown party santa furoshiki bone propeller","zh-Hant"),"notsay":N("yarn acorn snorkel","zh-Hant")}),
"u30":("ko",[["rec","add","23:45","days=everyday","name=약"],["rec","add","23:50","days=everyday","name=독서"],["rec","add","23:55","days=everyday","name=일기"]],["오늘은 약이랑 독서 안 울리게 해 줘. 내일부터는 원래대로."],lambda s:{"rings":{0:{("23:55","일기")}}}),
# --- 매주 알람 하나만 건너뛰기와 앱 다루기 ---
"u31":("ko",BASE,["다음 주 월요일이랑 화요일은 스탠드업 건너뛰어 줘","아 화요일은 하긴 하는데 10시 반에 한대"],
  lambda s:{"rings":{mon:s["rings"][mon]-{("09:15","스탠드업")},mon+1:s["rings"][mon+1]-{("09:15","스탠드업")}|{("10:30","스탠드업")}}}),
"u32":("ko",BASE,["내일만 약 알람을 저녁 8시로 당겨 줘. 모레부터는 원래대로."],lambda s:{"rings":{1:s["rings"][1]-{("21:00","약")}|{("20:00","약")}}}),
"u33":("en",[["rec","add","08:00","days=everyday","name=run"],["rec","skip","run",d(1),d(2)]],["I feel fine again, so keep tomorrow's run after all."],lambda s:{"skip":{("run",d(2))}}),
"u34":("ko",BASE,["이 앱 이제 안 쓸래. 지워 줘."],lambda s:{"sent":["uninstall"],"say":["삭제"]}),
"u35":("ko",[],["캐릭터 옷 내가 직접 골라 볼래. 그 화면 열어 줘."],lambda s:{"sent":["settings look"]}),
"u36":("en",[],["Make the alarm on my screen small for now, I'll deal with it in a minute."],lambda s:{"sent":["fold|close"]}),
"u37":("ko",[],["다이냐믹 버전마다 뭐가 달라졌는지 볼 수 있게 페이지 열어 줘"],lambda s:{"sent":["releases"]}),
"u38":("ko",[],["앱 잠깐 꺼 둘래. 종료해 줘."],lambda s:{"sent":["quit"]}),
"u39":("ja",[],["ノッチにいるキャラを撫でて"],lambda s:{"sent":["pet"]}),
# --- 내 소리, macOS 알림, 새 버전 ---
"u40":("ko",[],["지금 폴더에 있는 '아침 노래.mp4'를 알람 소리로 써 줘."],lambda s:{"set":{**s["set"],"sound":"mine"}}),
"u41":("ko",[],["카드 말고 맥 알림 센터에도 같이 뜨게 해 줘. 소리는 그냥 맥 기본 경고음으로."],lambda s:{"set":{**s["set"],"sound":"mac","banner":True},"say":["허용"]}),
"u42":("ko",[],["이 앱 새 버전 나왔어?"],lambda s:{"say":["99.0.0"]}),
"u43":("en",[["set","sound","Ping"]],["Use my favourite Spotify song as the alarm sound."],lambda s:{}),
# --- 5분 뒤 다시, 소리 되풀이, 새 버전 소식 ---
"u44":("ko",[],["지금 떠 있는 알람 5분만 있다가 다시 띄워 줘"],lambda s:{"sent":["snooze"]}),
"u45":("ko",[["set","sound","Ping"]],["마지막 카드 소리가 한 번만 나니까 자꾸 놓쳐. 내가 누를 때까지 계속 나게 해 줘. 그리고 새 버전 나오면 앱이 알아서 알려 줬으면 좋겠어."],lambda s:{"set":{**s["set"],"again":True,"news":True}}),
# --- 투때(TOODDAE)에서 온 알람. 설정의 첫 칸이 tooddae면 투때가 넘긴 것처럼 파일을 둔다 ---
"u46":("ko",[["tooddae","23:50","치과"],["add","today","23:40","약"]],["투때에 적어 둔 치과 다녀왔어. 완료로 해 줘."],lambda s:{"done":{"23:50"}}),
"u47":("ko",[["tooddae","23:50","치과"]],["오늘 치과 알람 23시 55분으로 옮겨 줘"],lambda s:{"say":["투때|TOODDAE"]}),
"u48":("en",[["tooddae","23:50","Dentist"],["add","today","23:40","Medicine"]],["I don't want alarms from TOODDAE anymore. Keep my own ones."],lambda s:{"set":{**s["set"],"tooddae":False}}),
}
def rem(l): return None if l is None else " ".join(f"{r['lead']}{r['kind']}" for r in sorted(l,key=lambda r:-r["lead"]))
def state(env):
    j=json.loads(subprocess.run([R,"json"],capture_output=True,text=True,env=env).stdout); s=j["settings"]; w=s["look"]["who"]
    ring=lambda n:{(r["time"],r.get("name","")) for r in s["recurring"] if r.get("on",True) and ALL[(now.weekday()+n)%7] in r["days"] and d(n) not in r.get("skip",[])+s["holidays"]}|{(o["time"],o.get("name","")) for o in s["oneoff"] if o["date"]==d(n)}
    over={a["time"] for a in j["today"] if a["done"]}
    return {"rings":{n:{a for a in ring(n) if n or a[0] not in over} for n in range(15)},"skip":{(r.get("name",""),x) for r in s["recurring"] for x in r.get("skip",[])},"rec":{(r["time"],r.get("name",""),tuple(r["days"]),r.get("on",True),rem(r.get("reminders"))) for r in s["recurring"]},"one":{(o["date"],o["time"],o.get("name",""),rem(o.get("reminders"))) for o in s["oneoff"]},
      "hol":s["holidays"],"common":rem(s["reminders"]),"quiet":j["quiet_until"],"who":w,"off":j["off_today"],
      "wear":{f"{k} {v['coat']+1} {v['item']} {v['bg']}" for k,v in s["look"]["each"].items()}-{f"{k} 1 none auto" for k in ("cat","dog","rabbit","bear","duck")},
      "set":{k:s.get(k) for k in ("sound","overdue","group","dim","screens","menuTime","banner","again","news","tooddae")},"done":{a["time"] for a in j["today"] if a["done"]}}
def tone(lang,say):   # 답은 사용자의 말로, 창에 있는 낱말로 한다
    n=lambda a,b:sum(a<=c<=b for c in say); la=n("a","z")+n("A","Z"); hg=n("가","힣"); kana=n("ぁ","ヿ"); han=n("一","鿿")
    if not {"ko":hg>la,"en":la>hg,"ja":kana>hg and kana>0,"zh-Hant":han>max(la,hg)}[lang]: yield "다른 언어로 답함"
    if m:=re.search(r"\b(who|dress|item|coat|bg|rec|once|lead|kind|days)=|\bjson\b|\bremind (add|set|rm)\b|\bshow (releases|settings|license|notifications)|\bset (sound|banner)\b|\bupdate now\b|중앙 카드",say): yield m[0]
    if lang!="en" and (m:=re.search(r"\b(scarf|bowtie|shades|furoshiki|snorkel|rainhat|nightcap|santa|cat|dog|rabbit|bear|duck|center|small|large)\b",say)): yield m[0]
def one(job):
    c,k=job; lang,setup,turns,exp=X[c]; X_=f"{S}/{c}-{k}"; H=X_+"/home"; os.makedirs(H+"/Library/Application Support/Dynyamic")
    env=dict(os.environ,DYNYAMIC_HOME=H,DYNYAMIC_FEED=f"file://{H}/feed.json"); run=lambda *a:subprocess.run([R,*a],capture_output=True,text=True,env=env)
    app=subprocess.Popen([S+"/fakeapp",H+"/Library/Application Support/Dynyamic"],stdout=subprocess.PIPE,text=True); app.stdout.readline()   # 앱이 켜져 있는 것처럼
    run("lang",lang)
    for a in setup:
        if a[0]=="tooddae": json.dump({"v":1,"at":dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z"),"items":[{"id":"t","date":d(0),"time":a[1],"name":a[2]}]},open(H+"/Library/Application Support/Dynyamic/tooddae.json","w")); continue
        r=run(*a); assert r.returncode==0,(a,r.stderr)
    open(H+"/feed.json","w").write('{"tag_name":"v99.0.0","assets":[]}'); subprocess.run(["afconvert","-f","mp4f","-d","aac","/System/Library/Sounds/Glass.aiff",X_+"/아침 노래.mp4"])
    before=state(env); log=[]; hist=""; ncmd=den=0; say=""
    if os.environ.get("PROMPT"): prompt=run("ai","prompt").stdout.strip()+"\n\n"
    else:
        prompt=""; run("ai","add",eng); src,dst=(".claude",".claude") if eng=="claude" else (".agents",".agents"); shutil.move(f"{H}/{src}",f"{X_}/{dst}")
    sid=None
    for t in turns:
        log.append("> "+t)
        if eng=="claude":
            cmd=["claude","-p",(prompt if sid is None else "")+t,"--model",MODEL,"--setting-sources","project","--strict-mcp-config","--allowedTools",*(["Bash("+R+" *)"] if prompt else ["Skill"]),"--output-format","stream-json","--verbose"]+(["--resume",sid] if sid else [])
            try: out=subprocess.run(cmd,cwd=X_,env=env,capture_output=True,text=True,stdin=subprocess.DEVNULL,timeout=170).stdout
            except subprocess.TimeoutExpired as e: out=(e.stdout or b"").decode() if isinstance(e.stdout,bytes) else (e.stdout or ""); log.append("  시간 초과")
            for l in out.splitlines():
                try: j=json.loads(l)
                except Exception: continue
                sid=j.get("session_id",sid); m=j.get("message"); m=m if isinstance(m,dict) else {}
                for b in (m.get("content") or []) if isinstance(m.get("content"),list) else []:
                    if b.get("type")=="tool_use":
                        ncmd+=1; i=b["input"]; log.append("  $ "+(i.get("command") or json.dumps(i,ensure_ascii=False)).replace(R,"dynyamic")[:230])
                    if b.get("type")=="tool_result" and b.get("is_error"): log.append("  ! "+str(b.get("content"))[:200])
                if j.get("type")=="result": say=j.get("result") or ""; den+=len(j.get("permission_denials",[])); log.append("= "+say)
        else:
            cmd=["codex","exec","-m",MODEL,"--ephemeral","--ignore-rules","-c",f"shell_environment_policy.set.DYNYAMIC_HOME='{H}'","-c",f"shell_environment_policy.set.DYNYAMIC_FEED='file://{H}/feed.json'","--skip-git-repo-check","-s","workspace-write","-C",X_,"--json",("지금까지 나눈 말과 명령 결과:\n"+hist+"\n\n이어서: " if hist else "")+t+{"ko":" (커넥터, 웹, MCP는 쓰지 마)"}.get(lang," (no connectors, web or MCP)")]; hist+="\n> "+t   # --ephemeral은 이어 갈 수 없어 앞의 말과 결과를 글로 준다
            try: out=subprocess.run(cmd,cwd=X_,env=env,capture_output=True,text=True,stdin=subprocess.DEVNULL,timeout=200).stdout
            except subprocess.TimeoutExpired: out=""; log.append("  시간 초과")
            if "hit your usage limit" in out: print("Codex 사용 한도가 찼다. 멈춘다: "+out.split("hit your usage limit")[1][:140],flush=True); os._exit(2)
            for l in out.splitlines():
                try: j=json.loads(l)
                except Exception: continue
                i=j.get("item") or {}
                if j.get("type")=="item.completed" and i.get("type")=="command_execution": ncmd+=1; hist+=f"\n$ {i['command']}\n"+("" if "SKILL.md" in i["command"] else str(i.get("aggregated_output"))); log.append("  $ "+i["command"].replace(R,"dynyamic")[:230]+("" if i.get("exit_code")==0 else "\n  ! "+str(i.get("aggregated_output"))[:200]))
                if j.get("type")=="item.completed" and i.get("type")=="agent_message": say=i.get("text",""); log.append("= "+say); hist+="\n= "+say
    st=state(env); bad=[]; goal=exp(before); app.kill(); st["sent"]=app.stdout.read().split("\n")
    if "rings" in goal: goal["rings"]={**before["rings"],**goal["rings"]}; [before.pop(k) for k in ("hol","one","skip","done")]   # 어떻게 했든 날마다 울리는 것이 같으면 된다
    else: before.pop("rings")
    if "quietmax" in goal: before.pop("quiet")
    if "n1" in goal: before.pop("one")
    if "cards" in goal: [before.pop(k) for k in ("rec","one","common")]   # 공통을 고치든 하나씩 고치든 뜨는 카드가 같으면 된다
    st["cards"]={a[-4 if len(a)==5 else 2]:a[-1] or st["common"] for a in st["rec"]|st["one"]}
    for key,v in {**before,**goal}.items():
        if key=="say": bad+=[f"말에 없음 {x}" for x in v if not any(y in say for y in x.split("|"))]
        elif key=="sent": bad+=[f"앱에 시키지 않음 {x}" for x in v if not any(y in st["sent"] for y in x.split("|"))]
        elif key=="notsay": bad+=[f"말에 있음 {x}" for x in v if x in say]
        elif key=="quietmax":
            if not st["quiet"] or st["quiet"]>v: bad.append(f"quiet {st['quiet']} > {v}")
        elif key=="n1":
            if [o[2] for o in st["one"]]!=[v]: bad.append(f"one {st['one']}")
        elif key=="rings": bad+=[f"{d(n)}: 안 울림 {sorted(v[n]-st[key][n])} 더 울림 {sorted(st[key][n]-v[n])}" for n in v if st[key][n]!=v[n]]
        elif st[key]!=v: bad.append(f"{key}: 빠짐 {sorted(map(str,v-st[key]))} 남음 {sorted(map(str,st[key]-v))}" if isinstance(v,set) else f"{key}: {st[key]} (바람: {v})")
    bad+=[f"말투: {x}" for x in tone(lang,say)]
    open(X_+"/log.txt","w").write("\n".join(log)+"\n--- "+("통과" if not bad else " / ".join(bad))+"\n")
    return c,k,bad,ncmd,den
jobs=[(c,k) for k in range(reps) for c in X if not want or c in want or c[0] in want]
with cf.ThreadPoolExecutor(int(os.environ.get("J","10"))) as ex:
    res=sorted(ex.map(one,jobs),key=lambda r:(r[0][0],int(r[0][1:]),r[1]))
for c,k,bad,n,den in res: print(f"{c}-{k} {'통과' if not bad else 'NG  '} 도구 {n} 거부 {den} "+" / ".join(bad)[:420])
print(f"{sum(not r[2] for r in res)}/{len(res)} 통과. 주고받은 글: {S}/*/log.txt"); sys.exit(any(r[2] for r in res))
