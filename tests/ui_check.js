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
await b.close();console.log(bad?bad+' lỗi':'Giao diện: OK');process.exit(bad?1:0);})();
