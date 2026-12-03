(function () {
  'use strict';
  const $ = id => document.getElementById(id), copy = x => JSON.parse(JSON.stringify(x));
  let config = copy(window.HPLinkCatalog), page = window.sketchup ? 'auto' : 'quick', selected = 'cam12', ruleGroup = 'Tủ / tủ trang trí';
  let simulation = {span:600,thickness:17.5,diameter:'12',depth:'14',offset:'50',ranges:'100:1,600:2,1200:3,1500:4,2000:5',maxGap:400};
  const recoveryView={kind:'bad',text:'',shown:40};
  let nativeReport = null, originalOneClick = null, faceSign = 1, ruleSet = null, relations=[];
  function el(tag, text, className) { const n = document.createElement(tag); if (text != null) n.textContent = text; if (className) n.className = className; return n; }
  function toast(text) { $('toast').textContent=text; $('toast').style.display='block'; clearTimeout(toast.timer); toast.timer=setTimeout(()=>$('toast').style.display='none',4500); }
  function validConfig(v) {
    if (!v || v.schema !== 'hp-link/1' || v.mode !== 'rc' || !Array.isArray(v.templates) || !Array.isArray(v.rules) || !Array.isArray(v.settings)) throw Error('Không phải cấu hình HP LINK phiên bản 1');
    if (v.templates.length<1 || v.templates.length>100 || v.rules.length>3000 || v.settings.length>100) throw Error('Cấu hình vượt giới hạn');
    const ids = new Set();
    for (const t of v.templates) {
      if (typeof t.id!=='string' || ids.has(t.id) || typeof t.name!=='string' || typeof t.family!=='string' || !Array.isArray(t.fields) || t.fields.length>100) throw Error('Mẫu không hợp lệ hoặc trùng ID');
      ids.add(t.id);
    }
    const fields=[...v.templates.flatMap(t=>t.fields),...v.settings];
    for(const f of fields) {
      if(typeof f.key!=='string' || typeof f.label!=='string' || !['text','select','template','checkbox'].includes(f.kind) || !['string','number','boolean'].includes(typeof f.value) || String(f.value).length>1000 || (f.choices && (!Array.isArray(f.choices) || f.choices.length>100))) throw Error('Trường mẫu không hợp lệ');
    }
    for (const r of v.rules) if(typeof r.group!=='string' || typeof r.name!=='string' || typeof r.id!=='string' || typeof r.template!=='string' || typeof r.enabled!=='boolean') throw Error('Quy luật không hợp lệ');
    for(const key of ['edge_codes','groove_codes']) if(!Array.isArray(v[key]) || v[key].length>100 || v[key].some(s=>typeof s!=='string')) throw Error('Danh mục mã không hợp lệ');
    // Settings added in later versions are filled in from the built-in catalog.
    v.settings=v.settings.filter(x=>!['write_oneclick_edge','oneclick_native_records'].includes(x.key));
    for(const f of window.HPLinkCatalog.settings)if(!v.settings.some(x=>x.key===f.key))v.settings.push(copy(f));
    // Dogbone templates made before 3.38 get the cut type of their D1 / D2 holes (Khoan).
    const dogbone=window.HPLinkCatalog.templates.find(t=>t.oneclick_type==='dogbone');
    // 3.39: "Mặt đối diện" of each hole; a template ticked as a whole (3.38) ticks both.
    if(dogbone)for(const t of v.templates.filter(t=>t.oneclick_type==='dogbone')){
      const whole=t.fields.find(f=>f.key==='opposite');
      for(const slot of ['holeD1','holeD2'])for(const key of [slot+'.cutType',slot+'.opposite']){
        const src=dogbone.fields.find(f=>f.key===key);if(!src||t.fields.some(f=>f.key===key))continue;
        const add=copy(src);if(key.endsWith('.opposite')&&whole&&whole.value===true)add.value=true;
        let at=-1;t.fields.forEach((f,i)=>{if(f.key.startsWith(slot+'.'))at=i;});t.fields.splice(at<0?t.fields.length:at+1,0,add);
      }
      if(whole&&whole.value===true)whole.value=false;
    }
    return v;
  }
  try { const saved=localStorage.getItem('hp_link3_config'); if(saved)config=validConfig(JSON.parse(saved)); } catch(e) { /* A local browser can restrict storage; current session still works. */ }
  function persist() { savedMark(); if(window.sketchup?.hp_link_config){clearTimeout(persist.nativeTimer);persist.nativeTimer=setTimeout(()=>window.sketchup.hp_link_config(JSON.stringify(config)),180);} try { localStorage.setItem('hp_link3_config',JSON.stringify(config)); } catch(e) { toast('Trình duyệt không lưu cục bộ được; dùng Xuất cấu hình để giữ thay đổi.'); } }
  function savedMark(){const m=document.querySelector('.save-state');if(!m)return;m.textContent='✓ Đã lưu';m.classList.add('show');clearTimeout(savedMark.t);savedMark.t=setTimeout(()=>m.classList.remove('show'),1400);}
  function saveText(name,text){if(window.sketchup?.hp_link_save_file){window.sketchup.hp_link_save_file(name,text);return;}const blob=new Blob([text],{type:'text/plain;charset=utf-8'}),url=URL.createObjectURL(blob),a=el('a');a.href=url;a.download=name;a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);}
  function download(name, value) { saveText(name,JSON.stringify(value,null,2)); }
  $('export').onclick=()=>{download('HP_LINK_settings.json',config);toast('Đã xuất cấu hình HP LINK. Để xuất .data OneClick, dùng trang Tích hợp OneClick.');};
  $('import').onclick=()=>$('file').click();
  $('file').onchange=async e=>{const file=e.target.files[0];if(!file)return;try{if(file.size>1048576)throw Error('Giới hạn cấu hình 1 MiB');const next=validConfig(JSON.parse(await file.text()));config=copy(next);selected=config.templates[0].id;ruleGroup=config.rules[0]?.group||'Tủ / tủ trang trí';persist();render();toast('Đã nhập cấu hình HP LINK.');}catch(err){toast(err.message);}e.target.value='';};
  const pages=[['auto','Liên kết tự động','LIÊN KẾT TỰ ĐỘNG','Sinh liên kết tự động.'],['manual','Liên kết thủ công','LIÊN KẾT THỦ CÔNG','Tạo liên kết thủ công.'],['quick','Liên kết nhanh','THAO TÁC NHANH','Liên kết theo từng tấm.'],['library','Liên kết giữa 2 tấm','CÀI ĐẶT LIÊN KẾT','Thiết lập liên kết giữa hai tấm.'],['other','Liên kết khác','CÀI ĐẶT LIÊN KẾT KHÁC','Nẹp, rãnh, layer và đường gia công.'],['recovery','Khôi phục liên kết','THEO DÕI LIÊN KẾT','Giữ liên kết khi OneClick dựng lại tủ.'],['rules','Quy luật tự động','BỘ QUY LUẬT','Đúng mẫu cho đúng chi tiết.'],['checks','Kiểm tra & khảo sát','KIỂM TRA','Hiểu model trước khi gia công.'],['oneclick','Tích hợp OneClick','QUY TRÌNH CNC','Giữ quy trình OneClick của xưởng.'],['settings','Cài đặt chung','CÀI ĐẶT','Thiết lập một lần cho xưởng.']];
  function button(text, handler, cls) { const b=el('button',text,cls);b.type='button';b.onclick=handler;return b; }
  function uuid(){const bytes=crypto.getRandomValues(new Uint8Array(16));bytes[6]=(bytes[6]&15)|64;bytes[8]=(bytes[8]&63)|128;const hex=Array.from(bytes,b=>b.toString(16).padStart(2,'0')).join('');return hex.slice(0,8)+'-'+hex.slice(8,12)+'-'+hex.slice(12,16)+'-'+hex.slice(16,20)+'-'+hex.slice(20);}
  function card(title, note) { const c=el('section',null,'card');c.append(el('h2',title));if(note)c.append(el('p',note));return c; }
  function field(label,value,onChange,kind='text',options=[]) {
    const wrapper=el('label',null,kind==='checkbox'?'check':'field');let input;
    if(kind==='select'){input=el('select');for(const [v,t] of options){const o=el('option',t);o.value=v;input.append(o);}input.value=String(value);}
    else if(kind==='textarea'){input=el('textarea');input.rows=3;input.value=String(value);}
    else{input=el('input');input.type=kind==='checkbox'?'checkbox':kind==='color'?'color':'text';if(kind==='checkbox')input.checked=Boolean(value);else input.value=String(value);}
    if(kind==='checkbox')wrapper.append(input,el('span',label));else wrapper.append(el('span',label),input);
    input.setAttribute('aria-label',label);
    input.addEventListener(['text','textarea','color'].includes(kind)?'input':'change',()=>onChange(kind==='checkbox'?input.checked:input.value));return wrapper;
  }
  function templateOptions(){return config.templates.map(t=>[t.id,t.name]);}
  function quick() {
    const columns=el('div',null,'columns'),left=el('div'),right=el('div');columns.append(left,right);
    const inputCard=card('Thử thay kích thước','Mô phỏng một hàng lỗ trên tấm chữ nhật. Sơ đồ không thể hiện hình dạng cam/dogbone thực hoặc hai tấm tiếp xúc.');left.append(inputCard);
    const form=el('div',null,'form-grid');inputCard.append(form);
    for(const [key,label] of [['span','Chiều dài tiếp xúc (mm)'],['thickness','Độ dày tấm (mm)'],['offset','Cách hai đầu (mm)'],['diameter','Đường kính lỗ (mm)'],['depth','Độ sâu (mm / công thức)'],['maxGap','Bước tối đa ngoài ngưỡng (mm)']])form.append(field(label,simulation[key],value=>{simulation[key]=value;draw();}));
    inputCard.append(field('Quy luật số lượng theo chiều dài',simulation.ranges,value=>{simulation.ranges=value;draw();}));
    inputCard.append(button('Ví dụ: 600 → 900 mm',()=>{simulation.span=Number(simulation.span)===600?900:600;render();},'primary'));
    const tip=card('Khi OneClick đổi kích thước','Thiết kế liên kết bám tấm và đoạn tiếp xúc. Giữ đường kính phụ kiện, tính lại vị trí và công thức độ sâu.');
    tip.append(el('p','Ví dụ H = pt/2; sâu = pt-4. Công thức dùng độ dày của tấm nhận lỗ.'));left.append(tip);
    const preview=card('Bố trí dự kiến','Thay kích thước bên trái để xem số lượng và khoảng cách cập nhật.');const result=el('div');preview.append(result);right.append(preview);
    const workflow=card('Thao tác trên model — thiết kế đề xuất');workflow.append(el('p','Chọn cụm tủ / hai tấm → chọn mẫu → xem trước → áp dụng → kiểm tra → xuất bằng OneClick.'));workflow.append(button('Xem các mẫu liên kết',()=>{page='library';render();}));right.append(workflow);
    function draw(){result.replaceChildren();try{const plan=window.HPLinkMath.layout(simulation);const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');svg.setAttribute('viewBox','0 0 660 260');svg.setAttribute('role','img');svg.setAttribute('aria-label','Sơ đồ hàng lỗ mô phỏng');
      function shape(tag,attrs,text){const n=document.createElementNS(svg.namespaceURI,tag);for(const[k,v]of Object.entries(attrs))n.setAttribute(k,String(v));if(text)n.textContent=text;svg.append(n);}
      shape('rect',{x:40,y:65,width:580,height:95,rx:3,fill:'#e0e8ed',stroke:'#91a3b4'});shape('line',{x1:40,y1:115,x2:620,y2:115,stroke:'#b0becc','stroke-dasharray':'4 4'});
      plan.positions.forEach((p,i)=>{const x=40+p/plan.span*580;shape('circle',{cx:x,cy:115,r:Math.max(2.5,plan.diameter/plan.span*290),fill:'#fff',stroke:'#245cdf','stroke-width':2});shape('text',{x,y:94,'text-anchor':'middle',fill:'#3560a5','font-size':12},String(i+1));});
      shape('line',{x1:40,y1:195,x2:620,y2:195,stroke:'#708297'});shape('text',{x:330,y:220,'text-anchor':'middle',fill:'#66768a','font-size':13},plan.span+' mm · Ø'+plan.diameter+' · sâu '+plan.depth);
      const box=el('div',null,'preview');box.append(svg);result.append(box);const metrics=el('div',null,'metrics');for(const[v,label]of [[plan.count,'vị trí'],[plan.diameter+' mm','đường kính'],[plan.depth+' mm','độ sâu']]){const m=el('div',null,'metric');m.append(el('strong',v),el('span',label));metrics.append(m);}result.append(metrics,el('div',plan.positions.map(p=>Number(p.toFixed(3))+' mm').join(' · '),'coords'),el('p','Chỉ kiểm tra biên một chiều và khoảng giữa lỗ. Chưa kiểm tra tiếp xúc 3D, rãnh, bản lề hay đầu ra CNC.'));}catch(e){result.append(el('div',e.message,'error'));}}
    draw();return columns;
  }
  // Joints between two boards and the other templates (banding, grooves, layers) are one
  // page with a switch, as they are one library.
  function librarySwitch(){const sw=el('div',null,'segmented');sw.append(button('Liên kết giữa 2 tấm',()=>navigate('library'),page==='library'?'active':''),button('Dán cạnh, rãnh, layer…',()=>navigate('other'),page==='other'?'active':''));return sw;}
  function library(){const w=el('div');w.append(librarySwitch(),settingsUI.library(false));return w;}
  function other(){const w=el('div');w.append(librarySwitch(),settingsUI.library(true));return w;}
  // Rule table laid out as OneClick's "Quy luật liên kết tự động" (setting .data:
  // automatic_connection_rule_sets[].products / back_groove / edge_banding / anti_warp).
  // Checkboxes select rows for "Chọn nhanh liên kết"; a rule is on when it has a template.
  const RULE_TABS=[['wardrobe','Tủ áo / tủ trang trí'],['plastic','Tủ nhựa'],['bed','Giường'],['wall','Các hệ vách'],['drawer','Các loại hộc kéo'],['unidentified','Tấm chưa xác định'],['edge_banding','Dán cạnh'],['back_groove','Rãnh hậu'],['anti_warp','Thao tác trên một tấm']];
  const RULE_GROUPS={wardrobe:'Tủ / tủ trang trí',plastic:'Tủ nhựa',bed:'Giường',wall:'Vách',drawer:'Hộc kéo',unidentified:'Tấm chưa xác định'};
  const PANEL_KEYS=['bat_vit_khong_lo_vit','hoi_noc','hoi_day','hoi_tam_dung','hoi_tam_di_dong','chia_noc_day','chia_ngang_chia_dung_tiep_xuc','chia_ngang_chia_dung_cat_nhau','len_chan','len_chan_hoi','len_noc_noc','len_noc_hoi','hoi_hau','chia_ngang_hau','chia_dung_hau','noc_day_hau','hop_goc'];
  const RULE_KEYS={wardrobe:PANEL_KEYS,plastic:PANEL_KEYS,bed:PANEL_KEYS,wall:PANEL_KEYS,drawer:['ranh_day_ngan_keo'],unidentified:['tam_chua_xac_dinh_tiep_xuc']};
  const DOOR_KEYS={wardrobe:['ban_le'],plastic:['ban_le'],bed:['ban_le'],wall:['ban_le']};
  const RULE_NAMES={bat_vit_khong_lo_vit:'Bắt vít tấm không lộ vít',hop_goc:'Hộp góc sau (corner_back) – hồi / nóc / đợt',hoi_noc:'Hồi trái / phải – nóc',hoi_day:'Hồi trái / phải – đáy',hoi_tam_dung:'Hồi trái / phải – đợt cố định',hoi_tam_di_dong:'Hồi trái / phải – đợt di động',chia_noc_day:'Tấm chia đứng – nóc / đáy',chia_ngang_chia_dung_tiep_xuc:'Chia ngang / chia đứng – tiếp xúc thông thường',chia_ngang_chia_dung_cat_nhau:'Chia ngang / chia đứng – cắt qua nhau',len_chan:'Len chân – tấm đáy',len_chan_hoi:'Len chân – hồi trái / phải',len_noc_noc:'Len nóc – tấm nóc',len_noc_hoi:'Len nóc – hồi trái / phải',hoi_hau:'Hồi trái / phải – hậu',chia_ngang_hau:'Chia ngang / đợt – hậu',chia_dung_hau:'Chia đứng – hậu',noc_day_hau:'Nóc / đáy – hậu',ban_le:'Bản lề',ranh_day_ngan_keo:'Rãnh đáy ngăn kéo',tam_chua_xac_dinh_tiep_xuc:'Hai tấm chưa xác định tiếp xúc',back_groove:'Rãnh hậu',edge_banding:'Dán cạnh'};
  const BACK_NOTE='Hậu dày (hậu 17 lọt giữa các tấm): liên kết cạnh–mặt với hậu. Để Không liên kết thì hậu chỉ theo Rãnh hậu.';
  const RULE_NOTES={bat_vit_khong_lo_vit:'Chỉ thay liên kết cố định trên tấm được chỉ định bắt vít không lộ vít. HP LINK chưa sinh thao tác này.',hoi_hau:BACK_NOTE,chia_ngang_hau:BACK_NOTE,chia_dung_hau:BACK_NOTE,noc_day_hau:BACK_NOTE,hop_goc:'Tấm hộp góc sau trên của OneClick (corner_back) với hồi (cả chỗ hồi khuyết), nóc, đợt và với nhau. Mặc định lấy mẫu của Hồi – nóc.'};
  const RULE_ROLES=[['side','Hồi / hông'],['top','Nóc'],['bottom','Đáy'],['shelf_fixed','Đợt cố định'],['shelf_mobile','Đợt di động'],['divider','Chia đứng'],['back','Hậu'],['door','Cánh'],['plinth','Len chân / thanh chân'],['plinth_top','Len nóc'],['drawer_part','Thành hộc kéo'],['drawer_bottom','Đáy hộc kéo'],['corner','Hộp góc sau (corner)'],['unknown','Chưa xác định']];
  const uid=()=>(crypto.randomUUID?crypto.randomUUID():Date.now().toString(36)+Math.random().toString(36).slice(2));
  let ruleTab='wardrobe',ruleChecked=new Set(),ruleDraft={role_a:'side',role_b:'shelf_fixed',template:'none',name:''};
  const roleLabel=r=>(RULE_ROLES.find(x=>x[0]===r)||[0,r])[1];
  function ruleRow(set,product,key){
    let r=config.rules.find(x=>x.set_id===set.id&&(x.product||null)===product&&x.key===key);
    if(!r){
      // Doors keep their hinges: Bản lề starts on the plain "… A" hinge template (as before).
      const hinge=key==='ban_le'?config.templates.find(t=>t.oneclick_type==='hinge'&&/\sA$/i.test(t.name.trim())&&!/K[IÍ]NH/i.test(t.name)):null;
      // The corner box starts on the cam / dowel of Hồi – nóc (as HP LINK does when the row is missing).
      const noc=key==='hop_goc'?config.rules.find(x=>x.set_id===set.id&&(x.product||null)===product&&x.key==='hoi_noc'&&x.enabled&&x.template!=='none'):null;
      const start=hinge?hinge.id:noc?noc.template:'none';
      r={id:set.id+'/'+(product?product+'/':'')+key,set_id:set.id,product,key,group:product?RULE_GROUPS[product]:RULE_NAMES[key],name:RULE_NAMES[key]||key,template:start,enabled:start!=='none'};
      config.rules.push(r);
    }
    return r;
  }
  function ruleOptions(key){
    const by=type=>config.templates.filter(t=>t.oneclick_type===type).map(t=>[t.id,t.name]);
    if(key==='edge_banding')return [['none','Không dán cạnh'],...by('edge_banding')];
    // Rãnh hậu may also be a cam / dowel / dogbone joint HP LINK can make (a thick back fixed between the sides).
    if(key==='back_groove'){const ok=t=>window.HPLinkWorkflows&&window.HPLinkWorkflows.supported(t,config.templates)&&['Cam','Khoan','Dogbone','Tổ hợp','Tùy chỉnh'].includes(t.family);return [['none','Không phay rãnh'],...by('groove'),...config.templates.filter(t=>!['edge_banding','groove','hinge','layer'].includes(t.oneclick_type)&&ok(t)).map(t=>[t.id,'Cam chốt: '+t.name])];}
    if(key==='ranh_day_ngan_keo')return [['none','Không phay rãnh'],...by('groove')];
    if(key==='ban_le')return [['none','Không liên kết'],...by('hinge')];
    return [['none','Không liên kết'],...config.templates.filter(t=>!['edge_banding','groove','hinge','layer'].includes(t.oneclick_type)).map(t=>[t.id,t.name])];
  }
  function setTemplate(r,v){r.template=v;r.enabled=v!=='none';}
  function ruleTable(set,title,rows,quickKey){
    const box=el('section',null,'card rule-box'),bar=el('div',null,'row');bar.append(el('h3',title));
    bar.append(field('Chọn nhanh liên kết','',v=>{if(!v)return;const picked=rows.filter(r=>ruleChecked.has(r.id));if(!picked.length)return toast('Tích chọn các quy luật trước.');for(const r of picked)setTemplate(r,v);persist();render();},'select',[['','Hãy chọn quy luật trước'],...ruleOptions(quickKey)]));
    box.append(bar);
    const table=el('table'),hr=el('tr'),all=el('input');all.type='checkbox';all.checked=rows.length>0&&rows.every(r=>ruleChecked.has(r.id));all.setAttribute('aria-label','Chọn tất cả');
    all.onchange=()=>{for(const r of rows)all.checked?ruleChecked.add(r.id):ruleChecked.delete(r.id);render();};
    const th=el('th');th.append(all);hr.append(th,el('th','Quy luật'),el('th','Mẫu'),el('th',''));table.append(hr);
    for(const r of rows){
      const row=el('tr'),cb=el('input');cb.type='checkbox';cb.checked=ruleChecked.has(r.id);cb.setAttribute('aria-label','Chọn '+r.name);cb.onchange=()=>{cb.checked?ruleChecked.add(r.id):ruleChecked.delete(r.id);};
      const c0=el('td');c0.append(cb);const c1=el('td');c1.append(el('div',r.name));
      c1.append(el('small',r.custom?roleLabel(r.role_a)+' – '+roleLabel(r.role_b)+' · quy luật riêng HP LINK':r.key,'muted'));
      if(RULE_NOTES[r.key])c1.append(el('div',RULE_NOTES[r.key],'muted'));
      const c2=el('td');const sel=field('',r.enabled?r.template:'none',v=>{setTemplate(r,v);persist();},'select',ruleOptions(r.key));c2.append(sel);
      const c3=el('td');if(r.custom)c3.append(button('Xóa',()=>{config.rules=config.rules.filter(x=>x!==r);persist();render();},'danger'));
      row.append(c0,c1,c2,c3);table.append(row);
    }
    box.append(table);return box;
  }
  function antiWarp(set){
    const a=set.anti_warp=set.anti_warp||{bottom:'',depth:'',diameter:'',edge:75,enabled:false,length:1550,tool:''};
    const box=card('Chống cong vênh','Thao tác trên một tấm của OneClick (anti_warp). Lưu và xuất lại cho OneClick; HP LINK chưa tự sinh đường chống cong.');
    const num=v=>{const n=Number(v);return v===''||!Number.isFinite(n)?v:n;};
    box.append(field('Bật chống cong vênh',a.enabled,v=>{a.enabled=v;persist();},'checkbox'));
    for(const[key,label]of [['length','Chiều dài tấm tối thiểu (mm)'],['edge','Cách mép (mm)'],['diameter','Đường kính dao'],['depth','Độ sâu'],['bottom','Chừa đáy'],['tool','Tên dao']])box.append(field(label,a[key]??'',v=>{a[key]=key==='tool'?v:num(v);persist();}));
    return box;
  }
  function rules(){
    const c=card('Quy luật liên kết tự động','Theo chuẩn bộ quy luật OneClick (Cài đặt → Quy luật liên kết tự động). Nhập .data của OneClick ở trang Tích hợp OneClick; xuất lại .data mang theo các thay đổi ở đây.');
    config.rule_sets=config.rule_sets||[];
    if(!config.rule_sets.length)config.rule_sets.push({id:uid(),name:'Bộ quy luật 1',code:'',anti_warp:{bottom:'',depth:'',diameter:'',edge:75,enabled:false,length:1550,tool:''},back_groove:null,edge_banding:null,products:{bed:{},drawer:{},plastic:{},unidentified:{},wall:{},wardrobe:{}}});
    if(!config.rule_sets.some(s=>s.id===ruleSet))ruleSet=config.rule_sets[0].id;
    const set=config.rule_sets.find(s=>s.id===ruleSet),before=config.rules.length;
    const layout=el('div',null,'rule-layout single'),side=el('div',null,'rule-sets'),main=el('div',null,'rule-main');
    const sh=el('div',null,'row set-bar');sh.append(el('h3','Bộ quy luật'));
    sh.append(button('+ Thêm',()=>{const id=uid();config.rule_sets.push({id,name:'Bộ quy luật '+(config.rule_sets.length+1),code:'',anti_warp:copy(set.anti_warp||{edge:75,enabled:false,length:1550}),back_groove:null,edge_banding:null,products:{bed:{},drawer:{},plastic:{},unidentified:{},wall:{},wardrobe:{}}});ruleSet=id;ruleChecked.clear();persist();render();},'primary'));
    sh.append(button('🗑',()=>{if(config.rule_sets.length<2)return toast('Cần giữ ít nhất một bộ quy luật.');if(!confirm('Xóa "'+set.name+'"?'))return;config.rule_sets=config.rule_sets.filter(s=>s.id!==set.id);config.rules=config.rules.filter(r=>r.set_id!==set.id);ruleSet=config.rule_sets[0].id;persist();render();},'danger'));
    side.append(sh);
    // One compact chooser instead of a tall list of cards; a set can be copied to start a variant.
    const pick=el('select');pick.setAttribute('aria-label','Chọn bộ quy luật');for(const s of config.rule_sets){const o=el('option',s.name+(s.code?' · '+s.code:''));o.value=s.id;pick.append(o);}pick.value=set.id;pick.onchange=()=>{ruleSet=pick.value;ruleChecked.clear();render();};
    sh.insertBefore(pick,sh.children[1]);
    sh.insertBefore(button('Nhân bản',()=>{const id=uid();const twin=copy(set);twin.id=id;twin.name=set.name+' (bản sao)';config.rule_sets.push(twin);for(const r of config.rules.filter(r=>r.set_id===set.id))config.rules.push(Object.assign(copy(r),{id:r.id.replace(set.id,id),set_id:id}));ruleSet=id;persist();render();toast('Đã nhân bản bộ quy luật.');}),sh.lastChild);
    const names=el('div',null,'row');names.append(field('Tên',set.name,v=>{set.name=v;persist();}),field('Mã quy luật',set.code||'',v=>{set.code=v;persist();}));main.append(names);
    const tabs=el('div',null,'pill-tabs');for(const[k,label]of RULE_TABS)tabs.append(button(label,()=>{ruleTab=k;ruleChecked.clear();render();},k===ruleTab?'active':''));main.append(tabs);
    if(ruleTab==='anti_warp')main.append(antiWarp(set));
    else if(['edge_banding','back_groove'].includes(ruleTab))main.append(ruleTable(set,RULE_NAMES[ruleTab],[ruleRow(set,null,ruleTab)],ruleTab));
    else{
      const panel=[...RULE_KEYS[ruleTab].map(k=>ruleRow(set,ruleTab,k)),...config.rules.filter(r=>r.custom&&r.set_id===set.id&&r.product===ruleTab)];
      const grid=el('div',null,'rule-grid');grid.append(ruleTable(set,'Liên kết giữa các tấm',panel,'hoi_noc'));
      if(DOOR_KEYS[ruleTab])grid.append(ruleTable(set,'Quy luật cho cánh',DOOR_KEYS[ruleTab].map(k=>ruleRow(set,ruleTab,k)),'ban_le'));
      main.append(grid);
      const add=card('Thêm quy luật riêng (HP LINK)','Cặp vai trò bất kỳ dùng mẫu riêng, xét trước quy luật OneClick. Không xuất sang OneClick.');
      add.append(field('Tên quy luật',ruleDraft.name,v=>{ruleDraft.name=v;}),field('Vai trò tấm A',ruleDraft.role_a,v=>{ruleDraft.role_a=v;},'select',RULE_ROLES),field('Vai trò tấm B',ruleDraft.role_b,v=>{ruleDraft.role_b=v;},'select',RULE_ROLES),field('Mẫu',ruleDraft.template,v=>{ruleDraft.template=v;},'select',ruleOptions('hoi_noc')));
      add.append(button('+ Thêm quy luật',()=>{
        const pair=[ruleDraft.role_a,ruleDraft.role_b].sort().join();
        if(config.rules.some(r=>r.custom&&r.set_id===set.id&&r.product===ruleTab&&[r.role_a,r.role_b].sort().join()===pair))return toast('Đã có quy luật riêng cho cặp vai trò này.');
        const key='rieng_'+uid().replace(/-/g,'').slice(0,10);
        config.rules.push({id:set.id+'/'+ruleTab+'/'+key,set_id:set.id,product:ruleTab,key,group:RULE_GROUPS[ruleTab],name:ruleDraft.name.trim()||roleLabel(ruleDraft.role_a)+' – '+roleLabel(ruleDraft.role_b),template:ruleDraft.template,enabled:ruleDraft.template!=='none',custom:true,role_a:ruleDraft.role_a,role_b:ruleDraft.role_b});
        ruleDraft={role_a:'side',role_b:'shelf_fixed',template:'none',name:''};persist();render();toast('Đã thêm quy luật riêng.');
      },'primary'));
      main.append(add);
    }
    if(config.rules.length!==before)persist();
    main.append(button('Áp dụng vào vùng chọn',()=>navigate('auto'),'primary'));
    main.prepend(side);layout.append(main);c.append(layout);return c;
  }
  function checks(){const c=card('Khảo sát model SketchUp','Xuất báo cáo chỉ đọc trên vùng đang chọn; không tạo, xóa hoặc chuyển quyền quản lý liên kết cũ.');c.append(button('Cập nhật các liên kết RC',()=>{if(window.sketchup?.hp_link_update)window.sketchup.hp_link_update();else toast('Cần mở trong SketchUp.');},'primary'),button('Xuất JSON gia công tham chiếu',()=>{if(window.sketchup?.hp_link_export)window.sketchup.hp_link_export();else toast('Cần mở trong SketchUp.');}),button('Khảo sát OneClick (mẫu chuẩn) → JSON',()=>{if(window.sketchup?.hp_link_audit_oneclick)window.sketchup.hp_link_audit_oneclick();else toast('Cần mở trong SketchUp.');},'primary'),button('Khảo sát vùng chọn → JSON',()=>{if(window.sketchup?.hp_link_audit){window.sketchup.hp_link_audit();toast('Đang khảo sát vùng chọn.');}else toast('Chức năng này chạy trong SketchUp sau khi cài gói RBZ thiết kế.');},'primary'));if(nativeReport)c.append(el('div',nativeReport,'coords'));
    const statuses=el('div',null,'status-list');for(const [title,note] of [['Kích thước gia công','Sâu, đường kính, dao và số lượt hợp lệ.'],['Vị trí trên tấm','Đúng biên thật và khoảng mép; không chồng lỗ/rãnh.'],['Tấm và mặt tham chiếu','Còn tồn tại sau OneClick dựng lại tấm.'],['Xung đột phụ kiện','Tránh bản lề, ray, rãnh, vít trên cả hai tấm.'],['Trạng thái cập nhật','Không còn liên kết cũ hoặc việc đang chờ.'],['OneClick nhận dữ liệu','Đối chiếu operation, dao, mặt và G-code chuẩn.']]){const n=el('div',null,'status-item');n.append(el('strong',title),el('span',note),el('span','Tiêu chí thiết kế · chưa chạy trên model'));statuses.append(n);}const criteria=card('Các kiểm tra phải có trước khi xuất');criteria.append(statuses);const wrap=el('div');wrap.append(c,criteria);return wrap;}
  function oneclick(){const c=card('HP LINK tạo liên kết. OneClick xuất CNC.','Dành cho workflow hiện tại của xưởng. Chưa xác nhận adapter tương thích.');const flow=el('div',null,'flow');for(const [i,text] of ['Tấm OneClick','Quan hệ HP LINK','Tái tạo sau resize','Kiểm tra gia công','OneClick → CNC'].entries()){if(i)flow.append(el('b','→'));flow.append(el('span',text));}c.append(flow);const bullets=el('ul');for(const text of ['Đọc được giao diện và tài liệu của các gói RBZ; lõi Ruby .rbe đang mã hóa.','Tài liệu Cabinet 4.4.2 mô tả Document#save!, Renderer và Fittings::Record. Đây là thông tin cấu trúc, chưa chứng minh API bên ngoài ổn định.','Tách adapter cho model legacy và tài liệu OCC mới. Không ghi dữ liệu của phiên bản mới vào model cũ chỉ dựa trên tên file RBZ.','Cần lưu quan hệ ở tầng dữ liệu có thể tái tạo sau redraw; observer hình học là lớp phát hiện thay đổi và kiểm tra bổ sung.','Đầu ra tag/contour/mặt/dao phải đối chiếu OneClick thật. Không gọi callback riêng hoặc xuất G-code khi chưa xác minh.','Cấu hình HP LINK JSON trong giao diện này chưa phải định dạng import cho OneClick.'])bullets.append(el('li',text));c.append(bullets,el('div','Tình trạng: hình học HP LINK chưa được OneClick xác minh. Xuất .data chỉ trao đổi cấu hình, không tạo G-code.','design-notice'));
    const dataCard=card('Nhập / xuất cấu hình OneClick .data','Nạp file .data cài đặt hoặc file nesting .data của OneClick (đều chứa bộ quy tắc và mẫu). Nạp bản .data gốc để giữ nguyên post processor, bộ quy luật và các trường ngoài mẫu liên kết. File gốc chỉ nằm trong bộ nhớ phiên mở giao diện.');
    const upload=el('input');upload.type='file';upload.accept='.data';upload.setAttribute('aria-label','Nạp cấu hình OneClick data');
    upload.onchange=async()=>{const file=upload.files[0];if(!file)return;try{if(file.size>48*1048576)throw Error('Giới hạn 48 MiB');const raw=window.HPLinkOneClickData.readData(await file.text());const next=window.HPLinkOneClickData.fromData(raw,window.HPLinkCatalog);config=validConfig(next);originalOneClick=raw;selected=config.templates[0].id;persist();render();const missing=config.rules.filter(r=>r.missing_template).length;toast('Đã nạp '+config.templates.length+' mẫu, '+(config.rule_sets||[]).length+' bộ quy tắc từ OneClick.'+(missing?' '+missing+' quy tắc tham chiếu mẫu không có trong file đã tắt.':'')+(config.rule_sets_kept?' File không có bộ quy tắc: giữ bộ quy tắc hiện tại.':''));}catch(e){toast(e.message);}};dataCard.append(upload);
    if(originalOneClick)dataCard.append(el('p','Đã nạp file gốc. Có thể chỉnh mẫu rồi xuất .data. Các thay đổi mẫu và bộ quy luật sẽ được ghi vào .data; post processor được giữ nguyên.'));
    dataCard.append(button('Xuất .data cho OneClick',()=>{try{saveText('HP_LINK_OneClick_settings.data',window.HPLinkOneClickData.writeData(originalOneClick,config));toast('Đã tạo file .data. Import trong OneClick và đối chiếu mẫu trước khi gia công.');}catch(e){toast(e.message);}},'primary'));
    const wrap=el('div');wrap.append(c,dataCard);return wrap;}
  function recovery(){
    const c=card('Quản lý và khôi phục liên kết','Xóa theo từng vị trí, cả quan hệ hoặc toàn bộ trong đối tượng đang chọn. Các lệnh chỉ xóa biên dạng HP LINK; Undo để hoàn tác.');
    const native=(name,payload)=>{if(!window.sketchup?.[name])return toast('Mở trong SketchUp để quản lý liên kết.');if(payload)window.sketchup[name](JSON.stringify(payload));else window.sketchup[name]();};
    c.append(button('Làm mới danh sách',()=>native('hp_link_relations')),button('Cập nhật và khôi phục',()=>native('hp_link_update'),'primary'),button('🎯 Xóa vị trí liên kết (bấm trên model)',()=>native('hp_link_delete_station'),'danger'),button('Xóa tất cả trong đối tượng',()=>native('hp_link_remove'),'danger'),button('⇅ Đảo mặt cam — một vị trí',()=>window.sketchup?.hp_link_flip?window.sketchup.hp_link_flip(false):toast('Mở trong SketchUp.')),button('⇅ Đảo mặt cam — cả liên kết',()=>window.sketchup?.hp_link_flip?window.sketchup.hp_link_flip(true):toast('Mở trong SketchUp.')),button('✥ Di chuyển liên kết',()=>native('hp_link_move')));
    c.append(el('p','Xóa vị trí: bấm nút (hoặc icon đỏ trên toolbar HP LINK) rồi rê chuột vào cam/chốt/mộng/rãnh trên model — vị trí được tô đỏ, phần đi kèm trên tấm đối ứng tô cam — bấm để xóa. Không cần mở group, kể cả group lồng nhiều cấp. Esc để thoát, Ctrl+Z để hoàn tác. Xóa tất cả: chọn cụm/tấm rồi bấm, hoặc bấm nút khi chưa chọn gì rồi bấm vào cụm trên model (giữ Ctrl để chỉ chọn tấm dưới chuột).','muted'));
    if(!relations.length)c.append(el('p','Chưa có quan hệ HP LINK trong model hoặc chưa tải danh sách.'));
    // A project holds hundreds of relations: filter, search and show them 40 at a time
    // (problems first) instead of building every row and button at once.
    const bad=r=>!['ok','suppressed'].includes(r.status);
    const tools=el('div',null,'list-tools'),kind=el('select'),find=el('input');
    for(const[v,t]of [['bad','Cần xử lý ('+relations.filter(bad).length+')'],['suppressed','Tạm ngưng ('+relations.filter(r=>r.status==='suppressed').length+')'],['all','Tất cả ('+relations.length+')']]){const o=el('option',t);o.value=v;kind.append(o);}
    kind.value=recoveryView.kind;find.placeholder='Tìm theo mẫu hoặc tên tấm…';find.value=recoveryView.text;
    kind.onchange=()=>{recoveryView.kind=kind.value;recoveryView.shown=40;render();};
    find.oninput=()=>{recoveryView.text=find.value;recoveryView.shown=40;clearTimeout(find.t);find.t=setTimeout(()=>{render();const f=document.querySelector('.list-tools input');if(f){f.focus();f.setSelectionRange(f.value.length,f.value.length);}},250);};
    if(relations.length){tools.append(kind,find);c.append(tools);}
    const q=recoveryView.text.trim().toLowerCase();
    const list=relations.map((r,i)=>[r,i]).filter(([r])=>(recoveryView.kind==='all'||(recoveryView.kind==='bad'?bad(r):r.status==='suppressed'))&&(!q||((r.template||'')+' '+(r.pair||'')).toLowerCase().includes(q)));
    if(relations.length&&!list.length)c.append(el('p',recoveryView.kind==='bad'&&!q?'Không có liên kết nào cần xử lý. Chọn "Tất cả" để xem toàn bộ.':'Không có liên kết khớp.','muted'));
    list.slice(0,recoveryView.shown).forEach(([r,i])=>{
      const row=el('section',null,'relation-row');
      const message=r.status==='suppressed'?'Tạm ngưng theo cài đặt: '+r.suppressed_reason:r.status==='ok'?(r.anchored?'Đã lưu dấu; đang theo dõi thay đổi.':r.anchor_error?'Chưa lưu được dấu: '+r.anchor_error:'Chưa lưu dấu khôi phục; bấm Cập nhật.'):(r.error||'Cần kiểm tra liên kết.');
      row.append(el('h3',(i+1)+'. '+r.template+(r.pair?' · '+r.pair:'')),el('p',message,['ok','suppressed'].includes(r.status)?'muted':'error'));
      row.append(button(r.operation==='edge_banding'?'Gắn lại trên tấm đang chọn':'Gắn lại trên 2 tấm đang chọn',()=>native('hp_link_repair',{id:r.id})),button('Xóa toàn bộ quan hệ này',()=>native('hp_link_delete_relation',{id:r.id})));
      if((r.stations||[]).length){const more=el('details');more.append(el('summary','Xóa từng vị trí ('+r.stations.length+')'));r.stations.forEach((station,index)=>more.append(button('Vị trí '+(index+1)+' · '+station,()=>native('hp_link_delete_relation',{id:r.id,station}))));row.append(more);}
      c.append(row);
    });
    if(list.length>recoveryView.shown)c.append(button('Xem thêm ('+(list.length-recoveryView.shown)+' liên kết nữa)',()=>{recoveryView.shown+=40;render();}));
    return c;
  }
  // Settings grouped by what they act on, each with its unit and a short note; on / off
  // settings are switches. Unknown (newer) settings show at the end with their own label.
  const SETTING_GROUPS=[
    ['Cam / chốt / mộng','Ngưỡng để tạo liên kết cạnh – mặt.',[
      ['no_connector_dim','Chiều dài tối thiểu đoạn liên kết','mm','Đoạn tiếp xúc ngắn hơn thì không khoan (đo trên cạnh nối, như OneClick).'],
      ['no_connector_thick','Dày tối thiểu của tấm','mm'],
      ['no_fitting_gap','Khe hở tối thiểu trước mặt khoan','mm','Tấm cùng tủ đứng gần mặt cam hơn mức này: không lắp được phụ kiện.'],
      ['two_face_offset','Lệch liên kết hai mặt cùng tấm','mm','0 = tắt.']]],
    ['Mặt cam','Cam quay về phía nào của tấm.',[
      ['cam_face_hidden','Ưu tiên mặt khuất','toggle','Mặt áp vào tấm / tủ khác hoặc tường nhận cam; tấm quay trước – sau đặt cam mặt sau.'],
      ['cam_face_height','Cao đổi mặt cam','mm','Tấm ngang thấp hơn: cam quay xuống; cao hơn: quay lên.'],
      ['cam_face_datum','Đo cao từ','select',null,[['1','Mặt sàn (Z = 0)'],['0','Chân tủ']]]]],
    ['Bản lề','',[
      ['hinge_avoidance_clearance','Khoảng tránh bản lề','mm'],
      ['hinge_shelf_shift','Dời bản lề khi trùng đợt','mm','0 = tắt.'],
      ['hinge_flap_ratio','Cánh lật: bản lề cạnh trên khi rộng gấp','lần','0 = tắt; ví dụ 1.5.']]],
    ['Dán cạnh & rãnh','',[
      ['no_edge_thick','Dày tối thiểu để dán cạnh','mm'],
      ['min_edge_banding_length','Cạnh ngắn nhất được dán','mm'],
      ['groove_min_depth','Sâu rãnh tối thiểu','mm']]],
    ['Nhận diện & đầu ra','',[
      ['default_part_thickness','Dày chi tiết tham khảo','mm','Để nhận vai trò tấm, không thay độ dày thật.'],
      ['default_back_thickness','Dày hậu tham khảo','mm'],
      ['num_of_segment','Số đoạn đường tròn','đoạn'],
      ['auto_update','Tự cập nhật sau mỗi thao tác','toggle','Tắt: bấm Cập nhật khi xong — nhẹ máy, không chen vào lúc OneClick đổi kích thước.'],
      ['oneclick_edge_attributes','Ghi dán cạnh cho nesting OneClick','toggle'],
      ['output_oneclick_format','Đầu ra theo định dạng OneClick','toggle','Tắt: biên dạng HP cũ.']]]];
  function settingRow(f,label,unit,help,choices){
    const row=el('div',null,'set-row'),text=el('div',null,'set-text');text.append(el('label',label||f.label));if(help)text.append(el('small',help));
    const ctrl=el('div',null,'set-ctrl');
    const write=v=>{f.value=v;persist();};
    if(unit==='toggle'){const sw=el('label',null,'switch'),cb=el('input');cb.type='checkbox';cb.checked=Number(f.value)>0;cb.setAttribute('aria-label',label);cb.onchange=()=>write(cb.checked?1:0);sw.append(cb,el('span'));ctrl.append(sw);}
    else if(unit==='select'){const sel=el('select');for(const[v,t]of choices){const o=el('option',t);o.value=v;sel.append(o);}sel.value=String(Number(f.value)>0?1:0);sel.setAttribute('aria-label',label);sel.onchange=()=>write(Number(sel.value));ctrl.append(sel);}
    else{const inp=el('input');inp.type='number';inp.step='any';inp.min='0';inp.value=f.value;inp.setAttribute('aria-label',label);
      inp.oninput=()=>{const n=Number(inp.value);if(inp.value!==''&&Number.isFinite(n)&&n>=0){inp.classList.remove('bad');write(n);}else inp.classList.add('bad');};
      ctrl.append(inp);if(unit)ctrl.append(el('span',unit,'unit'));}
    row.append(text,ctrl);return row;
  }
  function settings(){
    const wrap=el('div',null,'settings-page'),grid=el('div',null,'settings-grid'),known=new Set();
    for(const[title,note,items]of SETTING_GROUPS){
      const c=card(title,note||null);for(const[key,label,unit,help,choices]of items){const f=config.settings.find(x=>x.key===key);if(!f)continue;known.add(key);c.append(settingRow(f,label,unit,help,choices));}
      grid.append(c);
    }
    const rest=config.settings.filter(f=>!known.has(f.key));
    if(rest.length){const c=card('Khác');for(const f of rest)c.append(settingRow(f,f.label,''));grid.append(c);}
    const backup=card('Sao lưu cấu hình','HP LINK 3 có bộ dữ liệu riêng, không dùng chung với các bản HP LINK cũ. Xuất ra file để mang sang máy khác; .data của OneClick ở mục Khác → Tích hợp OneClick.');
    const b=el('div',null,'buttons');b.append(button('Xuất cấu hình',()=>$('export').click()),button('Nhập cấu hình',()=>$('import').click()),button('Khôi phục thông số tham khảo',()=>{if(!confirm('Khôi phục toàn bộ cấu hình thiết kế?'))return;config=copy(window.HPLinkCatalog);selected=config.templates[0].id;persist();render();},'danger'));backup.append(b);grid.append(backup);
    const bar=el('div',null,'action-bar');bar.append(el('span','Thay đổi được lưu ngay. Bấm Áp dụng để tính lại liên kết đã có theo ngưỡng mới.','muted'),button('Áp dụng vào model',()=>{persist();if(window.sketchup?.hp_link_refresh_settings)window.sketchup.hp_link_refresh_settings(JSON.stringify(config));else toast('Mở trong SketchUp để cập nhật theo các ngưỡng mới.');},'primary'));
    wrap.append(grid,bar);return wrap;
  }
  function navigate(next){if(pages.some(p=>p[0]===next)){const changed=page!==next;page=next;render();if(changed)window.scrollTo(0,0);if(changed&&next==='recovery'&&window.sketchup?.hp_link_relations)window.sketchup.hp_link_relations();}}
  const NAV_MAIN=[['auto','Tự động'],['manual','Thủ công'],['library','Mẫu liên kết'],['rules','Quy luật'],['settings','Cài đặt']];
  const NAV_MORE=[['recovery','Khôi phục liên kết'],['checks','Kiểm tra & khảo sát'],['oneclick','Tích hợp OneClick'],['quick','Mô phỏng khoảng cách']];
  function renderNav(){
    const bar=$('workspacebar');bar.replaceChildren();
    for(const[id,label]of NAV_MAIN){const on=page===id||(id==='library'&&page==='other');const b=button(label,()=>navigate(id),'tab'+(on?' active':''));if(on)b.setAttribute('aria-current','page');bar.append(b);}
    const more=el('div',null,'more'),inMore=NAV_MORE.find(x=>x[0]===page);
    const toggle=button('Khác ▾',()=>more.classList.toggle('open'),'tab'+(inMore?' active':''));if(inMore)toggle.title=inMore[1];toggle.setAttribute('aria-haspopup','menu');
    const menu=el('div',null,'more-menu');menu.setAttribute('role','menu');
    for(const[id,label]of NAV_MORE){const b=button(label,()=>{more.classList.remove('open');navigate(id);},page===id?'active':'');b.setAttribute('role','menuitem');menu.append(b);}
    more.append(toggle,menu);bar.append(more,el('span',null,'save-state'));
    const crumb=$('crumb');if(crumb)crumb.textContent=inMore?'Khác › '+inMore[1]:'';
  }
  document.addEventListener('click',e=>{if(!e.target.closest('.more'))document.querySelectorAll('.more.open').forEach(m=>m.classList.remove('open'));});
  document.addEventListener('keydown',e=>{if(e.key==='Escape')document.querySelectorAll('.more.open').forEach(m=>m.classList.remove('open'));});
  function render(){const entry=pages.find(x=>x[0]===page);document.body.classList.toggle('workflow-mode',['auto','manual'].includes(page));document.body.classList.toggle('settings-mode',['library','other'].includes(page));$('heading').textContent=entry[3];$('eyebrow').textContent='HP LINK / '+entry[2];$('nav').replaceChildren();$('workspacebar').replaceChildren();renderNav();$('content').replaceChildren(({auto:workflowUI.autoPage,manual:workflowUI.manualPage,quick,library,other,recovery,rules,checks,oneclick,settings})[page]());if(window.sketchup?.hp_link_page)window.sketchup.hp_link_page(page);}
  const workflowUI=window.HPLinkWorkflows.create({el,card,field,button,toast,persist,navigate,getConfig:()=>config,setSelected:id=>{selected=id;},openTemplate:id=>{selected=id;navigate(window.HPLinkSettings.isOther(config.templates.find(t=>t.id===id))?'other':'library');}});
  const settingsUI=window.HPLinkSettings.create({el,card,field,button,persist,toast,navigate,getConfig:()=>config,getSelected:()=>selected,setSelected:id=>{selected=id;},uuid,copy,supported:t=>workflowUI.supported(t),selectManual:id=>workflowUI.selectTemplate(id)});
  window.HPLinkNavigate=navigate;
  window.HPLinkSelection=info=>workflowUI.selectionChanged(info);
  window.HPLinkWorkflowResult=result=>workflowUI.handleResult(result);
  window.HPLinkBoot=info=>{if(info.config){try{config=validConfig(info.config);}catch(e){toast('Cấu hình đã lưu không hợp lệ; dùng cấu hình hiện tại.');}}workflowUI.selectionChanged(info.selection);navigate(info.page||'auto');persist();};
  window.HPLinkRelations=rows=>{relations=rows;const errors=rows.filter(r=>!['ok','suppressed'].includes(r.status));const suppressed=rows.filter(r=>r.status==='suppressed').length;$('linkstatus').textContent=errors.length?errors.length+' liên kết cần khôi phục. Mở Khôi phục liên kết để xem.':rows.length?rows.length+' liên kết · '+rows.filter(r=>r.anchored).length+' đã lưu dấu khôi phục'+(suppressed?' · '+suppressed+' tạm ngưng theo cài đặt':'')+'.':'';$('linkstatus').className=errors.length?'link-status error':'link-status';$('linkstatus').onclick=errors.length?()=>navigate('recovery'):null;if(errors.length)$('linkstatus').textContent=errors.length+' liên kết cần khôi phục — bấm để xem.';if(page==='recovery')render();};
  window.HPLinkNativeResult=(text)=>{nativeReport=text;toast(text);};
  window.HPLinkAuditDone=(summary)=>{nativeReport=summary;page='checks';render();};
  render();
  if(window.sketchup?.hp_link_ready)window.sketchup.hp_link_ready();
})();
