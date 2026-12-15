const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const assert = require('node:assert/strict');

const read = name => fs.readFileSync(path.join(__dirname,name),'utf8').replace(/\r\n/g,'\n');
const guide = JSON.parse(read('../Core/Guidebook.json'));
const output = process.argv[2];
const compress = process.argv.includes('--webp');
const scriptValue = object => JSON.stringify(object).replace(/</g,'\\u003c');

async function embed() {
  assert(output && output.endsWith('.html'), 'Specify an output .html file');
  assert.notEqual(path.resolve(output), path.resolve(__dirname,'index.html'));
  assert.equal(guide.version,1);
  const album = {};
  const images = new Set();
  for(const route of guide.trails) {
    images.add(route.cover);
    images.add(route.badge);
    for(const stop of route.stops) {
      images.add(stop.site.image);
      for(const food of stop.tastes) images.add(food.image);
    }
  }
  let browser;
  try {
    let page;
    if(compress) {
      const { chromium } = require('playwright');
      browser = await chromium.launch({headless:true,executablePath:process.env.CHROME_PATH || undefined});
      const context = await browser.newContext({offline:true});
      page = await context.newPage();
    }
    for(const name of images) {
      assert(/^[a-zA-Z0-9_-]+$/.test(name));
      const asset = path.join(__dirname,'../App/Assets.xcassets',name+'.imageset',name+'.png');
      const data = 'data:image/png;base64,'+fs.readFileSync(asset).toString('base64');
      if(!page) {
        album[name] = data;
        continue;
      }
      const pin = guide.trails.some(t=>t.badge===name);
      const webp = await page.evaluate(async ({data,pin})=>{
        const image = new Image();
        image.src = data;
        await image.decode();
        const s = Math.min(1, (pin?480:1030)/image.width);
        const canvas = document.createElement('canvas');
        canvas.width = Math.round(image.width*s);
        canvas.height = Math.round(image.height*s);
        const ctx = canvas.getContext('2d');
        ctx.imageSmoothingQuality = 'high';
        ctx.drawImage(image,0,0,canvas.width,canvas.height);
        return canvas.toDataURL('image/webp',pin ? .90 : .84);
      },{data,pin});
      assert(webp.startsWith('data:image/webp;'));
      album[name]=webp;
    }
  } finally {
    if(browser) await browser.close();
  }
  const app='const guide='+scriptValue(guide)+';\nconst album='+scriptValue(album)+';\n'+read('app.js');
  assert(!/<\/script/i.test(app));
  const digest=crypto.createHash('sha256').update(app).digest('base64');
  const result=read('index.html')
    .replace('__SCRIPT_HASH__',()=>digest)
    .replace('__STYLE__',()=>read('city.css'))
    .replace('__APP__',()=>app);
  fs.writeFileSync(output,result,'utf8');
  console.log(guide.trails.length,'routes,',images.size,'images,',Buffer.byteLength(result),'bytes');
}

embed().catch(err=>{console.error(err);process.exitCode=1});
