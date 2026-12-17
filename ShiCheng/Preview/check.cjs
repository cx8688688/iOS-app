const assert = require('node:assert/strict');
const { chromium, webkit } = require('playwright');
const fs = require('node:fs');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { createHash } = require('node:crypto');

const key = 'shicheng.preview.v3';
const priorKey = 'shicheng.preview.quanzhou.v2';
const oldKey = 'shicheng.preview.quanzhou.v1';
const [classic, photo, taste, roof, lake, food] = require('../Core/Guidebook.json').trails.map(route=>route.id);
const target = pathToFileURL(path.resolve(process.argv[2] || 'output/ShiCheng-Preview.html')).href;
const failures = [];
let checks = 0;
let exportsChecked = 0;

function equal(actual, expected, what) {
  assert.deepStrictEqual(actual, expected, what);
  checks++;
}

async function testApp(context, page) {
  const active = '#sc-city :is(.sc-screen:not([inert]),.sc-overlay:not([hidden])) ';
  const button = (action, n, r)=>page.locator(active+'[data-action="'+action+'"]'+
    (n===undefined?'':'[data-n="'+n+'"]')+(r===undefined?'':'[data-r="'+r+'"]')).first();
  const click = (...args)=>button(...args).click();
  const text = selector=>page.locator(selector).innerText();
  const snapshot = ()=>page.evaluate(k=>JSON.parse(localStorage.getItem(k)),key);
  const journey = async id=>(await snapshot()).journeys[id];
  const close = ()=>click('close');
  const confirm = (answer=true)=>page.once('dialog', d=>answer ? d.accept() : d.dismiss());
  const exportCard = async ()=>{
    await page.locator('canvas[data-ready=yes]').waitFor();
    const [file] = await Promise.all([page.waitForEvent('download'), click('export')]);
    const png = await fs.promises.readFile(await file.path());
    assert.equal(png.toString('ascii',1,4),'PNG');
    assert.deepEqual([png.readUInt32BE(16),png.readUInt32BE(20)],[1080,1440]);
    for(let offset=8;offset+8<=png.length;offset+=png.readUInt32BE(offset)+12) {
      assert(!['eXIf','iTXt','tEXt','zTXt'].includes(png.toString('ascii',offset+4,offset+8)));
    }
    exportsChecked++;
    return createHash('sha256').update(png).digest('hex');
  };
  const record = async ()=>{
    await page.waitForTimeout(525);
    await click('record');
  };
  await page.goto(target);
  equal(await snapshot(),null,'launch leaves storage alone');
  equal(await page.locator('.sc-themes button').allInnerTexts(),['寻古','摄影','寻味'],'new passport features Beijing');
  equal((await text('.sc-brief')).includes('入园登高另查票务'),true,'outdoor route boundary');
  await click('city');
  equal(await page.locator('.sc-city-group').count(),2,'two cities');
  equal(await page.locator('.sc-album-row').count(),6,'all city routes');
  await page.keyboard.press('Escape');
  await click('search');
  equal(await page.locator('.sc-listrow').count(),11,'Beijing index');
  const beijingSearch=page.locator('input[type=search]');
  await beijingSearch.fill('金鱼巷');
  equal(await page.locator('.sc-listrow').count(),0,'other city stays hidden');
  await beijingSearch.fill('LǗDAGUN');
  equal(await page.locator('.sc-listrow').count(),1,'Beijing romanized food');
  await click('place',4,5);
  equal(new URL(await page.locator('.sc-detail a').first().getAttribute('href')).searchParams.get('q'),'北京市东城区 鲜鱼口','snack maps to street');
  await close();
  await click('schedule');
  equal(await page.locator('.sc-time-routes button').count(),3,'city only time suggestions');
  await close();
  await click('go');
  await click('mode',1);
  await click('pick',1);
  equal((await journey(roof)).responses.corner,'finial','roof observation');
  await record();
  equal((await journey(roof)).stage,'shenwu','walk to north gate');
  await click('tab',0);
  await click('city');
  await click('theme',0);
  equal((await snapshot()).route,classic,'change cities');
  await click('city');
  await click('theme',3);
  await click('go');
  equal((await text('.sc-stage-text')).includes('神武门外'),true,'return to stop');
  await record();
  await click('map');
  equal(new URL(await page.locator('.sc-detail a').getAttribute('href')).searchParams.get('q'),'北京市西城区 景山公园南门','cross district meeting point');
  await close();
  await record();
  await click('album');
  equal(await page.locator('.sc-album-row').count(),3,'city only badges');
  equal(await page.locator('.sc-album .sc-locked').count(),2,'others still locked');
  await close();
  await click('card');
  const palaceTicket = await exportCard();
  await close();
  await click('tab',0);
  await click('theme',4);
  await click('go');
  await click('pick',0);
  await click('pick',0);
  equal((await journey(lake)).responses.gulou,-1,'deselect frame');
  await click('pick',1);
  await page.reload();
  await click('go');
  equal(await button('pick',1).getAttribute('aria-pressed'),'true','frame survives reload');
  await record();
  await click('pick',1);
  await record();
  await click('pick',0);
  await record();
  equal((await journey(lake)).responses,{gulou:'shadow',yandai:'window',yinding:'lake'},'three independent frames');
  await click('journal');
  equal((await text('.sc-sheet-body')).includes('我的镜头 · 窗格花影'),true,'frame in journal');
  await close();
  await click('card');
  const firstFrames=await exportCard();
  equal(firstFrames!==palaceTicket,true,'photo ticket unique');
  await close();
  await click('tab',1);
  await click('pick',1);
  await click('tab',3);
  await click('card');
  equal(await exportCard()!==firstFrames,true,'frame changes ticket');
  await close();
  await click('tab',0);
  await click('theme',5);
  await click('go');
  await record();
  await click('pick',0);
  await click('pick',1);
  equal((await journey(food)).responses.xianyukou,'ludagun','savory to sweet');
  equal((await text('.sc-stage-text')).includes('鲜鱼口 · 驴打滚'),true,'matching Beijing area');
  await record();
  await record();
  await click('album');
  equal((await text('.sc-album')).includes('集齐了，北京'),true,'all Beijing badges');
  await close();
  await click('tab',0);
  await click('city');
  await click('theme',0);
  equal(await page.locator('.sc-themes button').allInnerTexts(),['初见','摄影','寻味'],'Quanzhou themes');
  await click('search');
  equal(await page.locator('.sc-results .sc-listrow').count(),11,'city index');
  const search = page.locator('input[type=search]');
  await search.fill('JĪNYÚXIÀNG');
  equal(await page.locator('.sc-listrow').count(),2,'romanized search');
  await click('filter',3);
  equal(await page.locator('.sc-listrow').count(),1,'only food');
  await click('filter',0);
  await click('save',1,1);
  await click('place',1,2);
  equal((await text('.sc-detail')).includes('元宵圆'),true,'detail from different route');
  await click('save',1,2);
  await click('back');
  equal(await search.inputValue(),'JĪNYÚXIÀNG','search restored');
  equal((await snapshot()).route,classic,'browsing leaves route alone');
  equal((await journey(photo)).saved,['fishlane'],'first bookmark');
  equal((await journey(taste)).saved,['riceballs'],'same ordinal different ID');
  await search.fill('不存在的地名');
  await click('reset-search');
  equal(await search.inputValue(),'','empty state reset');
  await close();
  await click('all');
  equal(await page.locator('.sc-listrow').count(),5,'route index');
  await close();
  await click('tab',2);
  equal(await page.locator('.sc-listrow').count(),2,'all favorites');
  await click('place',1,1);
  await click('from-place');
  equal((await snapshot()).route,photo,'explicit route change');
  equal((await journey(photo)).stage,'fishlane','correct station');
  await click('map');
  equal((await page.locator('.sc-detail a').getAttribute('href')).startsWith('https://maps.apple.com/'),true,'map link');
  await close();
  await click('defer');
  equal((await journey(photo)).stage,'wenmiao','defer');
  equal((await journey(photo)).visits,[],'no automatic check-in');
  await click('route');
  await click('station',0);
  await click('tab',0);
  await click('theme',0);
  await click('invite');
  const full = await exportCard();
  await close();
  await click('schedule');
  await click('minutes',30);
  for(let i=0;i<3;i++)await click('less');
  equal(await button('less').isDisabled(),true,'15 min minimum');
  await click('buffer');
  equal(await button('apply').isDisabled(),true,'no time after reserve');
  await click('more');
  await click('minutes',60);
  await click('choose',1);
  equal((await button('apply').innerText()).includes('45 分钟'),true,'photo suggestion');
  await click('choose',0);
  await click('apply');
  equal((await journey(classic)).plan,{ids:['clock','west'],pace:0,available:60,reserve:15},'two stops plus reserve');
  await click('tab',0);
  equal((await text('.sc-meta')).includes('2 站'),true,'home shows planned stop count');
  await click('route');
  await click('invite');
  const partial = await exportCard();
  equal(partial!==full,true,'invitation follows selected segment');
  await close();
  await click('go');
  await click('mode',1);
  await click('pick',0);
  equal((await text('.sc-answer')).includes('再观察'),true,'try again');
  await click('pick',-3);
  equal((await journey(classic)).responses.clock,-3,'skip');
  await click('pick',-2);
  equal((await text('.sc-answer')).includes('秒针'),true,'answer');
  await click('pick',2);
  equal((await journey(classic)).responses.clock,'second','stable choice ID');
  await page.evaluate(()=>{
    for(let i=0;i<2;i++)document.querySelector('[data-action=record]').click();
  });
  equal((await journey(classic)).visits.length,1,'double tap protected');
  await click('pick',1);
  await click('save',4);
  await page.reload();
  equal((await journey(classic)).responses.west,'cake','food restored');
  equal((await journey(classic)).saved,['cake'],'favorite persisted');
  equal((await journey(classic)).stage,'west','resumes at correct station');
  await click('tab',1);
  equal((await button('schedule').innerText()).includes('25 分钟'),true,'remaining time');
  await click('schedule');
  equal(await text('.sc-spin b'),'50','deduct suggested time for visited stations');
  await click('minutes',60);
  await click('apply');
  equal((await journey(classic)).plan.ids,['west'],'reschedule skips known stations');
  await click('record');
  equal(await page.locator('.sc-pause').count(),1,'short plan ends');
  await click('put-away');
  equal(await button('card').count(),0,'no early souvenir');
  equal((await journey(classic)).plan,null,'short plan cleared');
  await click('go');
  await record();
  equal(await page.locator('.sc-pass.is-lit').count(),1,'badge earned');
  await click('card');
  const souvenir = await exportCard();
  await close();
  await click('journal');
  await click('edit',0);
  const editor = page.locator('textarea');
  await editor.fill('字'.repeat(281));
  equal(await button('save-note').isDisabled(),true,'note limit enforced');
  const privateNote = '这是示例 <tag> & 手记，请勿外发';
  await editor.fill(privateNote);
  confirm(false);
  await page.keyboard.press('Escape');
  equal(await editor.inputValue(),privateNote,'confirm before discarding');
  await click('save-note');
  equal(await text('.sc-personal'),privateNote,'plain-text note');
  await close();
  await click('card');
  equal(await exportCard(),souvenir,'note has no effect on image');
  const prior = await snapshot();
  const input = page.locator('input[type=file]');
  await input.setInputFiles(path.join(__dirname,'../App/Assets.xcassets/arcade.imageset/arcade.png'));
  await button('restore').waitFor();
  const custom = await exportCard();
  equal(custom!==souvenir,true,'custom photo is displayed');
  equal(await snapshot(),prior,'no storage writes for photo');
  await input.setInputFiles({name:'bad.png',mimeType:'image/png',buffer:Buffer.from('broken')});
  await page.locator('.sc-photo-message').filter({hasText:'无法读取'}).waitFor();
  equal(await exportCard(),custom,'bad photo preserves good image');
  await click('restore');
  equal(await exportCard(),souvenir,'restore cover');
  await input.setInputFiles(path.join(__dirname,'../App/Assets.xcassets/arcade.imageset/arcade.png'));
  await button('restore').waitFor();
  await close();
  await click('card');
  equal(await exportCard(),souvenir,'photo discarded when closed');
  await close();
  for(const [n,id] of [[1,photo],[2,taste]]) {
    await click('tab',0);
    await click('theme',n);
    await click('route');
    await click('pace',2);
    equal((await journey(id)).pace,2,'change pace');
    await click('invite');
    equal(await exportCard()!==full,true,'theme invitation');
    await close();
    await click('go');
    await click('mode',1);
    for(let i=0;i<3;i++) {
      if(i===1)await click('pick',-3);
      await record();
    }
    equal((await journey(id)).visits.length,3,'completion without answers');
    await click('card');
    equal(await exportCard()!==souvenir,true,'unique souvenir');
    await close();
  }
  await click('album');
  equal(await page.locator('.sc-album .sc-locked').count(),0,'all badges earned');
  equal((await text('.sc-album')).includes('集齐了'),true,'completed collection');
  await click('album-route',0);
  equal((await snapshot()).route,classic,'return from album');
  await click('journal');
  await click('undo',0);
  await click('cancel-undo');
  equal((await journey(classic)).visits[0].note,privateNote,'cancel undo');
  await click('undo',0);
  await click('confirm-undo',0);
  equal((await journey(classic)).visits.some(x=>x.id==='clock'),false,'removed only the intended stop');
  await close();
  equal(await button('card').count(),0,'souvenir revoked');
  await click('album');
  equal(await page.locator('.sc-album .sc-locked').count(),1,'exactly one badge revoked');
  await close();
  await click('go');
  await record();
  equal((await journey(classic)).visits.at(-1).note,'','no stale note after second visit');
  equal((await journey(photo)).visits.length,3,'other route unchanged');
  const populated = await snapshot();
  await click('journal');
  await click('edit',1);
  await editor.fill('模拟存储不足的手记');
  await page.evaluate(()=>{Storage.prototype.setItem=()=>{throw new Error('Quota')}});
  await click('save-note');
  equal(await editor.inputValue(),'模拟存储不足的手记','failed save keeps draft');
  equal(await snapshot(),populated,'failed save protects prior data');
  await page.reload();
  const other = await context.newPage();
  await other.goto(target);
  await other.locator('[data-action=theme][data-n="1"]').click();
  await click('theme',2);
  equal((await snapshot()).route,photo,'outdated tab cannot overwrite');
  equal(await page.locator('.sc-notice').isVisible(),true,'visible conflict warning');
  await other.close();
  await page.reload();
  await click('tab',3);
  await click('info');
  confirm(false);
  await click('clear');
  equal((await journey(taste)).visits.length,3,'cancel clear');
  confirm();
  await click('clear');
  equal((await journey(taste)).visits,[],'clear all routes');
  equal((await journey(photo)).saved,[],'clear favorites');
  equal((await journey(lake)).visits,[],'clear other city too');
  equal((await snapshot()).route,roof,'reset to featured route');
  await click('city');
  await click('theme',0);
  await click('schedule');
  await click('buffer');
  await click('priority',1);
  await click('more');
  equal((await text('.sc-suggest')).includes('西街 → 开元寺'),true,'start shifts to keep finish');
  await click('apply');
  equal((await journey(classic)).plan.ids,['west','temple'],'finish priority keeps order');
  equal((await journey(classic)).stage,'west','correct meeting point');
  await click('route');
  await click('invite');
  equal(await exportCard()!==partial,true,'new invitation after changing priority');
  await close();
  await record();
  await page.reload();
  await click('schedule');
  equal(await text('.sc-spin b'),'40','remaining budget survives restart');
  equal(await button('priority',1).getAttribute('aria-pressed'),'true','remember priority');
  await close();
  await click('schedule');
  await click('choose',2);
  await click('minutes',90);
  await click('apply');
  equal((await snapshot()).route,taste,'apply new route');
  await click('route');
  await click('full');
  equal((await journey(taste)).plan,null,'back to full trail');
  await close();

  const oldBook={version:2,route:photo,journeys:Object.fromEntries([classic,photo,taste].map(id=>[id,populated.journeys[id]]))};
  await page.evaluate(([k,old,value])=>{
    localStorage.removeItem(k);
    localStorage.setItem(old,JSON.stringify(value));
  },[key,priorKey,oldBook]);
  await page.reload();
  equal(await snapshot(),null,'v2 no write on load');
  equal((await text('.sc-feature')).includes('骑楼里的光'),true,'v2 keeps selected route');
  await click('city');
  await click('theme',3);
  equal((await journey(classic)),oldBook.journeys[classic],'v2 visit and note unchanged');
  equal((await journey(roof)).visits,[],'v2 new Beijing is blank');
  equal(await page.evaluate(k=>JSON.parse(localStorage.getItem(k)),priorKey),oldBook,'v2 unchanged after edit');
  await page.evaluate(([k,old])=>{localStorage.removeItem(k);localStorage.setItem(old,'broken v2')},[key,priorKey]);
  await page.reload();
  await click('theme',4);
  equal(await snapshot(),null,'v2 damage does not create replacement');
  equal(await page.locator('.sc-notice').isVisible(),true,'v2 visible warning');
  await page.evaluate(k=>localStorage.removeItem(k),priorKey);
  const legacy = {stage:1,page:0,clue:true,saved:[4],marks:[0],picks:[2,-1,-1],pace:1,
    notes:['旧版示例','',''],dates:[1733318400000,0,0]};
  await page.evaluate(([k,old,value])=>{
    localStorage.removeItem(k);
    localStorage.setItem(old,JSON.stringify(value));
  },[key,oldKey,legacy]);
  await page.reload();
  equal(await snapshot(),null,'migration waits for change');
  await click('tab',3);
  await click('journal');
  equal(await text('.sc-personal'),'旧版示例','legacy note preserved');
  equal((await journey(classic)).saved,['cake'],'legacy favorite by ID');
  equal((await journey(classic)).stage,'west','legacy next stop');
  equal((await journey(classic)).responses.clock,'second','legacy answer by ID');
  equal(await page.evaluate(k=>JSON.parse(localStorage.getItem(k)),oldKey),legacy,'old key not modified');
  const impossible=structuredClone(populated);
  impossible.journeys[photo].plan={ids:['wenmiao','arcade'],pace:2,available:15,reserve:15};
  const duplicate=structuredClone(populated);
  duplicate.journeys[photo].visits.push(duplicate.journeys[photo].visits[0]);
  for(const raw of ['{',JSON.stringify({...populated,version:9}),JSON.stringify(impossible),JSON.stringify(duplicate)]) {
    await page.evaluate(([k,data])=>localStorage.setItem(k,data),[key,raw]);
    await page.reload();
    equal(await page.locator('.sc-notice').isVisible(),true,'invalid data alert');
    await click('theme',5);
    equal(await page.evaluate(k=>localStorage.getItem(k),key),raw,'leave unreadable snapshot untouched');
  }
  await page.evaluate(([k,old])=>{
    localStorage.removeItem(k);
    localStorage.setItem(old,'broken v1');
  },[key,oldKey]);
  await page.reload();
  await click('theme',4);
  equal(await snapshot(),null,'invalid legacy data remains protected');
  equal(await page.evaluate(k=>localStorage.getItem(k),oldKey),'broken v1','legacy bytes untouched');
  await page.evaluate(([k,old,data])=>{
    localStorage.removeItem(old);
    localStorage.setItem(k,JSON.stringify(data));
  },[key,oldKey,populated]);
  await page.reload();
}

async function testLayouts(page) {
  await page.evaluate(([key,classic,roof])=>{
    const data = JSON.parse(localStorage.getItem(key));
    const first = data.journeys[classic];
    first.visits=[];
    first.stage='clock';
    data.journeys[roof].visits=[];
    data.journeys[roof].stage='corner';
    localStorage.setItem(key,JSON.stringify(data));
  },[key,classic,roof]);
  await page.reload();
  const sizes = [[320,568],[360,740],[375,667],[375,812],[390,844],[402,874],[430,932],[768,1024],[1366,768],[568,320],[844,390]];
  let screens = 0;
  let sheets = 0;
  const issues = [];
  for(const colorScheme of ['light','dark']) {
    await page.emulateMedia({colorScheme});
    for(const [width,height] of sizes) {
      await page.setViewportSize({width,height});
      const metrics = await page.evaluate(async ()=>{
        const find = selector=>document.querySelector(selector);
        const click = (action,n)=>find('[data-action="'+action+'"]'+(n===undefined?'':'[data-n="'+n+'"]')).click();
        const rect = node=>node.getBoundingClientRect();
        const result = {screens:0,sheets:0,errors:[]};
        const paint = ()=>new Promise(resolve=>requestAnimationFrame(resolve));
        const measure = async (name,inSheet=false)=>{
          await Promise.all(Array.from(document.images).map(img=>img.decode()));
          await paint();
          const main = find(inSheet?'.sc-sheet-body':'.sc-content');
          const bounds = rect(main);
          const nav = rect(find('.sc-nav'));
          const off = Array.from(main.querySelectorAll('button:not([hidden])')).filter(b=>{
            const box = rect(b);
            return box.width>0 && (box.left<bounds.left-2||box.right>bounds.right+2);
          }).map(b=>b.dataset.action);
          if(off.length||main.scrollWidth>main.clientWidth+1||bounds.height<32||bounds.bottom>innerHeight+1||bounds.top< -1) {
            result.errors.push([name,off,main.scrollWidth-main.clientWidth,bounds.height]);
          }
          if(inSheet) {
            result.sheets++;
            const close = rect(find('[data-action=close]'));
            if(close.top<0||close.bottom>innerHeight)result.errors.push([name,'close']);
          } else {
            result.screens++;
            if(nav.bottom>innerHeight+1||nav.top<bounds.bottom-1||find('.sc-nav').scrollWidth>find('.sc-nav').clientWidth+1)result.errors.push([name,'bar']);
            const dock = find('[data-action=record]');
            if(dock && (rect(dock).top<bounds.bottom-1||rect(dock).bottom>nav.top+1))result.errors.push([name,'record']);
          }
        };
        await document.fonts.ready;
        for(const theme of [3,4,5,0,1,2]) {
          click('tab',0);
          if(theme===3||theme===0) {
            click('city');
            await measure('city '+theme,true);
            find('.sc-overlay [data-action=theme][data-n="'+theme+'"]').click();
          } else click('theme',theme);
          for(const tab of [0,1,2,3]) {
            click('tab',tab);
            await measure(theme+' / '+tab);
          }
          if(theme===5) {
            for(const action of ['album','journal','badge','card']) {
              click(action);
              await measure('beijing '+action,true);
              click('close');
            }
            click('tab',0);
            click('theme',3);
            for(const action of ['search','route','invite','schedule']) {
              click(action);
              await measure('beijing '+action,true);
              if(action==='schedule') {
                const apply=rect(find('[data-action=apply]'));
                if(apply.bottom>innerHeight||apply.top<rect(find('.sc-sheet-head')).bottom)result.errors.push(['beijing schedule','apply']);
              }
              click('close');
            }
          }
        }
        for(const action of ['album','journal','badge','card']) {
          click(action);
          await measure(action,true);
          click('close');
        }
        click('tab',0);
        for(const action of ['search','route','invite']) {
          click(action);
          await measure(action,true);
          click('close');
        }
        click('theme',0);
        click('schedule');
        click('priority',1);
        click('buffer');
        await measure('schedule',true);
        const apply = rect(find('[data-action=apply]'));
        if(apply.bottom>innerHeight||apply.top<rect(find('.sc-sheet-head')).bottom)result.errors.push(['schedule','apply']);
        click('close');
        return result;
      });
      screens+=metrics.screens;
      sheets+=metrics.sheets;
      if(metrics.errors.length)issues.push([colorScheme,width,height,metrics.errors]);
    }
  }
  assert.deepEqual(issues,[]);
  return {screens,sheets};
}

async function main() {
  const useWebKit = process.argv.includes('--webkit');
  const browser = useWebKit ? await webkit.launch({headless:true}) :
    // Keep PNG byte comparisons stable if Chrome switches rendering backends between draws.
    await chromium.launch({headless:true,args:['--disable-gpu'],executablePath:process.env.CHROME_PATH || undefined});
  try {
    const context = await browser.newContext({
      offline:!useWebKit,locale:'zh-CN',viewport:{width:402,height:874},acceptDownloads:true,reducedMotion:'reduce'
    });
    await context.route(/^https?:/i,request=>request.abort());
    context.setDefaultTimeout(8000);
    context.on('page',page=>page.on('pageerror',e=>failures.push(e.message)));
    context.on('request',r=>{if(/^https?:/.test(r.url()))failures.push(r.url())});
    const page = await context.newPage();
    await testApp(context,page);
    console.log({engine:browser.browserType().name(),checks,exportsChecked});
    const layouts = await testLayouts(page);
    assert.deepEqual(failures,[]);
    console.log({...layouts,pageErrorsAndRemoteRequests:failures.length});
  } finally {
    await browser.close();
  }
}

main().catch(error=>{console.error(error);process.exitCode=1});
