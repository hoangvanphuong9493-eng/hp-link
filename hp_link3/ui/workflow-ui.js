(function(root){
  'use strict';
  const roles=[['auto','Tự nhận diện'],['side','Hồi / hông'],['top','Nóc'],['bottom','Đáy'],['shelf','Đợt chưa phân loại'],['shelf_fixed','Đợt cố định'],['shelf_mobile','Đợt di động'],['divider','Chia đứng'],['door','Cánh'],['back','Hậu'],['corner','Hộp góc sau (corner)'],['no_hole','Không khoan (OneClick)'],['unknown','Chưa xác định']];
  const products=[['wardrobe','Tủ áo / tủ trang trí'],['plastic','Tủ nhựa'],['bed','Giường'],['wall','Vách'],['drawer','Hộc kéo'],['unidentified','Tấm chưa xác định']];
  function supported(template,catalog,seen=[]){
    if(!template)return false;
    if(['Cam','Khoan','Dogbone','Rãnh','Dán cạnh','Bản lề'].includes(template.family))return true;
    if(template.family==='Tùy chỉnh')return template.oneclick_type==='chot_dot';
    if(template.family!=='Tổ hợp'||seen.includes(template.id)||seen.length>=8)return false;
    return ['end_connector.config_id','middle_connector.config_id'].every(key=>supported(catalog.find(t=>t.id===template.fields.find(f=>f.key===key)?.value),catalog,[...seen,template.id]));
  }
  function create(api){
    const {el,card,field,button,toast,persist,navigate,getConfig,setSelected}=api;
    let state={setId:'',product:'wardrobe',upAxis:'z',manualId:'',family:'Cam',row:true,edge:'0',count:'',glueAll:false,section:'Cam chốt',ratio:'50',face:'click',faceRule:2,replace:true,hinges:true};
    try{state={...state,...JSON.parse(localStorage.getItem('hp_link3_workflow')||'{}')};}catch(e){}
    let selection={count:0,names:[]},report=null,overrides={};
    function save(){try{localStorage.setItem('hp_link3_workflow',JSON.stringify(state));}catch(e){}}
    function change(key,value){state[key]=value;report=null;save();}
    function selectionLabel(){return selection.count ? 'Đang chọn '+selection.count+' đối tượng: '+selection.names.filter(Boolean).join(', ') : 'Chưa chọn đối tượng trong SketchUp.';}
    function selectionChanged(info){if(selection.model_id&&info.model_id!==selection.model_id){overrides={};report=null;}if(selection.key&&selection.key!==info.key){report=null;document.querySelectorAll('[data-workflow-report]').forEach(n=>n.replaceChildren(el('p','Vùng chọn đã thay đổi. Bấm Kiểm tra để xem kết quả mới.')));}selection=info;document.querySelectorAll('[data-selection-summary]').forEach(n=>n.textContent=selectionLabel());}
    function selectionBox(){const n=el('div',selectionLabel(),'selection-summary');n.dataset.selectionSummary='true';return n;}
    function nativeCall(name,payload,dry){if(!root.sketchup?.[name])return toast('Lệnh này chạy trong SketchUp sau khi cài plugin.');root.sketchup[name](JSON.stringify(payload),dry);}
    function manualTemplate(){const c=getConfig();let t=c.templates.find(x=>x.id===state.manualId);if(!t){t=c.templates.find(x=>supported(x,c.templates))||c.templates[0];state.manualId=t.id;state.family=t.family;}return t;}
    function showReport(){
      const c=card('Kết quả');c.dataset.workflowReport='true';if(!report){c.append(el('p','Bấm Kiểm tra để xem các cặp tấm, mẫu được áp dụng và lỗi trước khi tạo.'));return c;}
      const message=report.dry?'Kiểm tra: '+report.rows.length+' thao tác sẽ được tạo; '+report.errors.length+' cặp lỗi sẽ bị bỏ qua.':'Đã tạo '+report.created+' và cập nhật '+report.updated+' quan hệ; xóa '+(report.removed||0)+' thao tác cũ đã tắt/đổi quy tắc.'+(report.errors.length?' Bỏ qua '+report.errors.length+' cặp lỗi.':'');
      c.append(el('div',message,report.errors.length?'error':'run-success'));
      if(report.errors.length){const box=el('div',null,'error-list');box.append(el('strong','Các cặp lỗi (không tạo, các cặp khác vẫn tạo bình thường):'));for(const err of report.errors)box.append(el('p',err.pair+': '+err.reason));c.append(box);}
      if(report.skipped.length)c.append(el('p','Có '+report.skipped.length+' mục không sinh biên dạng. Xem lý do bên dưới. Khi thay thế bộ quy tắc, các thao tác tự động cũ không còn được bật sẽ được xóa trong vùng chọn.'));
      if(report.rows.length){const table=el('table'),head=el('tr');['Chi tiết','Mẫu / thao tác','Số biên dạng / Layer'].forEach(s=>head.append(el('th',s)));table.append(head);report.rows.slice(0,100).forEach(r=>{const tr=el('tr');[r.pair,r.template+' · '+({connector:'Cam/chốt/mộng',groove:'Rãnh',edge_banding:'Dán cạnh',hinge:'Bản lề'}[r.operation]||''),r.features+' · '+(r.layers||[]).join(', ')+(r.suppressed?' · '+r.suppressed:'')].forEach(s=>tr.append(el('td',s)));table.append(tr);});c.append(table);if(report.rows.length>100)c.append(el('p','Hiển thị 100/'+report.rows.length+' cặp.'));}
      if(report.panels.length){const detail=el('details');detail.append(el('summary','Đổi vai trò tấm ('+report.panels.length+')'));report.panels.forEach(p=>{const key=p.path.join('/');const options=roles.map(([v,label])=>[v,v==='auto'?'Tự nhận diện: '+p.role.label+(p.role.source==='oneclick'?' (theo OneClick)':''):label]);detail.append(field(p.name,overrides[key]||'auto',v=>{overrides[key]=v;},'select',options));});c.append(detail);}
      if(report.skipped.length){const detail=el('details');detail.append(el('summary','Chi tiết mục bị bỏ qua'));report.skipped.slice(0,100).forEach(r=>detail.append(el('p',r.pair+': '+r.reason)));c.append(detail);}
      return c;
    }
    function autoPage(){
      const cfg=getConfig();if(!cfg.rule_sets?.some(s=>s.id===state.setId))state.setId=cfg.rule_sets?.[0]?.id||'';
      const wrap=el('div'),c=card('Sinh liên kết tự động','Chọn cụm tủ → chọn bộ quy tắc. Xử lý cam/chốt/mộng, rãnh hậu và dán cạnh đã bật, theo ngưỡng riêng.');c.append(selectionBox());
      c.append(field('Bộ quy luật',state.setId,v=>change('setId',v),'select',(cfg.rule_sets||[]).map(s=>[s.id,s.name+' · '+(s.code||'')])));
      c.append(field('Loại đối tượng',state.product,v=>change('product',v),'select',products));
      c.append(field('Thay thế bộ liên kết tự động cũ trong vùng chọn',state.replace,v=>change('replace',v),'checkbox'));
      c.append(field('Tạo bản lề cánh (tự chọn A phủ hồi / B giữa hồi / C lọt hồi)',state.hinges!==false,v=>change('hinges',v),'checkbox'));
      const advanced=el('details');advanced.append(el('summary','Tùy chọn nhận diện'),field('Trục chiều cao tủ',state.upAxis,v=>change('upAxis',v),'select',[['z','Trục Z'],['y','Trục Y'],['x','Trục X']]));c.append(advanced);
      function run(dry){const current=getConfig();nativeCall('hp_link_auto',{config:current,rule_set_id:state.setId,product:state.product,roles:overrides,options:{up_axis:state.upAxis,hinges:state.hinges!==false},replace_existing:state.replace},dry);}
      // Main action large; checking beside it; the rest as quiet links underneath.
      const actions=el('div',null,'run-actions');actions.append(button('▶ Thực hiện',()=>run(false),'primary run-main'),button('Kiểm tra trước',()=>run(true)));
      const links=el('div',null,'run-links');links.append(button('Sửa bộ quy luật',()=>navigate('rules'),'mn-link'),button('Xóa / quản lý liên kết',()=>{navigate('recovery');if(root.sketchup?.hp_link_relations)root.sketchup.hp_link_relations();},'mn-link'));
      c.append(actions,links);
      wrap.append(c,showReport(),el('p','Mặt cam: ưu tiên mặt khuất (áp tấm / tủ khác, tường); còn lại tấm ngang thấp hơn Cao đổi mặt cam quay xuống, cao hơn quay lên; tấm đứng quay vào trong tủ. Chỉnh ở Cài đặt → Mặt cam. Vai trò tấm lấy theo OneClick hoặc HP Dựng Hình khi có.','workflow-note'));return wrap;
    }
    // Same sections and order as OneClick's "Tạo liên kết" panel.
    const SECTIONS=[['Mẫu liên kết',['connector_pattern']],['Dán cạnh',['edge_banding']],['Rãnh',['groove']],['Cam chốt',['minifix']],['Mộng',['dogbone']],['Khoan mồi',['khoan_moi']],['Chốt đợt',['chot_dot']],['PatV',['patV']],['Rafix',['rafix']],['Cabineo',['cabineo']],['Cam U',[]],['Bản lề',['hinge']],['Khoan mồi ray',['mark_slide']],['Tiết diện',['intersect_edge']],['Khẩu âm dương',[]],['Liên kết tự do',['custom_path','layer']],['Liên kết mặt hộc',['drawer_door_fitting']],['Khấu',['halved_joint']]];
    function sectionsFor(cfg){
      const listed=new Set(SECTIONS.flatMap(s=>s[1]));
      const rest=[...new Set(cfg.templates.map(t=>t.oneclick_type).filter(t=>t&&!listed.has(t)))];
      return rest.length?[...SECTIONS,['Khác',rest]]:SECTIONS;
    }
    function manualPayload(){
      const c=getConfig(),t=manualTemplate();const edge=String(state.edge??'').trim(),count=String(state.count??'').trim();
      const placement=state.row?{mode:'row'}:{mode:'single',ratio:0.5};
      if(state.row&&edge&&Number(edge)>0)placement.edge_distance=edge;
      if(state.row&&count)placement.count=Number(count);
      return {config:c,template:t,catalog:c.templates,face_sign:state.face==='auto'?0:state.face==='click'?'click':Number(state.face),placement,glue_all_edges:!!state.glueAll,replace_existing:state.replace};
    }
    function pickHint(t){const kind=t.oneclick_type;return kind==='edge_banding'?(state.glueAll?'bấm vào tấm để dán tất cả các cạnh':'trỏ mặt cạnh / sát mép để dán 1 cạnh, bấm giữa mặt lớn để dán các cạnh hở'):kind==='hinge'?'bấm cánh, rồi bấm hồi / chia đứng':kind==='groove'?'bấm tấm cắm vào rãnh (hậu, đợt…), rồi tấm nhận rãnh':'bấm tấm A (tấm có cạnh), rồi tấm B; cam ở mặt tấm có cam bạn đang nhìn';}
    // Options the running pick tool takes at once (no need to pick the template again).
    function pushOptions(){if(window.sketchup?.hp_link_tool_options){const p=manualPayload();window.sketchup.hp_link_tool_options(JSON.stringify({glue_all_edges:p.glue_all_edges,face_sign:p.face_sign,placement:p.placement,replace_existing:p.replace_existing}));}}
    function setOption(key,value){change(key,value);pushOptions();}
    function startPick(t){
      change('manualId',t.id);state.family=t.family;state.recent=[t.id,...(state.recent||[]).filter(id=>id!==t.id)].slice(0,6);save();
      nativeCall('hp_link_pick',manualPayload(),false);toast(t.name+': '+pickHint(t)+'. Esc để thoát.');navigate('manual');
    }
    // One screen, no scrolling: type tabs (only types that have templates), the templates of
    // that type as a grid, the recently used ones, and only the options of that type.
    function manualPage(){
      const cfg=getConfig();const current=manualTemplate();
      if(state.face===1||state.face===-1)state.face=String(state.face);if(state.faceRule!==2){state.face='click';state.faceRule=2;}if(!['click','auto','1','-1'].includes(state.face))state.face='click';
      const sections=sectionsFor(cfg).map(([title,types])=>[title,cfg.templates.filter(t=>types.includes(t.oneclick_type))]).filter(([,items])=>items.length);
      const typeOf=t=>(sections.find(([,items])=>items.includes(t))||[])[0];
      if(!sections.some(([title])=>title===state.section))state.section=typeOf(current)||sections[0]?.[0];
      const wrap=el('div',null,'mn');
      const recent=(state.recent||[]).map(id=>cfg.templates.find(t=>t.id===id)).filter(t=>t&&supported(t,cfg.templates));
      if(recent.length){const row=el('div',null,'mn-recent');row.append(el('span','Gần đây','mn-label'));recent.forEach(t=>row.append(button(t.name,()=>startPick(t),'mn-chip'+(t.id===current.id?' active':''))));wrap.append(row);}
      const tabs=el('div',null,'mn-tabs');
      sections.forEach(([title,items])=>tabs.append(button(title+' '+items.length,()=>{change('section',title);navigate('manual');},'mn-tab'+(title===state.section?' active':''))));
      wrap.append(tabs);
      const items=(sections.find(([title])=>title===state.section)||[,[]])[1];
      const grid=el('div',null,'mn-grid');
      items.forEach(t=>{const ok=supported(t,cfg.templates);const b=button(t.name,()=>startPick(t),'mn-tpl'+(t.id===current.id?' active':''));b.disabled=!ok;b.title=ok?pickHint(t):'Chưa hỗ trợ tạo trong HP LINK (vẫn xuất sang OneClick được)';grid.append(b);});
      wrap.append(grid);
      // Options of the selected template only.
      const kind=current.oneclick_type;const opts=el('div',null,'mn-opts');
      if(kind==='edge_banding'){
        const glue=el('label',null,'mn-check');const box=el('input');box.type='checkbox';box.checked=!!state.glueAll;box.onchange=()=>{setOption('glueAll',box.checked);navigate('manual');};glue.append(box,el('span','Dán tất cả các cạnh'));opts.append(glue);
      }else if(!['hinge','groove'].includes(kind)){
        const face=el('select');for(const [v,t] of [['click','Mặt cam: theo mặt bấm'],['auto','Mặt cam: theo chiều cao'],['1','Mặt cam: mặt 1'],['-1','Mặt cam: đảo mặt']]){const o=el('option',t);o.value=v;face.append(o);}face.value=state.face;face.onchange=()=>setOption('face',face.value);
        const row=el('label',null,'mn-check');const rowBox=el('input');rowBox.type='checkbox';rowBox.checked=state.row;row.append(rowBox,el('span','Dãy'));
        const count=el('input');count.placeholder='số';count.title='Số vị trí (trống = theo mẫu)';count.value=state.count||'';count.disabled=!state.row;count.oninput=()=>setOption('count',count.value);
        const edge=el('input');edge.placeholder='mép';edge.title='Khoảng cách tới mép, mm (0 = theo mẫu)';edge.value=state.edge&&state.edge!=='0'?state.edge:'';edge.disabled=!state.row;edge.oninput=()=>setOption('edge',edge.value||'0');
        rowBox.onchange=()=>{setOption('row',rowBox.checked);count.disabled=edge.disabled=!rowBox.checked;};
        opts.append(face,row,count,edge);
      }
      const hint=el('p','▶ '+current.name+': '+pickHint(current)+'. ↑/↓ chọn tấm bị che, Tab bật X-ray, Esc thoát.','mn-hint');
      const actions=el('div',null,'mn-actions');const active=supported(current,cfg.templates);
      const make=button('Tạo trên tấm đang chọn',()=>nativeCall('hp_link_apply',manualPayload(),false),'primary'),check=button('Kiểm tra',()=>nativeCall('hp_link_apply',manualPayload(),true));make.disabled=check.disabled=!active;
      const replace=el('label',null,'mn-check');const rep=el('input');rep.type='checkbox';rep.checked=state.replace;rep.onchange=()=>setOption('replace',rep.checked);replace.title='Tạo lại liên kết HP LINK đã có của cùng cặp tấm';replace.append(rep,el('span','Thay thế'));
      actions.append(make,check,replace,button('Sửa mẫu',()=>{if(api.openTemplate)api.openTemplate(current.id);else{setSelected(current.id);navigate('library');}},'mn-link'));
      if(opts.childNodes.length)wrap.append(opts);
      wrap.append(hint,selectionBox(),actions,compactReport());return wrap;
    }
    // Result of the last action in one line; details folded.
    function compactReport(){
      const box=el('div',null,'mn-report');box.dataset.workflowReport='true';if(!report)return box;
      const message=report.dry?'Kiểm tra: '+report.rows.length+' liên kết sẽ được tạo.':'Đã tạo '+report.created+', cập nhật '+report.updated+' liên kết.';
      box.append(el('div',message+(report.errors.length?' '+report.errors.length+' cảnh báo.':''),report.errors.length?'error':'run-success'));
      const notes=[...report.errors,...report.skipped];if(notes.length){const d=el('details');d.append(el('summary','Chi tiết'));notes.slice(0,50).forEach(r=>d.append(el('p',r.pair+': '+r.reason)));box.append(d);}
      return box;
    }
    function handleResult(value){report=value;navigate(value.mode==='auto'?'auto':'manual');}
    return {autoPage,manualPage,selectionChanged,handleResult,selectTemplate:id=>{state.manualId=id;save();},supported:t=>supported(t,getConfig().templates)};
  }
  root.HPLinkWorkflows={create,supported};
  if(typeof module!=='undefined'&&module.exports)module.exports={supported};
})(typeof globalThis!=='undefined'?globalThis:this);
