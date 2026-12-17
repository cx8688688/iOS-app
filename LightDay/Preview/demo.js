"use strict"
const $ = id => document.getElementById(id)
const esc = s => String(s ?? "").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]))
const paths = {
    history:'<path d="M3 5v5h5"/><path d="M3.5 10a9 9 0 1 1 .5 6"/><path d="M12 7v5l3 2"/>',
    spark:'<path d="M11 3c1.4 6.2 2.8 7.5 9 9-6.2 1.5-7.6 2.8-9 9-1.5-6.2-2.8-7.5-9-9 6.2-1.5 7.5-2.8 9-9Z"/><path d="M19 2v5m-2.5-2.5h5"/>',
    cloud:'<path d="M6.8 18H18a4.5 4.5 0 0 0 0-9 6.1 6.1 0 0 0-11.9 1A4 4 0 1 0 6.8 18Z"/>',
    mood:'<circle cx="12" cy="12" r="9.8"/><path d="M8.5 10h.1m6.8 0h.1M7.7 14a5 5 0 0 0 8.6 0"/>',
    body:'<path d="M1 12h5l3-8 4 16 3-12 2 4h5" stroke-width="2.4"/>',
    calendar:'<rect x="3" y="5" width="18" height="16" rx="4"/><path d="M7.5 3v4m9-4v4M3 10h18M8 15h2m4 0h2"/>',
    today:'<circle cx="12" cy="12" r="4.5" fill="currentColor"/><path d="M12 1v2.8m0 16.4V23M1 12h2.8m16.4 0H23M4.2 4.2l2 2m11.6 11.6 2 2m0-15.6-2 2M6.2 17.8l-2 2"/>',
    diary:'<path d="M5 2v6a3 3 0 0 0 6 0V2M8 2v20M19 2v20m0-20c-3 1-4.3 6.5-4.3 11H19"/>',
    trend:'<path d="M2 3v17c0 1 1 1 2 1h18M5 15l5-5 4 3 7-8m-5 0h5v5"/>',
    flag:'<path d="M5 22V3c5-4 10 4 16 0v11c-6 4-11-4-16 0" fill="currentColor"/>',
    plus:'<path d="M4 12h16M12 4v16"/>',
    minus:'<path d="M4 12h16"/>',
    down:'<path d="m5 9 7 7 7-7" stroke-width="3.2"/>',
    right:'<path d="m9 5 7 7-7 7" stroke-width="2.6"/>',
    info:'<circle cx="12" cy="12" r="9.7"/><path d="M11 11h1v6m-1 0h2M12 7h.1"/>',
    camera:'<path d="M2 8V5a3 3 0 0 1 3-3h3m8 0h3a3 3 0 0 1 3 3v3m0 8v3a3 3 0 0 1-3 3h-3M8 22H5a3 3 0 0 1-3-3v-3M5.5 10a1 1 0 0 1 1-1H8l1.5-2h5L16 9h1.5a1 1 0 0 1 1 1v6a1 1 0 0 1-1 1h-11a1 1 0 0 1-1-1z"/><circle cx="12" cy="12.6" r="2.2"/>',
    settings:'<path d="M3 5h5m4 0h9M3 12h10m4 0h4M3 19h3m4 0h11"/><circle cx="10" cy="5" r="2"/><circle cx="15" cy="12" r="2"/><circle cx="8" cy="19" r="2"/>',
    scale:'<path fill="currentColor" stroke="none" fill-rule="evenodd" d="M7 1.5h10A5.5 5.5 0 0 1 22.5 7v10a5.5 5.5 0 0 1-5.5 5.5H7A5.5 5.5 0 0 1 1.5 17V7A5.5 5.5 0 0 1 7 1.5M5.5 7Q12 3 18.5 7L16 12Q12 10.4 8 12Z"/><path d="m12 11 2-3.2" stroke-width="1.5"/>',
    water:'<path d="M12 2C9 7 4.5 11 4.5 15a7.5 7.5 0 1 0 15 0C19.5 11 15 7 12 2" fill="currentColor"/><path d="M8 15q0 2 2 3" stroke="white"/>',
    dawn:'<path d="M6 15a6 6 0 0 1 12 0" fill="currentColor"/><path d="M2 16h20M5 20h14M12 3v2M4 7l1.5 1.5m13 0L20 7M2 12h1m18 0h1"/>',
    night:'<path d="M20.5 15A9 9 0 0 1 9 3.5 9.3 9.3 0 1 0 20.5 15" fill="currentColor"/><path d="M17 2v6m-3-3h6m0 4v3m-1.5-1.5h3"/>',
    cup:'<path d="M3 9h15v5a5 5 0 0 1-5 5H8a5 5 0 0 1-5-5z" fill="currentColor"/><path d="M18 10h2c4 0 3 6-2 6M7 3l1 2m4-2 1 2M2 22h17"/>',
    check:'<path d="m5 12 5 5 9-10" stroke-width="2.8"/>',
    close:'<path d="m6 6 12 12M6 18 18 6" stroke-width="2.3"/>',
    search:'<circle cx="10.5" cy="10.5" r="7"/><path d="m16 16 5 5"/>'
}
const icon = (id,size=20) => `<svg aria-hidden="true" width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round">${paths[id]}</svg>`
const button = (action,body,css="",label="") => `<button type="button" data-do="${action}" class="${css}" ${label ? `aria-label="${esc(label)}"`:""}>${body}</button>`
const title = (name,end="") => `<div class="between section"><h2>${name}</h2>${end}</div>`
const row = (name,value) => `<div class="line"><span>${name}</span><b>${value}</b></div>`
const meter = ratio => `<div class="meter"><i style="width:${Math.max(0,Math.min(100,ratio*100))}%"></i></div>`
const card = content => `<div class="card">${content}</div>`
const pages = ["今天","饮食","趋势","计划"]
const types = ["早餐","午餐","晚餐","加餐"]
const weekdays = [..."日一二三四五六"]
const habits = ["正餐加一份蔬菜","用白水替换一杯甜饮","出门散步","按计划上床休息"]
const zero = num => String(num).padStart(2,"0")
const round1 = x => Math.round(x*10)/10
const val = (list,fn) => list.reduce((total,x)=>total+fn(x),0)
const today = new Date()
today.setHours(12,0,0,0)
function dayAt(index) {
    const date = new Date(today)
    date.setDate(date.getDate()+index)
    return date
}
function dayKey(i) {
    const d=dayAt(i)
    return `${d.getFullYear()}-${zero(d.getMonth()+1)}-${zero(d.getDate())}`
}
const dayLabel = i => `${dayAt(i).getMonth()+1}月${dayAt(i).getDate()}日`
const dateIndex = iso => Math.round((new Date(iso+"T12:00:00")-today)/86400000)
const sequence = (to,count) => Array.from({length:count},(_,i)=>to+i+1-count)
const bowlPath = "../App/Assets.xcassets/Bowl.imageset/Bowl.png"
const getDefault = () => ({start:-35,kg:71.8,goal:65,weeks:16,sex:"女",age:30,height:165,level:2,habits:[0,2,3],walk:[0,2,4,6]})
let day=0, tab=0, range=30, metric=0, selected=null, allRows=false
let meals, records, water, schedule, checks, waterGoal, draft, sourceID, toastTimer
let moods, bodies
const feelings=["很低落","低落","平静","愉快","很开心"]
const faces=["😞","🙁","😌","🙂","😄"]
const energyLabels=["乏力","一般","充沛"]
const recoveryLabels=["仍疲惫","有好转","已恢复"]
const ageGroups=["请选择","20–29 岁","30–39 岁","40–49 岁","50–59 岁","不在 20–59 岁内"]
const groupMeans={1:[37.1,34.7,32,30.3],2:[42.6,41.2,38.7,35.9]}
let nextID=1, menu={}, menuDay, templateDay=null
const weekdayNow=()=> (dayAt(0).getDay()+6)%7
const menuKey=(d,t)=>d+"-"+t
const mealItem = (name,portion,kcal,p=null,c=null,f=null) => ({name,portion,kcal,p,c,f})
function sample() {
    meals=[]; records={}; water={}; checks={}; menu={}; schedule=[getDefault()]; waterGoal=2000
    moods={0:3,"-1":2,"-2":1,"-4":4}
    bodies={0:{energy:2,recovery:2,vo2:35,group:2,sex:1},"-2":{energy:0,recovery:0}}
    const weights=[71.8,71.6,71.5,71.8,71.6,71.2,71.4,71.1,70.8,71.1,70.9,70.6,70.2,70.3,70.1,70.3,70,69.9,70.1,69.8,69.7,69.8,69.6,69.3,69.5,69.4,69.1,69.3,69.1,69.2,69,69.1,68.7,68.9,68.45,68.4]
    weights.forEach((kg,i)=>{records[i-35]=round1(kg)})
    sequence(-1,35).forEach((d,i)=>{
        if(i%11===3)return
        const lists=[
            ["全麦吐司、牛奶","约一份",351+(i*37)%150,19,49,12],
            ["时蔬鸡肉饭","约一份",552+(i*33)%161,36,78,16],
            ["番茄豆腐、米饭","约一份",488+(i*53)%114,29,64,17],
            ["酸奶和坚果","约一份",142+(i*17)%77,6,18,7]
        ]
        lists.forEach((item,t)=>meals.push({day:d,t,id:nextID++,foods:[mealItem(...item)],note:"",time:["08:20","12:10","18:30","15:30"][t]}))
        water[d]=[250,250,350,500,250]
    })
    meals.push({day:0,t:0,id:nextID++,foods:[mealItem("全麦吐司","2 片",188,7,32,3.5),mealItem("鸡蛋","1 个",70,6.5,1.2,4.3),mealItem("牛奶","200 ml",128,6.5,10,7.1)],time:"08:15",note:""})
    meals.push({day:0,t:1,id:nextID++,foods:[mealItem("香煎三文鱼杂粮饭","1 碗",668,42.5,83.8,18.3)],time:"12:25",note:""})
    water[0]=[250,250,250,250,250]
    checks[0]=[0]
}
function entries(d) { return meals.filter(m=>m.day===d).sort((a,b)=>a.time.localeCompare(b.time)) }
const foodsAt = d => entries(d).flatMap(m=>m.foods)
const energy = foods => Math.round(val(foods,x=>x.kcal))
const latest = d => Object.keys(records).map(Number).filter(i=>i<=d).sort((a,b)=>b-a)[0]
const hasEntry = d => records[d]!=null||entries(d).length||water[d]?.length||checks[d]?.length||moods[d]!=null||!!bodies[d]
const planAt = d => schedule.filter(p=>p.start<=d).sort((a,b)=>b.start-a.start)[0]
const reached = (p,d) => p?.kg && Object.keys(records).some(k=>+k>=p.start&&+k<=d&&records[k]<=p.goal)
function budget(p,d,preview=false) {
    if(!p?.kg)return null
    if(d>=p.start+p.weeks*7 || (!preview&&reached(p,d)))return null
    const rest=Math.round(10*p.kg+6.25*p.height-5*p.age+(p.sex==="女"?-161:5))
    const base=Math.round(rest*[1.2,1.375,1.55,1.725][p.level])
    const gap=Math.min(500,Math.max(1,Math.round((p.kg-p.goal)*7700/(p.weeks*7))),Math.floor(base*.15),base-Math.max(1500,rest))
    return gap>0?{rest,base,gap,total:base-gap}:null
}
const scheduled = d => {
    const p=planAt(d)
    if(!p?.kg||d>=p.start+p.weeks*7)return []
    return p.habits.filter(i=>i!==2||p.walk.includes((dayAt(d).getDay()+6)%7))
}
function header() {
    const current=dayAt(day)
    const label=pages[tab]
    if(tab===0)return `<header class="between header plan-title"><h1>我的计划</h1><div class="flex">${button("ai",icon("spark",18)+"<span>智能记餐</span>","glass ai-pill","智能记餐，拍照或输入文字")}${button("settings",icon("settings",21),"glass icon-btn","设置")}</div></header>`
    const text=tab<2?button("calendar",`<div class="title"><h1>${label}</h1>${icon("down",17)}</div><p class="sub">${dayKey(day).replaceAll("-",".")} &nbsp;·&nbsp; 星期${weekdays[current.getDay()]}</p>`,"","选择日期"):`<h1>${label}</h1>`
    const lens=day?button("today","今天","pill glass"):button("ai",icon("spark",21),"glass icon-btn","智能记餐")
    return `<header class="between header">${text}<div class="flex">${tab<2?lens:""}${button("settings",icon("settings",21),"glass icon-btn","设置")}</div></header>`
}
function homePlan(){
    const p=planAt(0)
    if(!p?.kg)return button("plan",`<span class="plan-copy"><b>从一个小目标开始</b><span>也可先记心情、体重和饮食。</span><span class="plan-cta">${icon("plus",15)}制定减重计划</span></span><span class="flag-medal">${icon("flag",29)}</span>`,"home-plan create-plan","制定减重计划")
    const dateOfWeight=latest(0), measured=dateOfWeight>=p.start
    const current=measured?records[dateOfWeight]:p.kg
    const met=reached(p,0)
    const fraction=met?1:Math.min(1,Math.max(0,(p.kg-current)/(p.kg-p.goal)))
    const pct=met?100:Math.min(99,Math.round(100*fraction))
    const due=p.start+p.weeks*7
    const year=dayAt(due).getFullYear()
    const date=(year!==today.getFullYear()?year+"年":"")+dayLabel(due)
    const caption=met?"已到目标，暂停热量缺口":due<=0?"周期已结束，去复盘":`第 ${1-p.start} 天 · ${date}复盘`
    return button("tab:3",`<span class="plan-copy">
      <span class="goal-label">${icon("flag",16)}目标体重 ${icon("right",12)}</span>
      <span class="goal-weight"><strong class="num">${p.goal.toFixed(1)}</strong> kg</span>
      <span class="last-weigh">${measured?"最近":"起点"} ${current.toFixed(1)} kg</span><span class="deadline">${caption}</span></span>
      <span class="goal-ring"><svg aria-hidden="true" viewBox="0 0 100 100"><circle cx="50" cy="50" r="44" stroke="#ffffffa0" fill="#ffffff55" stroke-width="8"/><circle cx="50" cy="50" r="44" fill="none" stroke="currentColor" stroke-width="8" pathLength="100" stroke-dasharray="${fraction*100} 100" stroke-linecap="${fraction?"round":"butt"}" transform="rotate(-90 50 50)"/></svg><strong class="num">${pct}%</strong><span>计划进度</span></span>`,"home-plan")
}
function dayHeading(){
    const stamp=day===0?`${dayLabel(day)} · 周${weekdays[today.getDay()]}`:dayAt(day).getFullYear()!==today.getFullYear()?dayAt(day).getFullYear()+"年":""
    const date=button("calendar",`<b>${day===0?"今天":dayLabel(day)}</b>${icon("down",13)}<span class="sub">${stamp}</span>`,"flex","选择日期，"+dayKey(day))
    return `<div class="between day-bar">${date}${day?button("today","回到今天","pill glass"):""}</div>`
}
function cardioResult(body){
    if(body.group===5)return {label:"超出研究年龄范围",short:"仅记录数值"}
    const means=groupMeans[body.sex], value=Math.round(body.vo2*100)
    const points=means.map(x=>Math.round(x*100))
    if(value>points[0])return {label:"高于各组均值"}
    if(value<points.at(-1))return {label:"低于各组均值"}
    const diffs=points.map(m=>Math.abs(m-value))
    const nearest=Math.min(...diffs)
    const a=diffs.indexOf(nearest)+1,b=diffs.lastIndexOf(nearest)+1
    if(a!==b)return {label:`与 ${ageGroups[a]}及 ${ageGroups[b]}组均值等距`,short:"介于两组之间"}
    return {label:`接近 ${ageGroups[a]}组均值`,short:`接近 ${ageGroups[a]}组`}
}
function assessmentCards(){
    const mood=moods[day], body=bodies[day]
    const feeling=mood!=null?faces[mood]+" "+feelings[mood]:"记下心情"
    const comparison=body?.vo2?cardioResult(body):null
    const physical=comparison?(comparison.short||comparison.label):body?.energy!=null?"精力"+energyLabels[body.energy]:body?.recovery!=null?recoveryLabels[body.recovery]:"精力与体能年龄"
    const head=(id,t)=>`<span class="flex">${icon(id,19)}${t}${icon("right",12)}</span>`
    return `<div class="tiles assessments">${button("mood",head("mood","心情")+`<b>${feeling}</b>`,"card checkin",dayLabel(day)+"心情，"+feeling)}${button("body",head("body",body?.vo2?"心肺体能参考":"身体评估")+`<b>${physical}</b>`,"card checkin",dayLabel(day)+"身体评估，"+physical)}</div>`
}
function week() {
    return `<div class="week">${sequence(-7*Math.floor(-day/7),7).map(i=>{
        const d=dayAt(i)
        return button(`date:${i}`,`${weekdays[d.getDay()]}<span class="date-num">${d.getDate()}</span><i class="${hasEntry(i)?"done":""}"></i>`,"date "+(day===i?"active":""),dayLabel(i))
    }).join("")}</div>`
}
function macros(foods) {
    return `<div class="macros">${["p","c","f"].map((key,i)=>{
        const known=foods.filter(x=>x[key]!=null)
        const grams=known.length?(known.length===foods.length?"":"≥")+round1(val(known,x=>x[key]))+" g":"—"
        return `<div class="macro"><div class="dot-label"><i class="dot" style="background:${["#ff7959","#0ab278","#3097fd"][i]}"></i>${["蛋白质","碳水","脂肪"][i]}</div><b>${grams}</b></div>`
    }).join("")}</div>`
}
function hero() {
    const foods=foodsAt(day), eaten=energy(foods), plan=planAt(day), ref=budget(plan,day)
    const n=ref?ref.total-eaten:eaten
    const label=ref?(n>=0?"剩余热量":"超出参考"):"已记录热量"
    const sub=ref?`<p class="budget">已摄入 ${eaten} / ${ref.total}</p>${meter(eaten/ref.total)}`:`<p class="budget sub">${plan?.kg?"热量缺口已暂停":"仅统计已记录的饮食"}</p>`
    return `<div class="hero"><img class="bowl" alt="" src="${bowlPath}"><div class="hero-copy">
    ${button("energy",label+icon("info",15),"hero-title")}
    <div class="hero-count"><strong ${Math.abs(n)>=1000?'style="font-size:clamp(33px,11vw,48px)"':""}>${Math.abs(n)}</strong><span>千卡</span></div>${sub}</div>${macros(foods)}</div>`
}

function spark(d) {
    const points=sequence(d,7).filter(n=>records[n]!=null)
    if(points.length<2)return `<small>${latest(d)==null?"记下第一次称重":"再记一天看变化"}</small>`
    const values=points.map(n=>records[n])
    const low=Math.min(...values)-.12, high=Math.max(...values)+.1
    const coords=points.map(i=>[3+(i-d+6)*23.6,34-(records[i]-low)/(high-low)*33])
    let path=`M${coords[0].join(" ")}`
    coords.slice(1).forEach(([x,y],i)=>{
        const [px,py]=coords[i], offset=(x-px)*.43
        path+=` C${px+offset},${py} ${x-offset},${y} ${x},${y}`
    })
    const [x,y]=coords.at(-1)
    return `<svg viewBox="0 0 148 36" preserveAspectRatio="none" aria-hidden="true"><defs><linearGradient id="spark" x2="0" y2="1"><stop stop-color="#0cbb84" stop-opacity=".29"/><stop offset="1" stop-color="#0cbb84" stop-opacity="0"/></linearGradient></defs><path d="${path} L${x},36 H${coords[0][0]} Z" fill="url(#spark)"/><path d="${path}" fill="none" stroke="#12b581" stroke-width="2.8" stroke-linecap="round"/><circle cx="${x}" cy="${y}" r="3.4" fill="#0fb580"/></svg>`
}
function tiles() {
    const previous=latest(day), kg=records[previous]
    const values=sequence(day,7).map(d=>records[d]).filter(n=>n!=null)
    const delta=values.length>=2?round1(values.at(-1)-values[0]):null
    const detail=previous==null?"轻点记录":previous!==day?`最近 · ${dayLabel(previous)}`:delta==null?"已记录":`近 7 天 &nbsp; <span class="green">${delta>0?"+":""}${delta.toFixed(1)} kg</span>`
    const ml=val(water[day]||[],x=>x)
    const bars=Array.from({length:8},(_,i)=>`<span class="waterbar"><i style="height:${Math.max(0,Math.min(100,(ml/(waterGoal||2000)*8-i)*100))}%"></i></span>`).join("")
    const tile=(mode,title,color,ico,num,unit,visual,caption)=>button(mode,`<div class="between top" style="--color:${color}"><div class="flex"><span style="color:${color}">${icon(ico,17)}</span>${title}</div><div class="round">${icon("plus",15)}</div></div><div class="value">${num}<small>${unit}</small></div><div class="tile-visual">${visual}</div><div class="meta">${caption}</div>`,"tile card","记"+title)
    return `<div class="tiles">${tile("weight","体重","var(--green)","scale",kg?.toFixed(1)??"—","kg",spark(day),detail)}${tile("water","饮水","var(--blue)","water",ml,"ml",bars,waterGoal?`目标 ${waterGoal} ml`:"每格 250 ml")}</div>`
}
function mealList(compact) {
    return `<div class="list card">${types.map((type,t)=>{
        const group=entries(day).filter(m=>m.t===t), items=group.flatMap(m=>m.foods)
        const name=!items.length?"还没记录":compact?items.map(x=>x.name).join("、"):`${group.length} 条记录`
        const open=group.length===1?"edit:"+group[0].id:group.length&&compact?"tab:1":"meal:"+t
        const circle=`<span class="circle" style="--color:${["#f79b19","#fc7957","#8271dc","#10ac79"][t]}">${icon(["dawn","today","night","cup"][t])}</span>`
        const main=button(open,`${circle}<span class="body"><b>${type}</b><span class="sub">${esc(name)}</span></span>${items.length?`<span class="num">${energy(items)} 千卡</span>`:""}`,"row-main")
        const add=button("meal:"+t,`<span class="round">${icon("plus",17)}</span>`,"plus","添加"+type)
        const rows=compact?"":group.map(m=>button("edit:"+m.id,`<span class="ellipsis">${esc(m.foods.map(f=>f.name).join("、"))}<br><small>${m.time} &nbsp;${esc(m.note)}</small></span><strong style="margin-left:auto;white-space:nowrap">${energy(m.foods)} 千卡</strong>${icon("right",12)}`,"subrow")).join("")
        const plan=menu[menuKey(weekdayNow(),t)]
        const use=plan&&day===0&&!group.length?button("useMenu:"+t,icon("diary",16)+'<span class="ellipsis">'+esc(plan.foods.map(x=>x.name).join("、"))+'</span><b>按餐单记</b>',"use-menu"):""
        const last=!use&&!group.length&&previousMeal(t)
        const again=last?button("repeatMeal:"+t,icon("history",16)+'<span class="ellipsis">'+esc(last.foods.map(x=>x.name).join("、"))+'</span><b>同上次</b>'+icon("right",12),"use-menu repeat","同上次"+type+"，"+last.foods.map(x=>x.name).join("、")):""
        return `<div class="row">${main}${add}</div>`+use+again+rows
    }).join("")}</div>`
}
function habitCard(d) {
    const list=scheduled(d)
    if(!list.length)return ""
    const done=(checks[d]??[]).filter(i=>list.includes(i))
    return card(`<div class="between"><h3>${d?dayLabel(d):"今天"}的小事</h3><span class="sub">${done.length} / ${list.length}</span></div>`+
        list.map(i=>button(`habit:${d}:${i}`,`<span class="${done.includes(i)?"checked-text":""}">${habits[i]}</span><span class="check ${done.includes(i)?"checked":""}">${done.includes(i)?icon("check",16):""}</span>`,"subrow")).join(""))
}
function home() {
    return homePlan()+dayHeading()+week()+assessmentCards()+hero()+tiles()+`<section>${title("三餐与加餐",button("tab:1","全部"+icon("right",13),"link"))}${mealList(true)}</section>`+habitCard(day)
}
function journal() {
    const foods=foodsAt(day)
    const summary=`<div class="between"><div><div class="sub">已摄入 · ${entries(day).length} 条记录</div><div class="total">${energy(foods)} <span style="font-size:18px">千卡</span></div></div>${button("ai",icon("spark",18)+"智能记餐","pill")}</div>`
    return card(summary+`<div style="margin-top:14px;border-top:1px solid var(--line)">${macros(foods)}</div>`+(foods.some(f=>f.p==null||f.c==null||f.f==null)?`<small>≥ 表示已知合计，— 表示没有数据。</small>`:""))+title("三餐与加餐",button("menu",icon("calendar",16)+"每周餐单","link"))+mealList(false)+button("meal:auto",icon("plus")+"记一餐","primary")
}
function plot(series) {
    const values=series.map(x=>x.y)
    const low=metric?0:Math.floor(Math.min(...values)*2-1)/2
    const high=metric?Math.max(500,Math.ceil(Math.max(...values)/500)*500):Math.ceil(Math.max(...values)*2+1)/2
    const x=d=>12+(d+range-1)/(range-1)*260
    const y=v=>168-150*(v-low)/(high-low)
    const coords=series.map(p=>`${x(p.d)},${y(p.y)}`)
    let out=`<svg id="plot" class="plot" viewBox="0 0 327 203" role="img" aria-label="${metric?"已记录摄入":"体重"}走势图，选择日期查看数值">`
    for(let i=0;i<5;i++){
        const yy=18+i*37.5
        out+=`<line x1="6" x2="279" y1="${yy}" y2="${yy}" stroke-dasharray="3,3"/><text x="321" text-anchor="end" y="${yy+3}">${round1(high-i*(high-low)/4)}</text>`
    }
    if(!metric){
        out+=`<defs><linearGradient id="area" x2="0" y2="1"><stop stop-color="#14bf87" stop-opacity=".19"/><stop offset="1" stop-color="#14bf87" stop-opacity=".01"/></linearGradient></defs><polygon points="${x(series[0].d)},168 ${coords.join(" ")} ${x(series.at(-1).d)},168" fill="url(#area)"/><polyline points="${coords.join(" ")}" fill="none" stroke="#11ad7c" stroke-width="2.7" stroke-linejoin="round"/>`
    }
    series.forEach(p=>{
        const w=190/range
        out+=metric?`<rect x="${x(p.d)-w/2}" y="${y(p.y)}" width="${w}" height="${168-y(p.y)}" rx="${Math.min(5,w/2)}" fill="#ffce2c"/>`:`<circle cx="${x(p.d)}" cy="${y(p.y)}" r="${selected===p.d?4.7:range===7?3.8:2.5}" fill="#0dad79" stroke="white" stroke-width="1"/>`
    })
    for(let i=0;i<4;i++){
        const d=1-range+Math.round((range-1)*i/3)
        out+=`<text x="${x(d)}" y="192" text-anchor="middle">${dayAt(d).getMonth()+1}/${dayAt(d).getDate()}</text>`
    }
    if(selected!=null)out+=`<line x1="${x(selected)}" x2="${x(selected)}" y1="8" y2="172" style="stroke:var(--muted)" stroke-dasharray="3 3"/>`
    return out+"</svg>"
}
function weeklySummary(){
    const readings=end=>sequence(end,7).map(d=>records[d]).filter(x=>x!=null)
    const a=readings(0), b=readings(-7)
    if(metric||selected!=null||a.length<2||b.length<2)return ""
    const change=round1(val(a,x=>x)/a.length-val(b,x=>x)/b.length)
    const value=change===0?"持平":(change>0?"+":"")+change.toFixed(1)+" kg"
    return `<div class="week-average"><div class="between"><b>近 7 天均重变化</b><b>${value}</b></div><small>近 7 天称重 ${a.length} 天，与前 7 天的 ${b.length} 次称重比较。</small></div>`
}
function trends() {
    const days=sequence(0,range)
    const w=days.filter(d=>records[d]!=null).map(d=>({d,y:records[d]}))
    const m=days.filter(d=>entries(d).length).map(d=>({d,y:energy(foodsAt(d))}))
    const mean=a=>a.length ? val(a,p=>p.y)/a.length:null
    const series=metric?m:w
    const avg=mean(m)==null?"—":`${Math.round(mean(m))} 千卡`
    const difference=w.length<2?null:round1(w.at(-1).y-w[0].y)
    const caption=selected!=null?dayLabel(selected):metric?"日均已记录摄入":"最近称重"
    const point=series.find(x=>x.d===selected)
    const value=selected!=null?(point?point.y+(metric?" 千卡":" kg"):"未记录"):metric?avg:w.length?w.at(-1).y.toFixed(1)+" kg":"—"
    const tabs=`<div class="tabs">${[7,30,90].map(i=>button("range:"+i,`近 ${i} 天`,range===i?"on":"")).join("")}</div>`
    const graph=`<div class="between"><div><p class="sub">${caption}</p><strong class="total" style="font-size:25px">${value}</strong></div><div class="tabs mini">${button("metric:0","体重",metric?"":"on")}${button("metric:1","摄入",metric?"on":"")}</div></div>`+
       (series.length?plot(series):`<div class="empty">这段时间还没有记录${button(metric?"meal:auto":"weight",metric?"记一餐":"记体重","primary")}</div>`)+
       (selected==null?weeklySummary():button("history:"+selected,"查看"+dayLabel(selected)+"的记录"+icon("right",16),"link"))+
       (series.length?`<p class="hint">${metric?"仅统计有饮食记录的日期。漏记的餐食会影响结果。":"点按或拖动查看每天的数值。圆点代表实际称重，连线只表示走势。"}</p>`:"")
    const stats=card(row("首末称重变化",difference==null?"需至少两天称重":(difference>0?"+":"")+difference.toFixed(1)+" kg")+row(`平均体重 · ${w.length} 天`,w.length?mean(w).toFixed(1)+" kg":"—")+row(`日均已记录摄入 · ${m.length} 天`,avg))
    const present=days.filter(hasEntry).reverse()
    const list=present.slice(0,allRows?range:7).map(d=>{
        const status=[feelings[moods[d]],bodies[d]?"身体评估":""].filter(Boolean).join(" · ")
        return button("history:"+d,`<span>${dayLabel(d)}${status?`<small class="history-note">${status}</small>`:""}</span><span style="margin-left:auto">${records[d]!=null?records[d].toFixed(1)+" kg":"—"}</span><span style="min-width:65px;text-align:right">${entries(d).length?energy(foodsAt(d))+" 千卡":"—"}</span>${icon("right",14)}`,"subrow")
    }).join("")
    return tabs+card(graph)+stats+(list?`<section>${title("逐日记录",present.length>7?button("all",allRows?"收起":`全部 ${present.length} 天`,"link"):"")}<div class="card list">${list}</div></section>`:"")
}
function menuLink(){
    return button("menu",icon("calendar",20)+'<div><h3>每周餐单</h3><small>提前安排常吃的一餐，当天核对后再记入。</small></div>'+icon("right",15),"card menu-link")
}
function planView() {
    const p=planAt(0)
    if(!p?.kg)return `<section class="card empty"><img src="${bowlPath}" alt="" width="165"><h2>先定一个小目标</h2><p class="hint">选一个想达到的体重，给自己几周时间。Poise 会估算每日参考热量，也能帮你记住想坚持的小事。</p>${button("plan","制定减重计划","primary")}<p class="hint">也可以直接开始记录体重和饮食。</p></section>`+menuLink()
    const dateOfWeight=latest(0), measured=dateOfWeight>=p.start
    const current=measured?records[dateOfWeight]:p.kg
    const ref=budget(p,0)
    const top=`<section class="card stack plan-hero"><div class="between"><b class="flex">${icon("flag",17)}阶段目标</b><b>${ref?"第 "+(1-p.start)+" 天":reached(p,0)?"已到目标":"去复盘"}</b></div>
     <div class="between"><div><strong class="value">${p.goal.toFixed(1)}</strong> kg</div><b>${reached(p,0)?"本周期已达成":"还有 "+(current-p.goal).toFixed(1)+" kg"}</b></div>
    ${meter(reached(p,0)?1:(p.kg-current)/(p.kg-p.goal))}<div class="between" style="font-size:14px"><span>起点 ${p.kg.toFixed(1)} kg</span><span>${measured?"最近 "+current.toFixed(1)+" kg":"本期暂无称重"}</span></div></section>`
    const walk=p.habits.includes(2)?card(`<h3>每周散步安排</h3><div class="between" style="gap:3px;margin-top:12px">${[..."一二三四五六日"].map((k,i)=>`<span class="weekday ${p.walk.includes(i)?"walk":""}">${k}</span>`).join("")}</div>`):""
    return top+card(row("计划周期",p.weeks+" 周")+row("复盘日期",dayLabel(p.start+p.weeks*7))+row("日常活动",levels[p.level])+row("基础参考",ref?ref.total+" 千卡 / 天":"已暂停")+`<p class="hint">体重达到目标或周期结束后，暂停显示热量缺口。</p>`)+habitCard(0)+walk+button("plan","调整计划","primary")+button("pause","结束计划，保留日记","danger")+menuLink()
}
function render(reset=false) {
    $("page").innerHTML=header()+(tab===1?week():"")+[home,journal,trends,planView][tab]()
    $("dock").innerHTML=`<div class="dock-inner glass">${pages.map((name,i)=>button("tab:"+i,icon(["today","diary","trend","flag"][i],21)+name,"tab "+(i===tab?"chosen":""))).join("")}</div>`+button("quick",icon("plus",30),"add","快速记录")
    $("dock").querySelector(".chosen").setAttribute("aria-current","page")
    document.querySelector(".week .date.active")?.setAttribute("aria-pressed","true")
    for(const item of document.querySelectorAll("#page [data-do^='habit:']"))item.setAttribute("aria-pressed",String(!!item.querySelector(".checked")))
    for(const item of document.querySelectorAll("#page .tabs button"))item.setAttribute("aria-pressed",String(item.classList.contains("on")))
    if(reset){$("scroll").scrollTop=0;$("page").classList.remove("enter");void $("page").offsetWidth;$("page").classList.add("enter")}
}

const pantry = [["米饭（熟）",116],["馒头",223],["鸡蛋",139,13.1,8.6,2.4],["全脂鲜牛奶",65,3.3,3.6,4.9],["酸奶",70,3.2,1.9,10],["鲜玉米",112,4,1.2,22.8],["土豆",81,2.6,0.2,17.8],["红薯",61,0.7,0.2,15.3],["瘦猪肉",143,20.3,6.2,1.5],["牛肉（烤、瘦）",113,21.3,2.5,1.3],["带鱼",108,17.6,4.2,0],["海虾",79,16.8,0.6,1.5],["南豆腐",87,5.7,5.8,3.9],["豆腐干",197,14.9,11.3,9.6],["西红柿",23,1.1,0.2,4.9],["胡萝卜",32,1,0.2,8.1],["香菇",26,2.2,0.3,5.2],["小白菜",14,1.4,0.3,2.4],["苹果",53,0.4,0.2,13.7],["香蕉",93,1.4,0.2,22],["草莓",32,1,0.2,7.1],["橙子",48,0.8,0.2,11.1],["腰果",615,24,50.9,20.4],["花生仁（生）",574,24.8,44.3,21.7]]

const levels = ["久坐为主","轻度活动","中度活动","高强度体力"]
const field = (label,key,value,options='') => `<label class="field">${label}<input name="${key}" value="${esc(value)}" ${options}></label>`
const number = (label,key,value,low,high,step=1) => field(label,key,value,`type="number" step="${step}" min="${low}" max="${high}" required inputmode="decimal"`)
const select = (label,key,options,index) => `<label class="field">${label}<select name="${key}">${options.map((v,i)=>`<option value="${i}" ${i===index?"selected":""}>${v}</option>`).join("")}</select></label>`
const submit = label => `<button class="primary" type="submit">${label}</button>`
const controls = () => Object.fromEntries(new FormData($("editor")))
let onSubmit, lastFocus, returnTo="close", editDay=0
function toast(text) {
    $("toast").textContent=text
    $("toast").classList.add("show")
    clearTimeout(toastTimer)
    toastTimer=setTimeout(()=>$("toast").classList.remove("show"),2400)
}
function show(name,content,submitter=null,back="close") {
    if($("shade").hidden)lastFocus=document.activeElement
    $("shade").hidden=false
    $("dock").inert=$("scroll").inert=true
    $("sheet").innerHTML=`<div class="sheet-head"><h2 id="sheetTitle">${name}</h2>${button(back,icon("close",18),"close-btn","关闭")}</div><form id="editor">${content}</form>`
    for(const item of $("sheet").querySelectorAll(".tabs button, .week button"))item.setAttribute("aria-pressed",String(item.matches(".on, .active")))
    $("sheet").scrollTop=0
    $("sheet").focus({preventScroll:true})
    returnTo=back
    onSubmit=submitter
}
function hide() {
    $("shade").hidden=true
    $("sheet").replaceChildren()
    $("dock").inert=$("scroll").inert=false
    if(lastFocus?.isConnected)lastFocus.focus({preventScroll:true})
    returnTo="close"
    onSubmit=null
}
function commit(text,reset=false) { hide();render(reset);if(text)toast(text) }
function moodForm(){
    const options=feelings.map((name,i)=>button("feel:"+i,`<span aria-hidden="true">${faces[i]}</span>${name}`,"feeling"+(moods[day]===i?" picked":""),name)).join("")
    show("记录心情",`<p class="sub">${dayKey(day)} · 星期${weekdays[dayAt(day).getDay()]}</p><h3>${day===0?"今天":"这天"}心情怎么样？</h3><div class="mood-options">${options}</div><p class="hint">点选即保存，每天保留一个心情。刷新预览后重置。</p>`+(moods[day]!=null?button("removeMood","删除这天的心情","danger"):""))
    for(const el of document.querySelectorAll(".feeling"))el.setAttribute("aria-pressed",String(el.classList.contains("picked")))
}
function comparisonPanel(value){
    const group=value.group,means=groupMeans[value.sex]
    const summary=group===5?"研究仅覆盖 20–59 岁。可保存数值，不作年龄段比较。":`你所在的 ${ageGroups[group]}${value.sex===1?"女":"男"}性组均值为 ${means[group-1].toFixed(1)} mL/kg/min。`
    const table=group===5?"":means.map((m,i)=>row(ageGroups[i+1],m.toFixed(1)+" mL/kg/min")).join("")
    const outside=means&&(value.vo2>means[0]||value.vo2<means.at(-1))
    return `<h3>${cardioResult(value).label}</h3><p>${summary}</p>${outside?'<p class="hint">数值超出四组均值的范围，无法据此推算更年轻或更年长的年龄。</p>':""}<p class="hint">仅比较心肺体能，不能推算生物年龄或用于诊断。</p>
        <details><summary>对照依据</summary>${table}<p class="hint">按录入值与中国成人跑台研究中同性别各年龄组的峰值摄氧量均值比较，显示差值最小的组。超出均值范围时不外推。不同年龄段数值有重叠，手表估算与跑台实测方法不同。Huang 等，2024，PMID 38488145。</p></details>`
}
let bodyDraft
function bodyForm(restoring=false){
    const saved=bodies[day]
    if(!restoring)bodyDraft={energy:saved?.energy??null,recovery:saved?.recovery??null,vo2:saved?.vo2??"",group:saved?.group??0,sex:saved?.sex??0}
    const chips=(name,key,choices)=>`<h3>${name}</h3><div class="body-options" role="group" aria-label="${name}">${choices.map((title,i)=>button("pick:"+key+":"+i,title,"assess-option",name+"，"+title)).join("")}</div>`
    const content=`<p class="sub">${dayKey(day)} · 星期${weekdays[dayAt(day).getDay()]}</p>
        <section class="panel stack">${chips("精力","energy",energyLabels)}${chips("恢复感","recovery",recoveryLabels)}<p class="hint">按这天的感受选择，点已选项可取消。可以只记一项，不需要设备或减重计划。</p></section>
        <section class="panel stack"><h3>心肺体能年龄参考（可选）</h3>
        <label class="oxygen-field"><b>最大摄氧量 VO₂max</b><span class="flex"><input name="vo2" type="text" inputmode="decimal" placeholder="留空可跳过" maxlength="12" value="${esc(bodyDraft.vo2)}" autocomplete="off"><small>mL/kg/min</small></span></label>
        <div id="cardioGroup">${select("测量时年龄","group",ageGroups,bodyDraft.group)}<div id="cardioSex">${select("参考性别组","sex",["请选择","女","男"],bodyDraft.sex)}</div></div>
        <p class="hint" id="cardioIssue" role="status"></p>
        <p class="hint">手动填入已有的 VO₂max（mL/kg/min）。可在「健康 → 浏览 → 心脏 → 有氧适能」查看。手表提供估算值。没有数据可留空，Poise 不会读取此项。</p></section>
        <section class="panel stack" aria-live="polite" id="cardioResult"></section>`+
        submit(saved?"保存修改":"保存评估")+(saved?button("removeBody","删除这天的身体评估","danger"):"")+
        `<p class="hint">预览仅使用本页内存，请用示例数据。评估不影响热量目标，心情和身体评估分别记录。</p>`
    show("身体评估",content,()=>{
        const value=refreshBody()
        if(!value)return
        const save=()=>{bodies[day]=value;commit("已保存身体评估")}
        if(saved)ask("更新"+dayLabel(day)+"的身体评估？","将替换这天的评估，已清空的项目也会移除。",save,"restoreBody")
        else save()
    })
    $("editor").oninput=refreshBody
    refreshBody()
}
function refreshBody(){
    const fields=controls()
    const raw=fields.vo2.trim().replace(",",".")
    const group=+fields.group,sex=+fields.sex
    Object.assign(bodyDraft,{vo2:fields.vo2,group,sex})
    const {energy,recovery}=bodyDraft
    for(const el of document.querySelectorAll(".assess-option")){
        const [,key,i]=el.dataset.do.split(":")
        el.setAttribute("aria-pressed",String(bodyDraft[key]===+i))
    }
    $("cardioGroup").hidden=!raw
    $("cardioSex").hidden=group===5
    let issue=""
    const vo2=Number(raw)
    if(raw){
        if(!/^\d+\.?\d*$/.test(raw)||vo2<1||vo2>100||Math.round(vo2*100)/100!==vo2)issue="请核对单位，填写 1 至 100 的数值，最多两位小数。"
        else if(!group)issue="请选择测量时的年龄段。"
        else if(group!==5&&!sex)issue="请选择用于比较的性别组。"
    }
    $("cardioIssue").textContent=issue
    $("cardioIssue").hidden=!issue
    const value={energy,recovery,vo2:raw?vo2:null,group:raw?group:0,sex:raw&&group!==5?sex:0}
    const old=bodies[day]
    const same=!!old&&energy===(old.energy??null)&&recovery===(old.recovery??null)&&value.vo2===(old.vo2??null)&&value.group===(old.group??0)&&value.sex===(old.sex??0)
    $("cardioResult").hidden=!!issue||!raw
    $("cardioResult").innerHTML=issue||!raw?"":comparisonPanel(value)
    const disabled=!!issue||same||(!raw&&energy==null&&recovery==null)
    $("editor").querySelector('[type="submit"]').disabled=disabled
    return disabled?null:value
}
function ask(label,desc,handler,cancel="close"){
    show(label,`<p class="hint">${esc(desc)}</p>`+submit("确认")+button(cancel,"取消","secondary"),handler,cancel)
}
function quick(){
    show("记录 "+dayLabel(tab>1?0:day),[["meal:auto","记一餐","diary"],["ai","智能记餐 · 照片或文字","spark"],["weight","记体重","scale"],["water","记饮水","water"]].map(([action,label,id])=>button(action,icon(id)+`<b>${label}</b><span style="margin-left:auto">${icon("right",16)}</span>`,"row panel")).join(""))
}
function weightForm(d) {
    editDay=d
    const start=records[d]??""
    const before=latest(d)
    const existing=records[d]!=null
    const label=existing?`原记录 ${start.toFixed(1)} kg · 每天保留一个值`:"记录到 0.1 kg，可随时修改"
    const content=card(field("称重日期","date",dayKey(d),`type="date" min="1970-01-02" max="${dayKey(0)}" required`))+
        `<div class="panel empty"><div><input class="big-input" type="number" value="${start}" name="kg" placeholder="0.0" min="15" max="500" step="0.1" inputmode="decimal" aria-label="体重，公斤" required> kg</div><div class="flex">${button("nudge:-1",icon("minus"),"icon-btn glass","减 0.1 公斤")}<span class="sub">0.1 kg</span>${button("nudge:1",icon("plus"),"icon-btn glass","加 0.1 公斤")}</div><p class="hint">${label}</p>${!existing&&before!=null?button("lastkg",`沿用 ${dayLabel(before)}的 ${records[before].toFixed(1)} kg`,"link"):""}</div>`+
        submit("保存体重")+(existing?button("deleteKg","删除这天的体重","danger"):"")
    show("记体重",content,form=>{
        const kg=Number(form.kg)
        const save=()=>{records[d]=kg;if(tab<2)day=d;commit("体重已更新")}
        if(existing&&start!==kg)ask("更新当天体重？",`${dayLabel(d)} · ${start} kg → ${kg} kg`,save,"backKg")
        else save()
    })
    $("editor").elements.date.onchange=e=>{
        const n=dateIndex(e.target.value)
        if(Number.isFinite(n)&&n<=0&&e.target.checkValidity())weightForm(n)
    }
}
function waterForm(d) {
    editDay=d
    const list=water[d]||[]
    const preset=[150,250,350,500].map(ml=>button("cup:"+ml,String(ml),"chip "+(ml===250?"sel":""))).join("")
    show("记饮水",card(row(dayLabel(d),val(list,x=>x)+" ml")+`<div class="wrap" style="margin:10px 0">${preset}</div>`+number("这次喝了 · ml","ml",250,1,3000))+
         submit("记下这杯")+card(number("每日目标 · ml","waterGoal",waterGoal,0,6000,100)+`<p class="hint">0 为不设置目标，可按自己的需要填写。</p>`+button("setWater","只保存目标","link"))+
         (list.length?`<h3>当天记录</h3><div class="card list">${list.map((n,i)=>`<div class="line"><span class="flex">${icon("water",17)} ${n} ml</span>${button("dropCup:"+i,"删除","danger-text")}</div>`).reverse().join("")}</div>`:""),
         f=>{waterGoal=+f.waterGoal;water[d]=list.concat(+f.ml);commit("已记录 "+f.ml+" ml")})
}
function openMenu(index=weekdayNow()){
    templateDay=null
    menuDay=index
    const days=[..."一二三四五六日"].map((name,i)=>button("menuDay:"+i,name,"date "+(i===index?"active":""),"周"+name)).join("")
    const list=types.map((name,i)=>{
        const slot=menu[menuKey(index,i)]
        const desc=slot?esc(slot.foods.map(f=>f.name).join("、")):"点按安排"
        return button("editMenu:"+i,`<div class="ellipsis"><b>${name}</b><br><small>${desc}</small></div>`+icon(slot?"right":"plus",18),"subrow")
    }).join("")
    show("每周餐单",'<p class="hint">把常吃的一餐安排到每周固定的一天。当天可以修改份量，确认后才计入摄入。</p><div class="week">'+days+'</div>'+card(list)+'<p class="hint">支持从常用食物里复用最近整餐。调整餐单不会修改过去的日记，也不会自动重复记餐。</p>')
}
function openMeal(t,id=null,ai=false,mode="record") {
    sourceID=id
    const d=tab<2?day:0
    const now=new Date(), hour=now.getHours()
    const kind=t==="auto"?(hour>=5&&hour<11?0:hour>=11&&hour<15?1:hour>=17&&hour<21?2:3):Number(t)
    draft=id?structuredClone(meals.find(m=>m.id===id)):{id:nextID++,day:d,t:kind,time:d?["08:00","12:00","18:00","15:30"][kind]:zero(hour)+":"+zero(now.getMinutes()),foods:[mealItem("","","")],note:""}
    templateDay=mode==="template"?menuDay:null
    if(mode==="template"){
        const slot=menu[menuKey(menuDay,kind)]
        sourceID=slot?.id??null
        if(slot)draft=structuredClone(slot)
    }else if(mode==="planned"){
        const plan=menu[menuKey(weekdayNow(),kind)]
        draft={...structuredClone(plan),day:d,id:draft.id,time:draft.time,menuID:plan.id}
    }else if(mode==="repeat"){
        const prior=previousMeal(kind)
        if(!prior||entries(d).some(m=>m.t===kind))return
        draft.foods=structuredClone(prior.foods)
        draft.repeated=true
    }
    for(const item of draft.foods)if(item.name)item.original={...item}
    if(ai)recognition()
    else mealForm()
}
const aiGramExample="熟米饭 150 克，鸡蛋 50 克"
const demoProviders=[
    {title:"千问 · 北京",host:"dashscope.aliyuncs.com/compatible-mode/v1",text:"qwen-plus",photo:"qwen3-vl-plus"},
    {title:"DeepSeek",host:"api.deepseek.com",text:"deepseek-flash",photo:"deepseek-flash"}
]
let smart, demoSaved=null, demoTrial, trialTimer
function previousMeal(t){
    return meals.filter(m=>m.day<day&&m.t===t).sort((a,b)=>b.day-a.day||b.time.localeCompare(a.time))[0]
}
function foodByWeight(ingredient,grams){
    const [name,kcal,p,f,c]=ingredient
    const scale=x=>x==null?null:Math.round(x*grams/10)/10
    return mealItem(name,grams+" 克",scale(kcal),scale(p),scale(c),scale(f))
}
function foodMatches(raw){
    if(!raw.trim()||raw.length>2000)return null
    const list=raw.trim().toLowerCase().replaceAll("牛肉（烤、瘦）","烤瘦牛肉").split(/[，,、;；+\n＋]/)
    const names={"米饭":"米饭（熟）","熟米饭":"米饭（熟）","白米饭":"米饭（熟）","米饭(熟)":"米饭（熟）","番茄":"西红柿","烤瘦牛肉":"牛肉（烤、瘦）"}
    if(list.length>40)return null
    const foods=[]
    for(const part of list){
        const text=part.trim(), grams=text.match(/([0-9]+(?:\.[0-9]{1,2})?)\s*(?:克|g)/)
        if(!grams||grams.index!==0&&grams.index+grams[0].length!==text.length||grams[1].length>12||+grams[1]<1||+grams[1]>3000)return null
        const key=text.replace(grams[0],"").trim(), match=pantry.find(x=>x[0]===(names[key]||key))
        if(!match)return null
        const item=foodByWeight(match,Number(grams[1]))
        if(item.kcal>10000||[item.p,item.f,item.c].some(x=>x>2000))return null
        foods.push(item)
    }
    return val(foods,f=>f.kcal)<=20000?foods:null
}
function recognition(resume=false){
    if(!resume)smart={text:"",photo:false,cloud:false}
    const context=templateDay==null?(draft.day===0?"今天":dayKey(draft.day)):"每周"+"一二三四五六日"[templateDay]
    const method=button("method:0","本机",smart.cloud?"":"on")+button("method:1","自己的 API",smart.cloud?"on":"")
    show("智能记餐",`<div class="between"><div class="flex caption">${icon("calendar",16)}${context} · ${types[draft.t]}</div>
        ${button("configure:meal",icon("settings",16)+"识别设置","link")}</div>
        <div class="tabs">${method}</div><section class="panel ai-input">
        <div class="between"><h3><label for="mealText">吃了什么？</label></h3>${button("aiExample","填入示例","link")}</div>
        <textarea id="mealText" rows="2" maxlength="2000" placeholder="例如熟米饭 150 克，鸡蛋 50 克">${esc(smart.text)}</textarea>
        <div class="between ai-photo">${smart.photo?`<img src="${bowlPath}" alt="示例餐碗">${button("aiPhoto","移除示例图","link danger-text")}`:
            (smart.cloud?"":button("aiLibrary",icon("search",16)+"查食物表","secondary"))+button("aiPhoto",icon("camera",18)+"示例照片","secondary")}</div>
        </section><div id="aiDetails" aria-live="polite"></div><div id="aiNext"></div>
        <p class="hint">先生成草稿，核对后再保存。预览只在此页换算克数或展示示例，不访问相机和网络。</p>`+
        button("leaveAI","返回手动填写","secondary"),null,"leaveAI")
    $("mealText").oninput=e=>{smart.text=e.target.value;updateRecognition()}
    updateRecognition()
}
function updateRecognition(){
    const {text,photo,cloud}=smart, matched=photo?null:foodMatches(text)
    const canPreview=matched||photo&&(!text.trim()||text.trim()==="三文鱼杂粮饭一碗")
    const provider=demoProviders[demoSaved]
    let detail, action
    if(cloud){
        detail=`<h3 class="flex">${icon("cloud",19)}自己的 API</h3><p class="hint">${provider?provider.title+" · "+(photo?provider.photo:provider.text):"请先在识别设置中选择服务示例。"}</p>${button("configure:meal","配置或测试 API","link")}`
        action=provider?button("reviewAI","预览要发送的内容","primary"):button("configure:meal","打开识别设置","primary")
    }else if(matched){
        detail=`<h3 class="flex">${icon("scale",18)}食物表换算 · 不联网</h3>${matched.map(f=>row(esc(f.name)+" "+f.portion,f.kcal+" 千卡")).join("")}
            <div class="line"><strong>合计</strong><strong>${energy(matched)} 千卡</strong></div>
            <p class="hint">按可食重量换算，另加的油和调味料需单独记录。</p>`
        action=button("useAI",icon("plus",18)+"加入用餐草稿","primary")
    }else{
        detail=`<h3 class="flex">${icon("spark",19)}Apple 智能 · 本机估算</h3>
            <p class="hint">支持的 iPhone 可直接处理文字和照片。网页预览仅展示示例结果。</p>`
        action=button("useAI","在本机估算 · 演示","primary")
    }
    if(!canPreview&&(text.trim()||photo))detail+='<p class="hint ai-warning">预览未匹配整餐。请给每项食物标明克数，或单独试用示例照片。</p>'
    $("aiDetails").innerHTML='<section class="panel ai-details">'+detail+'</section>'
    $("aiNext").innerHTML=action
    $("aiNext").querySelector("button").disabled=!canPreview&&(!cloud||!!provider)
    $("editor").querySelector('[data-do="aiExample"]').hidden=!!(text||photo)
}
function reviewExample(){
    const provider=demoProviders[demoSaved]
    if(!provider||!smart.cloud)return
    show("发送前确认",`<section class="panel ai-details"><h3>发送到 · 预览</h3>
        <p class="endpoint">https://${provider.host}/chat/completions</p>${row("模型",smart.photo?provider.photo:provider.text)}</section>
        <section class="panel ai-details"><h3>本次发送内容</h3>
        ${smart.photo?`<img src="${bowlPath}" alt="示例餐碗" width="120">`:""}
        ${smart.text?`<p class="ai-desc">${esc(smart.text)}</p>`:""}</section>
        <p class="hint">此处只演示。真机确认后还将发送估算指令并使用密钥认证，服务商可能收费。不附加身体档案、心情、活动能量或日记。</p>`+
        button("useAI","查看示例估算 · 不联网","primary")+button("resumeAI","返回修改","secondary"),null,"resumeAI")
}
function useRecognition(){
    const items=smart.photo?[mealItem("三文鱼杂粮饭","1 碗",668,42.5,83.8,18.3)]:foodMatches(smart.text)
    if(!items)return
    const label=smart.cloud?"接口演示":smart.photo?"本机演示":"按克数换算"
    appendFood(items,label)
}
function showConfig(from){
    demoTrial={from,index:demoSaved??0,invalid:false,results:{},active:""}
    configForm()
}
function configForm(preserve=false){
    const {index,from,active,results,invalid}=demoTrial
    const pos=preserve?$("sheet").scrollTop:0
    const provider=demoProviders[index]
    const trial=(id,label,info)=>{
        const running=id===active
        const feedback=running?"测试中…":results[id]||info
        return `<div class="trial"><div><b>${label}</b><small class="${results[id]?.startsWith("测试通过")?"green":results[id]?.startsWith("HTTP")?"danger-text":""}">${feedback}</small></div>${button(running?"demoStop":"demoTrial:"+id,running?"取消":"测试"+(id==="device"?"本机":id==="text"?"文字":"图片"),"chip")}</div>`
    }
    const local=id=>`<div class="trial">${button(active===id?"demoStop":"demoTrial:"+id,active===id?"取消":id==="device"?"本机文字":"本机图片","chip")}
        ${results[id]?`<small class="${results[id].startsWith("测试通过")?"green":""}">${results[id]}</small>`:""}</div>`
    const example=demoProviders.map((p,i)=>button("service:"+i,p.title,i===index?"on":"")).join("")
    show("识别设置",`<p class="hint demo-note">离线演示 · 无需密钥，不会发出请求</p>
        <section class="panel ai-details demo-device"><b>Apple 智能</b>${local("device")}${local("devicePhoto")}</section>
        <section class="panel ai-details"><h3>自己的 API</h3><div class="tabs">${example}</div>
        <p class="endpoint">https://${provider.host}/chat/completions</p>
        <div class="demo-models"><div><small>文本模型</small><b>${provider.text}</b></div>
        <div><small>视觉模型</small><b>${provider.photo}</b></div></div>
        <div class="between ai-key"><span class="caption">API Key · ${invalid?"失效示例":"有效示例"}</span>${button("demoFail",invalid?"恢复有效":"模拟失效","link")}</div></section>
        <section class="panel ai-details"><h3>快速测试 API</h3>
        ${trial("text","文字","熟米饭 100 克")}${trial("photo","图片","内置餐碗示例图")}
        <p class="hint">真机每次只发送固定样例和估算指令，可能产生费用。通过后仍需自行核对份量。</p>
        </section>${button("saveDemo","使用此示例","primary")}`,null,"leaveConfig")
    if(active)for(const ctrl of $("editor").querySelectorAll("button"))ctrl.disabled=ctrl.dataset.do!=="demoStop"
    if(invalid)$("editor").querySelector('[data-do="saveDemo"]').disabled=true
    $("sheet").scrollTop=pos
}
function configExit(save){
    clearTimeout(trialTimer)
    const {index,from}=demoTrial
    if(save)demoSaved=index
    demoTrial=null
    if(from==="meal"){
        if(save)smart.cloud=true
        recognition(true)
    }else settings()
}
function startTrial(id){
    if(demoTrial.active)return
    demoTrial.active=id
    delete demoTrial.results[id]
    configForm(true)
    trialTimer=setTimeout(()=>{
        if(!demoTrial||demoTrial.active!==id)return
        demoTrial.active=""
        demoTrial.results[id]=demoTrial.invalid&&!id.startsWith("device")?"HTTP 401 · 请核对密钥":"测试通过 · 演示"
        configForm(true)
    },600)
}

function readDraft(){
    const f=controls()
    if(f.date)draft.day=dateIndex(f.date)
    if(f.kind!=null)draft.t=Number(f.kind)
    if(f.time)draft.time=f.time
    draft.note=f.note
    draft.foods.forEach((item,i)=>{
        for(const key of ["name","portion","p","c","f","kcal"]){
            const value=f[key+i]
            item[key]=(key==="name"||key==="portion")?value.trim():value===""?key==="kcal"?"":null:Number(value)
        }
    })
}
function appendFood(items,label=""){
    const rows=draft.foods.filter(x=>x.name||x.kcal!==""||x.portion||x.p!=null||x.c!=null||x.f!=null)
    if(rows.length+items.length>40){toast("每餐最多记录 40 项");return}
    if(label)draft.example=label
    draft.foods=rows.concat(items.map(item=>({...item,original:{...item}})))
    mealForm()
}
function mealForm(){
    const type=types.map((name,i)=>button("type:"+i,name,draft.t===i?"on":"")).join("")
    const foodRows=draft.foods.map((x,i)=>`<div class="panel">
    <div class="between"><input type="text" class="full" required maxlength="100" aria-label="食物名称" placeholder="食物名称" value="${esc(x.name)}" name="name${i}">${draft.foods.length>1?button(`rmFood:${i}`,icon("minus"),"close-btn danger-text","移除食物"):""}</div>
    ${field("份量",`portion${i}`,x.portion,'maxlength="100" placeholder="可选"')}
    ${number("热量 · 千卡",`kcal${i}`,x.kcal,0,10000,"any")}
    ${x.original?`<div style="margin:8px 0"><small>按原份量换算热量和营养素</small><div class="wrap" style="margin-top:6px">${[.5,1,1.5,2].map(n=>button("scaleFood:"+i+":"+n,n+"×","chip")).join("")}</div></div>`:""}
    <details><summary>营养素（克，可选）</summary><div class="triple">${["p","c","f"].map((n,k)=>`<label>${["蛋白质","碳水","脂肪"][k]}<input type="number" min="0" max="2000" step="any" inputmode="decimal" value="${x[n]??""}" name="${n+i}"></label>`).join("")}</div></details></div>`).join("")
    const ai=sourceID||draft.example?"":button("aiFromDraft",icon("spark",17)+"智能记餐","primary")
    const extras=draft.foods.length>=40?"":`<div class="${ai?"tiles":""}">${button("library",icon("search",16)+"常用食物","secondary")}${ai}</div>`
    const planning=templateDay!==null
    const heading=planning?"每周"+"一二三四五六日"[templateDay]+" · "+types[draft.t]:sourceID?"编辑用餐":draft.repeated?"核对上次餐食":draft.menuID?"核对今天这餐":"记一餐"
    const fields=planning?`<p class="hint">仅保存到餐单，不计入日记。</p>`:`<div class="tabs">${type}</div><input type="hidden" name="kind" value="${draft.t}">
    ${field("用餐日期","date",dayKey(draft.day),`type="date" min="1970-01-02" max="${dayKey(0)}" required`)}
    ${field("用餐时间","time",draft.time,'type="time" required')}`
    show(heading,`<div class="panel">${fields}${extras}</div>`+
    (draft.example?`<div class="panel"><b>核对估算 · ${esc(draft.example)}</b><p class="hint">核对份量和用油。调整倍数会同步换算热量和已有营养素。</p></div>`:"")+foodRows+
    (draft.foods.length>=40?"":button("plusFood",icon("plus",17)+"再加一种食物","secondary"))+
    `<input class="full" placeholder="备注（可选）" name="note" maxlength="500" value="${esc(draft.note)}">`+
    submit(planning?"保存到每周餐单":sourceID?"保存修改":"确认保存这餐")+(sourceID?button("deleteMeal",planning?"移出每周餐单":"删除这餐","danger"):""),
    ()=>{
        readDraft()
        if(!draft.foods.every(x=>x.name&&x.kcal!=="")||energy(draft.foods)>20000){toast("请检查各项名称、热量和总量");return}
        if(draft.day>0||!Number.isFinite(draft.day)){toast("请检查日期");return}
        if(!planning&&draft.day===0 && draft.time>new Date().toTimeString().slice(0,5)){toast("请检查用餐时间，暂不能记录未来的餐食");return}
        delete draft.repeated
        for(const item of draft.foods)delete item.original
        if(planning){
            menu[menuKey(templateDay,draft.t)]=structuredClone(draft)
            render()
            openMenu(menuDay)
            toast("已更新每周餐单")
            return
        }
        const prior=meals.find(m=>m.id===draft.id)
        if(draft.menuID&&(prior?(prior.day!==draft.day||prior.t!==draft.t):(draft.day!==0||menu[menuKey(weekdayNow(),draft.t)]?.id!==draft.menuID)))delete draft.menuID
        if(draft.menuID&&meals.some(m=>m.day===draft.day&&m.menuID===draft.menuID&&m.id!==draft.id)){toast("这天已按此餐单记录过");return}
        meals=meals.filter(m=>m.id!==draft.id).concat(draft)
        day=draft.day
        if(tab>1)tab=1
        commit("已保存"+types[draft.t]+" · "+energy(draft.foods)+" 千卡",true)
    },"cancelMeal")
}
function library(choosing=false){
    const seen=new Set(), combos=new Set()
    const source=choosing?[]:meals.slice().reverse()
    const full=source.filter(m=>{const name=m.foods.map(x=>x.name).join("、");return m.foods.length>1&&!combos.has(name)&&combos.add(name)}).slice(0,4)
    const recent=source.flatMap(meal=>meal.foods).filter(item=>!seen.has(item.name)&&seen.add(item.name)).slice(0,6)
    const items=(arr,fn)=>`<div class="panel">${arr.map(fn).join("")}</div>`
    show("常用食物",`<input type="search" name="search" class="full" placeholder="搜索食物" aria-label="搜索食物">`+
        (full.length?`<h3>最近整餐 · 仅复制食物与份量</h3>`+items(full,(m,i)=>button("combo:"+i,`<span class="ellipsis">${esc(m.foods.map(x=>x.name).join("、"))}</span><small style="white-space:nowrap">${energy(m.foods)} 千卡</small>`,"subrow")):"")+
        (recent.length?`<h3>最近添加 · 沿用上次份量</h3>`+items(recent,(f,i)=>button("reuse:"+i,`<span class="ellipsis">${esc(f.name)}</span><small style="white-space:nowrap">${f.kcal} 千卡</small>`,"subrow")):"")+
        `<h3>每 100 克可食部</h3>`+items(pantry,([name,kcal],i)=>button((choosing?"aiIngredient:":"ingredient:")+i,`<span>${name}</span><small>${kcal} 千卡</small>`,"subrow"))+
        `<p class="hint">单一食材估算，调料和用油另计。未找到时可返回手动填写。</p>`,null,choosing?"resumeAI":"backMeal")
    $("editor").elements.search.oninput=e=>{
        for(const el of $("editor").querySelectorAll(".subrow"))el.hidden=!el.textContent.includes(e.target.value.trim())
    }
    $("editor").querySelectorAll('[data-do^="combo:"]').forEach((el,i)=>{el.onclick=e=>{e.stopPropagation();appendFood(full[i].foods)}})
    $("editor").querySelectorAll('[data-do^="reuse:"]').forEach((el,i)=>{el.onclick=e=>{e.stopPropagation();appendFood([recent[i]])}})
}
function gramsForm(index,choosing=false) {
    const [name,kcal]=pantry[index]
    show(name,card(number("可食重量 · 克","grams",100,1,3000,"any")+row("本次估算",`<span id="scaled">${kcal}</span> 千卡`))+submit("加入这餐"),f1=>{
        const item=foodByWeight(pantry[index],Number(f1.grams))
        if(item.kcal>10000||[item.p,item.c,item.f].some(x=>x>2000)){toast("请核对克数");return}
        if(choosing){
            const updated=[smart.text.trim(),item.name+" "+item.portion].filter(Boolean).join("，")
            if(updated.length>2000){toast("请将描述缩短至 2000 字以内");return}
            smart.text=updated
            recognition(true)
        }else appendFood([item])
    },choosing?"aiLibrary":"libraryBack")
    $("editor").elements.grams.oninput=e=>$("scaled").textContent=round1(kcal*Number(e.target.value)/100)
}
let pendingPlan
function planEditor(saved=null){
    const p=saved??planAt(0), active=p?.kg, kg=saved?.kg??records[latest(0)]??active??""
    const chosen=active?p.habits:[0,2]
    const walk=active?p.walk:[0,2,4,6]
    show(active?"调整计划":"制定减重计划",`<div class="panel"><h3>身体资料 · 仅用于演示</h3>`+
        select("公式性别","sex",["请选择","女","男"],!active?0:p.sex==="女"?1:2)+number("年龄 · 岁","age",active?p.age:"",18,79)+
        number("身高 · cm","height",active?p.height:"",120,230,.1)+select("日常活动","level",levels,active?p.level:1)+
        `</div><div class="panel"><h3>阶段目标</h3>`+number("当前体重 · kg","kg",kg,30,350,.1)+number("目标体重 · kg","goal",active?p.goal:"",30,350,.1)+
        number("复盘周期 · 周","weeks",active?p.weeks:12,2,52)+`<p class="hint">启用时会同时更新今天的体重。</p></div>`+
        `<div class="panel stack"><label class="agree"><input name="eligible" required type="checkbox"><span>我已成年，且不在下列特殊情况中</span></label><p class="hint">孕期、哺乳期、有进食障碍史或需专业饮食指导，请只做记录并咨询专业人员。</p><div id="refPreview" class="hint"></div></div>`+
        `<div class="panel"><h3>想坚持的小事</h3>${habits.map((name,i)=>`<label class="field">${name}<input name="habit${i}" type="checkbox" ${chosen.includes(i)?"checked":""}></label>`).join("")}
         <p class="hint">散步安排</p><div class="between">${[..."一二三四五六日"].map((n,i)=>`<label style="text-align:center"><span>${n}</span><br><input name="dow${i}" type="checkbox" ${walk.includes(i)?"checked":""}></label>`).join("")}</div></div>`+
        submit("确认启用计划"),f=>{
            const [plan,error]=getPlan(f)
            if(error){toast(error);return}
            const save=()=>{
                schedule=schedule.filter(s=>s.start!==0).concat(plan)
                records[0]=plan.kg
                day=0
                commit("已更新计划和今天的体重",true)
            }
            if(planAt(0)?.kg||records[0]!=null&&records[0]!==plan.kg){
                pendingPlan=plan
                ask("从今天启用新计划？","今天的体重将记为 "+plan.kg+" kg。之前日期的记录保留。",save,"backPlan")
                return
            }
            save()
        })
    function getPlan(f){
        const plan={start:0,age:+f.age,height:+f.height,sex:+f.sex===1?"女":"男",level:+f.level,kg:+f.kg,goal:+f.goal,weeks:+f.weeks,habits:[0,1,2,3].filter(i=>f["habit"+i]),walk:[0,1,2,3,4,5,6].filter(i=>f["dow"+i])}
        let error=""
        if(!Number(f.sex)||![plan.kg,plan.goal,plan.age,plan.height,plan.weeks].every(n=>n>0))error="请完整填写身体资料和目标。"
        else if(plan.age<18||plan.age>79||!Number.isInteger(plan.age))error="自动计划适用于 18 至 79 岁成年人。"
        else if(plan.height<120||plan.height>230||plan.kg<30||plan.kg>350||plan.goal<30||plan.goal>350)error="请检查身高和体重单位。"
        else if(plan.weeks<2||plan.weeks>52||!Number.isInteger(plan.weeks))error="请选择 2 到 52 周的复盘周期。"
        else if(plan.kg<=plan.goal)error="目标体重需低于当前体重。"
        else if(plan.goal/(plan.height/100)**2<18.5)error="目标 BMI 低于 18.5，请调整目标。"
        else if((plan.kg-plan.goal)/plan.weeks>.900001)error="请延长周期或调整阶段目标。"
        else if(plan.habits.includes(2)&&!plan.walk.length)error="至少选一天散步，或关闭散步习惯。"
        else if(!f.eligible)error="确认适用范围后可预览计划。"
        else if(!budget(plan,0,true))error="这组参数不适合自动估算。可继续记录。"
        return [plan,error]
    }
    const preview=()=>{
        const [plan,error]=getPlan(controls())
        $("refPreview").textContent=error||"基础参考约 "+budget(plan,0,true).total+" 千卡 / 天 · "+dayLabel(plan.weeks*7)+"复盘"
    }
    $("editor").oninput=preview
    if(saved)$("editor").elements.eligible.checked=true
    preview()
}
function details(){
    const ref=budget(planAt(day),day), eaten=energy(foodsAt(day))
    show("热量详情",card(row(dayLabel(day)+"已摄入",eaten+" 千卡"))+
        (ref?card(row("估算静息消耗",ref.rest)+row("日常消耗（含静息）",ref.base)+row("额外活动","—")+row("计划调整","−"+ref.gap)+row("当日参考",ref.total+" 千卡")):`<p>这天没有启用热量缺口。</p>`)+
        `<p class="hint">营养素只合计已填写的项目。Poise 按起始资料估算静息消耗，结合活动系数与阶段目标给出参考值。预览不连接苹果健康。</p>
        <p class="hint">参考数字不能代替个人营养评估，复盘日也不代表承诺的达标时间。热量超出时无需跳餐补偿。</p>`)
}
function settings(){
    show("设置",`<section class="panel stack"><h2>Poise · 交互预览</h2><p class="hint">在这个页面可以试着记餐、称重、调整目标。所有输入只留在当前页面，刷新恢复示例。请勿填写真实健康隐私或密钥。</p></section>`+
        button("configure:settings",icon("spark",19)+"饮食识别与 API 测试","secondary")+
        card(`<h3>本机与第三方识别</h3><p class="hint">可按克数直接换算。支持的设备可用 Apple 智能，也可手动配置自己的 API。预览不读取苹果健康，不接受真实密钥。</p>`)+
        button("empty","体验空白日记","primary")+button("reset","恢复演示记录","secondary"))
}
function reset(empty){
    if(empty){meals=[];records={};water={};schedule=[];checks={};menu={};waterGoal=0;moods={};bodies={}}
    else sample()
    bodyDraft=demoSaved=smart=null
    tab=day=metric=0;selected=null;range=30;allRows=false
    commit(empty?"已切换到空白日记":"演示记录已恢复",true)
}
function dispatch(action){
    const [key,value,extra]=action.split(":")
    const n=Number(value)
    const d=tab<2?day:0
    switch(key){
        case "close": hide();break
        case "tab": tab=n;selected=null;render(true);break
        case "date": day=n;render();break
        case "today": day=0;render(true);break
        case "settings": settings();break
        case "empty": ask("切换到空白日记？","只会清空预览里的临时数据，随时可以恢复示例。",()=>reset(true),"settings");break
        case "reset": ask("恢复演示记录？","本页的临时修改会被替换。",()=>reset(false),"settings");break
        case "calendar":show("选择日期",field("日期","date",dayKey(day),`type="date" min="1970-01-02" max="${dayKey(0)}" required`)+submit("查看日记")+button("returnToday","回到今天","secondary"),data=>{day=dateIndex(data.date);commit("",true)});break
        case "returnToday":day=0;commit("",true);break
        case "energy":details();break
        case "mood":moodForm();break
        case "feel":moods[day]=n;commit("心情已记录");break
        case "removeMood":ask("删除"+dayLabel(day)+"的心情？","这天的身体评估会保留。",()=>{delete moods[day];commit("心情已删除")},"mood");break
        case "body":bodyForm();break
        case "restoreBody":bodyForm(true);break
        case "pick":bodyDraft[value]=bodyDraft[value]===+extra?null:+extra;refreshBody();break
        case "removeBody":ask("删除"+dayLabel(day)+"的身体评估？","这天的心情和其他日记会保留。",()=>{delete bodies[day];commit("已删除身体评估")},"restoreBody");break
        case "quick":quick();break
        case "weight":weightForm(d);break
        case "backKg":weightForm(editDay);break
        case "lastkg":$("editor").elements.kg.value=records[latest(editDay)];break
        case "nudge":{
            const field=$("editor").elements.kg
            const start=Number(field.value)||records[latest(editDay)]
            if(start!=null)field.value=Math.max(15,Math.min(500,start+n/10)).toFixed(1)
            else toast("请先填写体重")
            break
        }
        case "deleteKg":ask("删除这天的体重？",`${dayLabel(editDay)} · ${records[editDay]} kg`,()=>{delete records[editDay];commit("已删除")}, "backKg");break
        case "water":waterForm(d);break
        case "cup":$("editor").elements.ml.value=n;document.querySelectorAll(".chip").forEach(el=>el.classList.toggle("sel",el.dataset.do===action));break
        case "setWater":if($("editor").elements.waterGoal.reportValidity()){waterGoal=+controls().waterGoal;commit("已保存饮水目标")}break
        case "dropCup":ask("删除这杯饮水？",water[editDay][n]+" ml",()=>{water[editDay].splice(n,1);commit("已删除")}, "water");break
        case "menu":openMenu();break
        case "menuDay":openMenu(n);break
        case "editMenu":openMeal(value,null,false,"template");break
        case "useMenu":openMeal(value,null,false,"planned");break
        case "repeatMeal":openMeal(value,null,false,"repeat");break
        case "meal":openMeal(value);break
        case "edit":openMeal("auto",n);break
        case "type":$("editor").elements.kind.value=n;$("editor").querySelectorAll(".tabs button").forEach(el=>{el.classList.toggle("on",el.dataset.do===action);el.setAttribute("aria-pressed",String(el.dataset.do===action))});break
        case "backMeal":mealForm();break
        case "scaleFood":{
            readDraft()
            const row=draft.foods[n], original=row.original, factor=+extra
            if(!original||![.5,1,1.5,2].includes(factor))break
            row.portion=factor===1?original.portion:(original.portion||"原份量")+" × "+factor
            for(const key of ["kcal","p","c","f"])row[key]=original[key]===null?null:Math.round(original[key]*factor*100)/100
            const position=$("sheet").scrollTop
            mealForm()
            $("sheet").scrollTop=position
            break
        }
        case "plusFood":readDraft();draft.foods.push(mealItem("","",""));mealForm();$("sheet").scrollTop=$("sheet").scrollHeight;break
        case "rmFood":readDraft();draft.foods.splice(n,1);mealForm();break
        case "cancelMeal":{
            readDraft()
            const previous=sourceID?(templateDay!=null?menu[menuKey(templateDay,draft.t)]:meals.find(m=>m.id===sourceID)):null
            const plain=draft.foods.map(({original,...f})=>f)
            const changed=previous?JSON.stringify({...draft,foods:plain})!==JSON.stringify(previous):draft.note||plain.some(x=>x.name||x.portion||x.kcal!==""||x.p!=null||x.c!=null||x.f!=null)
            const close=()=>templateDay!=null?openMenu(menuDay):hide()
            if(changed)ask("放弃未保存的编辑？","本次输入不会保存。",close,"backMeal")
            else close()
            break
        }
        case "deleteMeal":{
            readDraft()
            if(templateDay!=null){
                ask("从每周餐单移除？","已记入日记的餐食会保留。",()=>{
                    delete menu[menuKey(templateDay,draft.t)]
                    render()
                    openMenu(menuDay)
                },"backMeal")
            }else ask("删除这餐？",draft.foods.map(f=>f.name).join("、"),()=>{meals=meals.filter(m=>m.id!==sourceID);commit("已删除这餐")},"backMeal")
            break
        }
        case "library":readDraft();library();break
        case "aiLibrary":library(true);break
        case "aiIngredient":gramsForm(n,true);break
        case "libraryBack":library();break
        case "ingredient":gramsForm(n);break
        case "ai":openMeal("auto",null,true);break
        case "aiFromDraft":readDraft();recognition();break
        case "aiExample":smart.text=aiGramExample;recognition(true);break
        case "aiPhoto":smart.photo=!smart.photo;recognition(true);break
        case "method":smart.cloud=!!n;recognition(true);break
        case "reviewAI":reviewExample();break
        case "resumeAI":recognition(true);break
        case "leaveAI":
            if(smart.photo||smart.text)ask("放弃这次估算？","清除这次输入，返回用餐草稿。",()=>mealForm(),"resumeAI")
            else mealForm()
            break
        case "configure":showConfig(value);break
        case "service":
            if(demoTrial.index!==n){
                demoTrial.index=n
                demoTrial.invalid=false
                demoTrial.results={device:demoTrial.results.device,devicePhoto:demoTrial.results.devicePhoto}
                configForm(true)
            }
            break
        case "demoFail":demoTrial.invalid=!demoTrial.invalid;demoTrial.results={device:demoTrial.results.device,devicePhoto:demoTrial.results.devicePhoto};configForm(true);break
        case "demoTrial":startTrial(value);break
        case "demoStop":
            clearTimeout(trialTimer)
            demoTrial.results[demoTrial.active]="已取消测试"
            demoTrial.active=""
            configForm(true)
            break
        case "saveDemo":configExit(true);break
        case "leaveConfig":configExit(false);break
        case "useAI":useRecognition();break
        case "range":range=n;selected=null;allRows=false;render();break
        case "metric":metric=n;selected=null;render();break
        case "all":allRows=!allRows;render();break
        case "history":day=n;tab=0;render(true);break
        case "plan":planEditor();break
        case "backPlan":planEditor(pendingPlan);break
        case "pause":ask("结束计划？","从今天起停止计算参考值，保留已记录的日记和打卡。",()=>{schedule=schedule.filter(p=>p.start<0).concat({start:0});commit("已结束计划")});break
        case "habit":{
            const h=Number(extra)
            const done=checks[n]||[]
            checks[n]=done.includes(h)?done.filter(i=>i!==h):done.concat(h)
            render()
            break
        }
    }
}
document.addEventListener("click",e=>{
    const btn=e.target.closest("[data-do]")
    if(btn&&!btn.disabled)dispatch(btn.dataset.do)
    else if(e.target===$("shade"))dispatch(returnTo)
})
document.addEventListener("submit",event=>{
    event.preventDefault()
    if(onSubmit)onSubmit(controls())
})
document.addEventListener("keydown",e=>{
    if(e.key==="Escape"&&!$("shade").hidden)dispatch(returnTo)
})
let dragBox
function track(e) {
    if(!dragBox)return
    const x=(e.clientX-dragBox.left)*327/dragBox.width
    const date=Math.min(0,Math.max(1-range,Math.round((x-12)/260*(range-1)+1-range)))
    if(selected!==date){selected=date;render()}
}
document.addEventListener("pointerdown",e=>{if(e.target.closest("#plot")){dragBox=$("plot").getBoundingClientRect();track(e)}})
document.addEventListener("pointermove",track)
for(const evt of ["pointerup","pointercancel"])document.addEventListener(evt,()=>{dragBox=null})
function fit(){
    document.documentElement.style.setProperty("--s",String(Math.min(1,(innerHeight-72)/884)))
}
window.addEventListener("resize",fit)
fit()
sample()
tab=Math.max(0,["#today","#journal","#trends","#plan"].indexOf(location.hash))
render()
if(location.hash==="#smart")openMeal("auto",null,true)
if(location.hash==="#api")showConfig("settings")
