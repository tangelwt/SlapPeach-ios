// Optional local smoke test: node ci/peach-lab.cjs (requires Playwright + Chromium)
const { chromium } = require("playwright");
const assert = require("node:assert/strict");
const path = require("node:path");
const fs = require("node:fs");
const http = require("node:http");

const directory = path.resolve(__dirname, "../TrustMe/PeachLab");
const types = {"index.html":"text/html; charset=utf-8", "lab.css":"text/css",
  "lab.js":"text/javascript", "tide.m4a":"audio/mp4", "purr.m4a":"audio/mp4"};
const server = http.createServer((req,res) => {
  const file = req.url === "/" ? "index.html" : req.url.slice(1);
  if (!Object.hasOwn(types,file)) return res.writeHead(404).end();
  res.writeHead(200,{"content-type":types[file]});
  fs.createReadStream(path.join(directory,file)).pipe(res);
});

async function verify(browser) {
  const home = "http://127.0.0.1:"+server.address().port+"/";
  const page = await browser.newPage({viewport:{width:393,height:852},reducedMotion:"reduce"});
  page.setDefaultTimeout(5000);
  const issues=[];
  page.on("request",r=>{
    if(r.method()!=="GET" || ![home,"blob:", "data:",].some(prefix=>r.url().startsWith(prefix))) {
      issues.push("Unexpected request: "+r.method()+" "+r.url().slice(0,80));
    }
  });
  page.on("pageerror",e=>issues.push(e.message));
  page.on("console",m=>{if(m.type()==="error")issues.push(m.text().slice(0,130))});
  const btn=k=>page.locator('[data-do="'+k+'"]').first();
  const click=k=>btn(k).click();
  const close=()=>click("close");
  const modal=page.locator("dialog");
  const waitAudio=()=>page.waitForFunction(()=>document.querySelector("dialog audio")?.readyState>=2);
  const stats=()=>page.locator(".line b").allTextContents();
  try {
    await page.goto(home);
    await click("meet");
    assert.match(await page.locator("#toast").innerText(),/3/);
    await click("play");
    await page.waitForFunction(()=>document.querySelector("#time").textContent==="0:00",null,{timeout:9500});
    await click("meet");await click("reply");
    assert(await btn("meet").isDisabled());
    await click("next");await click("play");
    await page.waitForFunction(()=>document.querySelector("#time").textContent==="0:05");
    await click("report");await click("hideClip");
    assert(await btn("meet").isDisabled());
    console.log("PASS both clips play, listening gate, one response, report and hide");
    await click("record");await click("start");await btn("stop").waitFor();
    await page.waitForTimeout(1150);
    await click("stop");await waitAudio();
    assert(await btn("send").isDisabled());
    await page.locator("audio").evaluate(a=>a.play());
    await click("send");await click("browse");
    await click("report");await click("hideClip");
    await click("mine");await click("withdraw");
    assert.equal(await page.locator("audio").count(),0);
    await click("record");await click("start");await btn("stop").waitFor();await close();
    assert(!await modal.isVisible());
    console.log("PASS local recording, listen back, post, withdraw after hiding all, cancel");
    await click("tab.badge");await click("badge");
    assert.equal(await btn("badge").getAttribute("aria-checked"),"true");
    await click("badge");await click("rules");assert.match(await modal.innerText(),/200/);await close();
    await click("tab.plus");
    assert.doesNotMatch(await page.locator("#plusBody").innerText(),/9\.99|月卡/);
    await click("checkout");await close();
    await click("checkout");await click("confirm");
    assert.match(await page.locator("#plusBody").innerText(),/24/);
    await click("resetPlan");
    await page.click("#options");await click("metrics");
    assert.deepEqual((await stats()).map(Number),[1,1,2,1,1,1,1,2,2,1]);
    await click("resetMetrics");assert((await stats()).every(n=>n==="0"));
    await click("settings");
    for(const k of ["badge","drop","plus"])await click("hide."+k);
    await close();assert.equal(await page.locator("article").count(),0);
    await click("settings");await click("hide.plus");await close();
    assert.equal(await page.locator("article").count(),1);
    console.log("PASS badge, 24h pass, cancellation, all 10 counters, reset, hide and restore");
    await page.addInitScript(()=>{
      if(location.pathname.endsWith("index.html")) window.peachLabOptions="features=badge,plus,unexpected&lang=en";
    });
    await page.goto(home+"index.html#features=drop");
    assert.equal(await page.locator("article").count(),2);
    assert.equal(await page.locator("#dropBody").count(),0);
    assert.equal(await page.locator("html").getAttribute("lang"),"en");
    await page.click("#options");assert.equal(await btn("hide.drop").count(),0);await close();
    await page.goto(home);
    for(const width of [320,393,768,961,1330]){
      await page.setViewportSize({width,height:780});
      for(let i=0;i<2;i++){
        await page.click("#lang");
        for(const k of ["drop","badge","plus"]){
          if(await btn("tab."+k).isVisible())await click("tab."+k);
          assert(await page.evaluate(()=>document.body.scrollWidth<=innerWidth),"overflow at "+width);
        }
      }
    }
    assert.deepEqual(issues,[]);
    console.log("PASS app feature selection, zh/en layouts, no remote requests or browser errors");
  }catch(error){
    console.error(issues,page.url(),await modal.allTextContents());
    throw error;
  }
}
(async()=>{
  await new Promise(resolve=>server.listen(0,"127.0.0.1",resolve));
  let browser;
  try{
    browser=await chromium.launch({executablePath:process.env.CHROMIUM_PATH,
      args:["--use-fake-device-for-media-stream","--use-fake-ui-for-media-stream"]});
    await verify(browser);
  }finally{
    await browser?.close();
    server.close();
  }
})().catch(e=>{console.error(e);process.exitCode=1});
