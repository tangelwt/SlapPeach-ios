"use strict";
// A local rehearsal, isolated from profiles, analytics, billing and the public feed.
const query = new URLSearchParams(window.peachLabOptions ?? location.hash.slice(1));
const $ = s => document.querySelector(s);
const modal = $("#modal"), nativeAudio = window.webkit?.messageHandlers?.peachAudio;
let en = query.get("lang")==="en";
const t=(zh,english)=>en?english:zh;
const features=["drop","badge","plus"].filter(k=>!query.has("features") || query.get("features").split(",").includes(k));
const hidden=new Set();
let current=features[0], visible=false, passUntil=0, sample=0, sent=false;
let heard=new Set(), replied=new Set(), reported=new Set(), counts={};
let toastTimer, capture, captureTimer, draftURL, started=0, generation=0, posting=false, posted=false;
const labels=()=>({drop:t("漂流瓶","Peach Drop"),badge:t("创始桃友","Badge"),plus:t("通行证","Passes")});
const events=()=>({
  badge_on:t("展示徽章","Badge shown"),badge_off:t("隐藏徽章","Badge hidden"),
  play:t("开始试听","Sample starts"),finish:t("完整听完","Completed plays"),
  post:t("投出瓶子","Drops sent"),withdraw:t("撤回瓶子","Withdrawals"),
  reply:t("请求认识","Meet requests"),report:t("举报并隐藏","Hidden reports"),
  day_open:t("查看 24 小时畅拍","Pass views"),
  day_confirm:t("模拟畅拍开通","Pass trials")
});
function count(key){if(Object.hasOwn(events(),key)) counts[key]=(counts[key]||0)+1}
function notify(msg){clearTimeout(toastTimer);$("#toast").textContent=msg;toastTimer=setTimeout(()=>$("#toast").textContent="",3000)}
function button(id,txt,cls="ghost",att=""){return '<button type="button" data-do="'+id+'" class="'+cls+'" '+att+'>'+txt+'</button>'}
function toggle(key,txt,on){return button(key,txt+'<i class="switch"></i>',"toggle",'role="switch" aria-checked="'+on+'"')}
function icon(id){return '<svg aria-hidden="true"><use href="#'+id+'"/></svg>'}
function card(k){
 const data={
   drop:[t("语音漂流瓶","VOICE BOTTLE"),"Peach Drop",t("捞起一段声音，听见别人的今天。","A little piece of someone’s day."),"bottle"],
   badge:[t("限首批 200 位","FIRST 200"),"Founding Peach",t("谢谢你，和我们一起种下第一颗桃子。","You helped us grow from day one."),"medal"],
   plus:[t("揭纱通行证","MORE REVEALS"),"24h Pass",t("想再听几个人？慢慢选。","More time to follow your curiosity."),"ticket"]
 }[k];
 return '<article class="'+k+(current===k?" current":"")+'"><div class="eyebrow">'+data[0]+'</div><h2>'+data[1]+'</h2><p class="sub">'+data[2]+'</p>'+
   [1,2,3,4].map(i=>'<i class="bubble b'+i+'"></i>').join("")+
   '<div class="art" aria-hidden="true">'+icon(data[3])+'<svg class="star"><use href="#star"/></svg><svg class="star"><use href="#star"/></svg></div>'+
   '<div class="panel" id="'+k+'Body"></div></article>';
}
function draw(){
 stopPlayer();
 document.documentElement.lang=en?"en":"zh-Hans";
 const shown=features.filter(k=>!hidden.has(k));
 if(!shown.includes(current))current=shown[0];
 $("#lab").textContent=t("内测预览","Preview");
 $("#lang").textContent=t("EN","中文");
 $("#options").setAttribute("aria-label",t("预览设置和数据","Preview settings and counts"));
 $("#tabs").innerHTML=shown.length<2?"":shown.map(k=>button("tab."+k,labels()[k],"",'aria-pressed="'+(current===k)+'"')).join("");
 $("main").innerHTML=shown.length?shown.map(card).join(""):'<div class="blank">'+t("已隐藏所有预览。","All previews hidden.")+button("settings",t("管理预览","Manage previews"))+'</div>';
 if(shown.includes("drop"))drawDrop();
 if(shown.includes("badge"))drawBadge();
 if(shown.includes("plus"))drawPlus();
 $("#note").textContent=t("仅供体验 · 录音留在本机，不会发布或扣费。","Preview only. Local audio, no posts or charges.");
}
function show(title,body){
 stopPlayer();
 modal.innerHTML='<div class="row"><h3 id="heading">'+title+'</h3>'+button("close","×","close",'aria-label="'+t("关闭","Close")+'"')+'</div>'+body;
 if(!modal.open)modal.showModal();
 modal.scrollTop=0;
}
function close(){
 if(capture || draftURL || posting) clearDraft();
 if(modal.open)modal.close();
 modal.innerHTML="";
}
modal.oncancel=e=>{e.preventDefault();close()};
function drawBadge(){
 const panel=$("#badgeBody");if(!panel)return;
 panel.innerHTML='<div><h3>'+t("首周每天多 5 次 Slap","5 extra Slaps a day")+'</h3><p>'+
 t("首次进入推荐起连续 7 天。隐藏徽章也能领，奖励结束后徽章保留。","For your first 7 days of discovery. Keep the badge after the bonus ends.")+'</p></div>'+
 '<div class="row profile">'+icon("peach")+'<div><strong>'+t("我的资料","My profile")+'</strong><small class="preview">'+t("效果预览","Preview")+'</small></div>'+
 (visible?'<span class="pill">✦ '+t("创始桃友","Founder")+'</span>':'<small class="fine" style="margin-left:auto">'+t("仅自己可见","Private")+'</small>')+'</div>'+
 toggle("badge",t("在资料中展示徽章","Show badge on profile"),visible)+
 button("rules",t("看看怎么领","How to qualify"));
}
function drawPlus(){
 const panel=$("#plusBody");if(!panel)return;
 if(passUntil>Date.now()){
   panel.innerHTML='<span class="pill">'+t("模拟已开通","Trial activated")+'</span><h3>'+t("24 小时畅拍","24-hour pass")+'</h3><p>'+
     t("有效至 ","Until ")+new Date(passUntil).toLocaleString(en?"en-US":"zh-CN")+'</p><p>'+
     t("跨午夜和桃子时光仍有效。不叠加、不延期。","Valid through midnight and Peach Hour. Bonuses do not stack or extend it.")+'</p>'+
     button("resetPlan",t("结束模拟","End trial"));return;
 }
 panel.innerHTML='<div><h3>'+t("连续 24 小时，随心揭纱","24 hours of reveals")+'</h3><p>'+
   t("每天最多 30 人，仍需听满 3 秒。","Up to 30 people per day. Listen for 3s first.")+'</p></div>'+
   '<div class="pack" aria-checked="true">'+t("24 小时畅拍","24-hour pass")+'<strong>$1.99</strong></div><p>'+
   t("免费次数已用完，且仍有可揭纱的人选时提供。","Only offered after free reveals run out and eligible people remain.")+'</p>'+
   button("checkout",t("预览开通","Review plan"),"primary");
}
function wave(){return [8,15,22,37,52,31,66,82,97,60,84,64,37,58,92,77,62,36,58,51,27,41,31,15,9].map(v=>'<i style="--level:'+v+'%"></i>').join("")}
const paths={play:'<path d="M7 4L21 12L7 20Z"/>',pause:'<path d="M6 4H10V20H6ZM14 4H18V20H14Z"/>'};
function playIcon(on){
 const bt=$('[data-do="play"]');if(!bt)return;
 bt.innerHTML='<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">'+paths[on?"pause":"play"]+'</svg>';
 bt.setAttribute("aria-label",on?t("暂停","Pause"):t("播放","Play"));
}
const samples=["tide","purr"];
const track=new Audio();
function stopPlayer(){track.pause();playIcon(false)}
function drawDrop(){
 const panel=$("#dropBody");if(!panel)return;
 stopPlayer();track.removeAttribute("src");track.load();
 if(sent){
   panel.innerHTML='<span class="pill">'+t("已模拟投出","Sent locally")+'</span><h3>'+t("瓶子已经出发","Your bottle is afloat")+'</h3>'+
   '<p>'+t("每天免费一瓶，机器初审，存疑交人工。通过后漂流 24 小时。这里仅本机模拟。","One free daily drop. Automated screening with human review when needed. 24h after approval. Local demo only.")+'</p>'+
   button("withdraw",t("撤回漂流瓶","Withdraw bottle"),"primary")+button("browse",t("继续捞瓶子","Keep listening"));return;
 }
 if(reported.size===samples.length){
   panel.innerHTML='<h3>'+t("暂时没有新瓶子","No more bottles")+'</h3><p>'+t("已隐藏的样例不会再出现。","Hidden samples stay hidden.")+'</p>'+button(posted?"mine":"record",posted?t("查看我的瓶子","My bottle"):t("录一瓶","Record a drop"),"primary");return;
 }
 if(reported.has(sample))sample=1-sample;
 panel.innerHTML='<div class="row"><span class="pill">'+t("合成示例","Sound demo")+' · 0'+(sample+1)+'</span>'+button("report",t("举报与隐藏","Report & hide"),"flag")+'</div>'+
 '<div><h3>'+(sample===0?t("你那边的海是什么声音？","What does your coast sound like?"):t("猜猜谁抢了我的麦？","Guess who stole my mic?"))+'</h3></div>'+
 '<div class="player">'+button("play","","play")+'<div class="wave">'+wave()+'</div><span id="time">0:06</span></div>'+
 '<div class="actions">'+button("next",t("换一瓶","Next"))+button("meet",replied.has(sample)?t("已回应","Replied"):t("想认识","Say hi"),"ghost",replied.has(sample)?"disabled":"")+'</div>'+
 button(posted?"mine":"record",posted?t("查看我的瓶子","My bottle"):t("录一瓶 · 15 秒","Record a drop · 15s"),"primary");
 playIcon(false);
 track.src=samples[sample]+".m4a";
}
track.ontimeupdate=()=>{
 const time=$("#time");if(!time)return;
 const progress=track.currentTime/6;
 time.textContent="0:0"+Math.max(0,Math.ceil(6-track.currentTime));
 document.querySelectorAll(".wave i").forEach((el,i)=>el.classList.toggle("played",i/25 < progress));
 if(track.currentTime>=3)heard.add(sample);
};
track.onpause=()=>playIcon(false);
track.onplaying=()=>playIcon(true);
track.onended=()=>{count("finish");playIcon(false)};
function settings(){
 show(t("预览设置","Preview settings"),
   '<p>'+t("选择要保留的入口。只影响本次预览。","Choose what to show in this preview only.")+'</p>'+
   features.map(k=>toggle("hide."+k,labels()[k],!hidden.has(k))).join("")+
   button("metrics",t("查看本次体验数据","Session counts"))+button("close",t("完成","Done"),"primary"));
}
function metrics(){
 show(t("本次体验数据","Session counts"),'<p>'+t("只在当前页面计数，刷新即清空。不记录录音内容和身份。","Local counts only. Refresh to reset. No identities or recordings.")+'</p><section>'+
 Object.entries(events()).map(([k,label])=>'<div class="line">'+label+'<b>'+ (counts[k]||0)+'</b></div>').join("")+'</section>'+button("resetMetrics",t("清零","Clear counts"))+button("settings",t("返回设置","Back"),"primary"));
}

// Audio blobs are temporary. A completed rehearsal retains only a state flag.
function clearDraft(){
 generation++;
 clearInterval(captureTimer);
 if(nativeAudio && posting)nativeAudio.postMessage({action:"discard"});
 if(capture?.state==="recording")capture.stop();
 capture?.stream.getTracks().forEach(tr=>tr.stop());
 capture=null;posting=false;
 modal.querySelector("audio")?.pause();
 if(draftURL?.startsWith("blob:"))URL.revokeObjectURL(draftURL);
 draftURL=null;
}
function recordPrompt(){
 clearDraft();
 show(t("给今天留一句话","What made you smile today?"),
 '<p>'+t("最多 15 秒。请勿提及姓名、地址或联系方式。试听后才能模拟投出。","Up to 15 seconds. Skip names, addresses and contact details. Listen back before sending.")+'</p>'+
 button("start",t("开始录音","Start recording"),"primary")+button("close",t("取消","Cancel")));
}
function recording(){
 started=Date.now();
 show(t("正在录音","Recording"),'<div class="timer">0:00</div>'+button("stop",t("停止并试听","Stop & review"),"primary")+button("close",t("丢弃","Discard")));
 captureTimer=setInterval(()=>{
   const s=Math.min(15,Math.floor((Date.now()-started)/1000));
   if($(".timer"))$(".timer").textContent="0:"+String(s).padStart(2,"0");
   if(s>=15)stopRecording();
 },100);
}
function reviewRecording(url){
 clearInterval(captureTimer);
 draftURL=url;
 show(t("试听你的漂流瓶","Review your drop"),'<p>'+t("投出后将立即清除这段本地录音，只模拟漂流状态。","Sending clears the recording and only simulates a floating bottle.")+'</p><audio controls playsinline></audio>'+
 button("send",t("模拟投出","Simulate drop"),"primary","disabled")+button("record",t("重新录制","Record again")));
 const audio=modal.querySelector("audio");audio.src=url;
 audio.onended=()=>{
   const send=modal.querySelector('[data-do="send"]');
   if(!send || url!==draftURL)return;
   if(!audio.played.length || audio.played.start(0)>0.15 || audio.played.end(0)<audio.currentTime-0.15){
     notify(t("请从头听完再投出。","Listen all the way through first."));return;
   }
   send.disabled=false;
 };
 audio.onerror=()=>{if(posting && url===draftURL)recordError()};
}
function recordError(){
 clearDraft();
 show(t("没有录到声音","Couldn’t record"),
 '<p>'+t("检查麦克风权限，或者先听示例。请在支持录音的浏览器中打开。","Check microphone access or try the included samples in a supported browser.")+'</p>'+
 button("record",t("重试","Retry"),"primary")+button("close",t("先听示例","Listen instead")));
}
async function startRecording(){
 clearDraft();const ticket=generation;posting=true;
 show(t("等待麦克风权限","Waiting for microphone"),button("close",t("取消","Cancel")));
 if(nativeAudio){nativeAudio.postMessage({action:"start",ticket});return}
 let stream;
 try{
   if(!window.MediaRecorder)throw Error();
   stream=await navigator.mediaDevices.getUserMedia({audio:true});
   if(ticket!==generation){stream.getTracks().forEach(tr=>tr.stop());return}
   const rec=capture=new MediaRecorder(stream),chunks=[];
   rec.ondataavailable=e=>{if(e.data.size)chunks.push(e.data)};
   rec.onerror=()=>{if(ticket===generation)recordError()};
   rec.onstop=()=>{
     stream.getTracks().forEach(tr=>tr.stop());
     if(ticket!==generation)return;
     if(!chunks.length)return recordError();
     reviewRecording(URL.createObjectURL(new Blob(chunks,{type:rec.mimeType})));
   };
   rec.start();recording();
 }catch{
   stream?.getTracks().forEach(tr=>tr.stop());
   if(ticket===generation)recordError();
 }
}
function stopRecording(){
 clearInterval(captureTimer);
 if(nativeAudio)nativeAudio.postMessage({action:"stop",ticket:generation});
 else if(capture?.state==="recording")capture.stop();
}
window.labAudio=(ticket,state,base64)=>{
 if(!posting || ticket!==generation)return;
 if(state==="started")recording();
 else if(state==="done" && base64)reviewRecording("data:audio/mp4;base64,"+base64);
 else recordError();
};
function suspend(){
 stopPlayer(); if(posting)close();
}
window.addEventListener("pagehide",suspend);
document.addEventListener("visibilitychange",()=>{if(document.hidden)suspend()});
$("#lang").onclick=()=>{en=!en;draw()};
$("#options").onclick=settings;
document.onclick=async e=>{
 const b=e.target.closest("button[data-do]");if(!b)return;
 const [key,arg]=b.dataset.do.split(".");
 switch(key){
  case "close":close();break;
  case "settings":settings();break;
  case "metrics":metrics();break;
  case "resetMetrics":counts={};metrics();break;
  case "hide":
   if(hidden.has(arg))hidden.delete(arg);else hidden.add(arg);
   b.setAttribute("aria-checked",String(!hidden.has(arg)));draw();break;
  case "tab":current=arg;draw();break;
  case "badge":
   visible=!visible;count(visible?"badge_on":"badge_off");drawBadge();
   $('[data-do="badge"]').focus({preventScroll:true});break;
  case "rules":
   show(t("创始桃友","Founding Peaches"),'<p>'+t("前 200 位完成账号验证、资料、照片和语音并符合匹配条件的桃友可以获得。每个账号一次，错过的日子不补领。","The first 200 verified accounts ready to match with photos and voice qualify. One award per account. Unused days do not roll over.")+'</p><section>'+
   t("首日 10 次基础 + 5 次新手礼 + 5 次创始奖励。桃子时光再送 5 次，首日最多 25 次。","Day one includes 10 base, 5 welcome and 5 founder Slaps. Peach Hour adds 5 for a maximum of 25.")+'</section><p>'+
   t("预览不会领取名额或变更真实徽章。","Previewing never claims a spot or changes your real badge.")+'</p>'+button("close",t("明白了","Got it"),"primary"));break;
  case "checkout":
   count("day_open");
   show(t("24 小时畅拍","24-hour pass"),'<p>$1.99 · '+t("仅为测试价，不扣费、不续订。","Test only. No charge or renewal.")+'</p><section>'+
    t("确认起 24 小时，跨午夜仍有效。仅解除名单内揭纱次数限制，每天最多 30 人。不保证匹配。","24 hours from confirmation, even across midnight. Up to 30 people each day. No guaranteed matches.")+'</section><p>'+
    t("仍须听满 3 秒。所有奖励不叠加、不结转、不延期。","Listen for 3 seconds first. Bonuses do not stack, roll over or extend the pass.")+'</p>'+
    button("confirm",t("确认模拟","Confirm trial"),"primary")+button("close",t("取消","Cancel")));break;
  case "confirm":passUntil=Date.now()+86400000;setTimeout(drawPlus,86400000);count("day_confirm");close();drawPlus();break;
  case "resetPlan":passUntil=0;drawPlus();break;
  case "play":
   if(track.paused){try{const fresh=track.currentTime===0||track.ended;await track.play();if(fresh)count("play")}catch(err){if(err.name!=="AbortError")notify(t("播放失败，请重试。","Playback failed. Try again."))}}
   else stopPlayer();break;
  case "next":
    if(reported.has(1-sample))return notify(t("没有其他样例了。","No other samples."));
    sample=1-sample;drawDrop();break;
  case "meet":
   if(!heard.has(sample))return notify(t("先听 3 秒，再决定。","Listen for 3 seconds first."));
   show(t("想认识对方？","Interested?"),'<p>'+t("每瓶只能回应一次，双方同意后才能聊天。这是合成样例，不会送出真人邀请。","One response per bottle. Both people must agree before chatting. This demo won’t send a real invitation.")+'</p>'+
   button("reply",t("模拟回应","Try responding"),"primary")+button("close",t("再想想","Maybe later")));break;
  case "reply":replied.add(sample);count("reply");close();drawDrop();break;
  case "report":
   show(t("举报并隐藏","Report & hide"),'<p>'+t("本次只隐藏样例，不会提交真实举报。","This hides the demo. No report is submitted.")+'</p>'+
   [["骚扰","Harassment"],["疑似未成年人","Underage concern"],["泄露隐私","Private information"],["垃圾信息","Spam"]].map(x=>button("hideClip",t(...x))).join(""));break;
  case "hideClip":reported.add(sample);count("report");close();drawDrop();break;
  case "record":recordPrompt();break;
  case "start":startRecording();break;
  case "stop":stopRecording();break;
  case "send":if(!draftURL || posted)return;posted=sent=true;count("post");close();drawDrop();break;
  case "withdraw":sent=posted=false;count("withdraw");drawDrop();notify(t("已撤回模拟瓶子","Trial withdrawn"));break;
  case "mine":sent=true;drawDrop();break;
  case "browse":sent=false;drawDrop();break;
 }
};
draw();
