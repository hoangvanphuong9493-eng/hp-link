// UI smoke check (node tests/ui_check.js): every page opens without a script error and
// without horizontal scrolling at 440, 520 and 1000 px; the recovery list stays small.
const {chromium}=require('playwright');const path=require('path');
(async()=>{const b=await chromium.launch();let bad=0;
for(const w of [440,520,1000]){
  const p=await b.newPage({viewport:{width:w,height:760}});
  await p.addInitScript(()=>{window.sketchup=new Proxy({},{get:()=>()=>{}})});
  p.on('pageerror',e=>{bad++;console.log('LỖI',w,e.message);});
  await p.goto('file://'+path.join(__dirname,'../hp_link3/ui/index.html'));
  await p.evaluate(()=>window.HPLinkRelations(Array.from({length:950},(_,i)=>({id:'r'+i,template:'D12',pair:'A ↔ B',status:i%40?'ok':'error',stations:['ends:0']}))));
  for(const id of ['auto','manual','library','other','rules','settings','recovery','checks','oneclick','quick']){
    await p.evaluate(id=>window.HPLinkNavigate(id),id);
    const sw=await p.evaluate(()=>document.documentElement.scrollWidth);
    if(sw>w+1){bad++;console.log('TRÀN NGANG',w,id,sw);}
  }
  const n=await p.evaluate(()=>{window.HPLinkNavigate('recovery');return document.querySelectorAll('#content button').length;});
  if(n>200){bad++;console.log('Khôi phục: quá nhiều nút',n);}
  await p.close();
}
// A configuration saved before 3.38 (Dogbone without D1 / D2 cut type) gets the two fields.
{const p=await b.newPage({viewport:{width:560,height:900}});
  await p.addInitScript(()=>{window.sketchup=new Proxy({},{get:()=>()=>{}})});
  p.on('pageerror',e=>{bad++;console.log('LỖI',e.message);});
  await p.goto('file://'+path.join(__dirname,'../hp_link3/ui/index.html'));
  const labels=await p.evaluate(()=>{const cfg=JSON.parse(JSON.stringify(window.HPLinkCatalog));
    for(const t of cfg.templates)if(t.oneclick_type==='dogbone')t.fields=t.fields.filter(f=>!/^holeD[12]\.cutType$/.test(f.key));
    window.HPLinkBoot({config:cfg,page:'library',selection:{count:0,names:[],key:'',model_id:'1'}});
    [...document.querySelectorAll('.family-tabs button')].find(x=>x.textContent==='Dogbone').click();
    return [...document.querySelectorAll('.parameter-fields label span')].map(s=>s.textContent);});
  for(const l of ['Kiểu cắt D1','Kiểu cắt D2'])if(!labels.includes(l)){bad++;console.log('Thiếu ô',l);}
  if(labels.filter(l=>l.startsWith('Mặt đối diện (khoan')).length!==2){bad++;console.log('Cần 2 ô Mặt đối diện (D1, D2)',labels);}
  if(labels.includes('Mặt đối diện')){bad++;console.log('Ô Mặt đối diện chung vẫn hiện');}
  // A template ticked as a whole in 3.38 ticks D1 and D2.
  const moved=await p.evaluate(()=>{const cfg=JSON.parse(JSON.stringify(window.HPLinkCatalog));
    for(const t of cfg.templates)if(t.oneclick_type==='dogbone'){t.fields=t.fields.filter(f=>!/^holeD[12]\.(cutType|opposite)$/.test(f.key));t.fields.find(f=>f.key==='opposite').value=true;}
    window.HPLinkBoot({config:cfg,page:'library',selection:{count:0,names:[],key:'',model_id:'1'}});
    const saved=JSON.parse(localStorage.getItem('hp_link3_config'));const t=saved.templates.find(t=>t.oneclick_type==='dogbone');
    return ['opposite','holeD1.opposite','holeD2.opposite'].map(k=>t.fields.find(f=>f.key===k).value);});
  if(JSON.stringify(moved)!=='[false,true,true]'){bad++;console.log('Chuyển Mặt đối diện cũ sai',moved);}
  await p.close();}
await b.close();console.log(bad?bad+' lỗi':'Giao diện: OK');process.exit(bad?1:0);})();
