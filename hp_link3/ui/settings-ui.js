(function(root){
 'use strict';
 const two=[['Cam','Cam chốt'],['Bản lề','Bản lề'],['Dogbone','Dogbone'],['Tùy chỉnh','Chốt đợt'],['Tổ hợp','Mẫu kết hợp'],['Khoan','Khoan mồi'],['Lockdowel','Lockdowel'],['Chốt âm','Chốt âm'],['Cabineo','Cabineo'],['Rafix','Rafix'],['Pát V','Pát V'],['Tấm nhựa','Tấm nhựa'],['Hộc kéo','Mặt hộc kéo']];
 const other=[['Dán cạnh','Nẹp dán cạnh'],['Rãnh','Rãnh'],['Liên kết khác','Layer'],['Đánh dấu ray','Khoan mồi ray'],['Đường gia công','Đường gia công'],['Dát phẳng','Dát phẳng'],['Mộng giao','Mộng giao'],['Cạnh giao','Cạnh giao']];
 const names={Cam:'Cam chốt',Dogbone:'Dogbone', 'Tùy chỉnh':'Chốt đợt','Tổ hợp':'Mẫu liên kết giữa 2 tấm','Liên kết khác':'Layer','Dán cạnh':'Nẹp dán cạnh'};
 function isOther(t){return !!t&&other.some(([family])=>family===t.family);}
 function create(api){
  const {el,card,field,button,persist,toast,navigate,getConfig,getSelected,setSelected,uuid,copy,supported}=api;
  let familyTwo='Cam',familyOther='Dán cạnh';
  function diagram(family){
   const panel=el('aside',null,'reference-panel');panel.append(el('h3','Sơ đồ tham chiếu'));
   const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');svg.setAttribute('viewBox','0 0 320 275');svg.setAttribute('role','img');svg.setAttribute('aria-label','Sơ đồ '+(names[family]||family));
   const start='<defs><marker id="arrow" markerWidth="6" markerHeight="6" refX="3" refY="3" orient="auto-start-reverse"><path d="M6,0 L0,3 L6,6" fill="none" stroke="#627386"/></marker></defs><g stroke="#627386" fill="none" stroke-width="1.4">';
   let drawing='';
   if(family==='Cam')drawing='<path fill="#dfe6ed" d="M25 80 L92 40 L293 149 L230 192 Z M25 80 V98 L230 211 L293 170 V149 M230 192 V211"/><ellipse cx="164" cy="121" rx="12" ry="7" fill="white"/><ellipse cx="115" cy="144" rx="4" ry="6" fill="white"/><ellipse cx="148" cy="162" rx="4" ry="6" fill="white"/><ellipse cx="182" cy="182" rx="4" ry="6" fill="white"/><path d="M164 114 V90 M148 156 V142 M164 126 V152 M230 200 L269 178 M115 166 V229 M148 184 V229 M182 203 V229 M230 219 V229 M115 225 H230"/></g><g fill="#23354a" font-size="13"><text x="160" y="85">D</text><text x="134" y="137">D1</text><text x="92" y="140">D2</text><text x="180" y="174">D3</text><text x="170" y="147">H</text><text x="250" y="184">L</text><text x="196" y="244">L1</text><text x="148" y="244">L2 / L3</text>';
   else if(family==='Dogbone')drawing='<path fill="#dfe6ed" d="M25 55 H295 V125 H25 Z M25 172 H112 V160 H188 V172 H295 V236 H25 Z"/><rect x="114" y="79" width="72" height="21" rx="7" fill="white"/><circle cx="82" cy="90" r="4" fill="white"/><circle cx="220" cy="90" r="4" fill="white"/><path d="M114 49 V74 M186 49 V74 M114 54 H186 M25 150 H112 M103 160 H94 V172 H103 M82 59 H114 M186 59 H220"/></g><g fill="#23354a" font-size="13"><text x="143" y="45">L1</text><text x="55" y="145">L</text><text x="74" y="170">L2</text><text x="88" y="51">L4</text><text x="195" y="51">L3</text><text x="67" y="111">D1</text><text x="210" y="111">D2</text>';
   else if(family==='Bản lề')drawing='<path fill="#dfe6ed" d="M35 35 H285 V130 H35 Z M35 158 H285 V251 H35 Z"/><circle cx="215" cy="207" r="29" fill="white"/><path d="M215 169 V145 M215 150 H285 M215 178 H172 M176 158 V207 M155 225 H269"/><g fill="white"><circle cx="155" cy="225" r="3"/><circle cx="269" cy="225" r="3"/><circle cx="104" cy="63" r="3"/><circle cx="163" cy="63" r="3"/><circle cx="104" cy="88" r="3"/><circle cx="163" cy="88" r="3"/><circle cx="104" cy="113" r="3"/><circle cx="163" cy="113" r="3"/></g><path d="M104 44 H163 M91 63 V113"/></g><g fill="#23354a" font-size="13"><text x="130" y="38">L1</text><text x="250" y="144">L</text><text x="193" y="211">D</text><text x="158" y="186">M</text><text x="201" y="242">L2</text><text x="55" y="84">L4–L6</text><text x="250" y="220">D1</text>';
   else if(family==='Tùy chỉnh')drawing='<path fill="#dfe6ed" d="M45 30 H277 V237 H45 Z"/><path fill="#aab9c8" d="M45 116 H277 V134 H45 Z"/><g fill="white"><circle cx="91" cy="65" r="5"/><circle cx="91" cy="94" r="5"/><circle cx="91" cy="155" r="5"/><circle cx="91" cy="184" r="5"/></g><path d="M45 250 H91 M91 190 V255 M104 155 H122 V184 H104 M104 134 H136 V150 H104"/></g><g fill="#23354a" font-size="13"><text x="62" y="267">L</text><text x="128" y="176">L1</text><text x="143" y="149">L2</text><text x="104" y="70">D</text><text x="105" y="99">D1</text>';
   else drawing='<path fill="#dfe6ed" d="M30 65 H290 V204 H30 Z"/><path d="M65 133 H255" stroke-dasharray="5 5"/><circle cx="75" cy="133" r="8" fill="white"/><circle cx="245" cy="133" r="8" fill="white"/><rect x="137" y="123" width="46" height="20" rx="7" fill="white"/></g><g fill="#23354a" font-size="13"><text x="51" y="99">Hai đầu</text><text x="140" y="176">Ở giữa</text>';
   // All SVG fragments are static, locally authored reference drawings.
   svg.innerHTML=start+drawing+'</g>';panel.append(svg,el('p','Sơ đồ ký hiệu; kích thước thực lấy từ thông số mẫu.','muted'),el('p','Có thể nhập công thức như pt/2, pt-4 hoặc w-100. pt là độ dày tấm đang được tính lỗ; w là chiều dài tiếp xúc.','reference-note'));return panel;
  }
  function fieldLabel(f){
   const match=f.key.match(/^(holeD[123]?)\.(.+)$/);
   if(match){const slot=match[1].replace('hole',''),key=match[2];return ({diameter:slot,itemKey:'Mã vật tư '+slot,toolName:'Tên dao '+slot,toolDiameter:'Đường kính dao '+slot,cutDepth:'Độ sâu cắt '+slot,cutPass:'Số lượt cắt '+slot,cutType:'Kiểu cắt '+slot,sideToolDiameter:slot+' cạnh',sideToolName:'Tên dao lỗ bên '+slot,sideToolDepth:'Độ sâu lỗ bên '+slot})[key]||f.label;}
   return ({distance_range:'Phạm vi khoảng cách',above_side_number:'Số lỗ phía trên',under_side_number:'Số lỗ phía dưới',edge_banding_thick:'Độ dày nẹp cạnh',color:'Màu sắc',extra_grooves_width:'Nới độ rộng rãnh',pocket2offset:'Khoảng bù phay hốc 2',largest_closed_path_only:'Chỉ lấy đường bao kín lớn nhất','end_connector.config_id':'Liên kết ở hai đầu','middle_connector.config_id':'Liên kết ở giữa',edge_distance:'Khoảng cách từ hai đầu (mm)'})[f.key]||f.label;
  }
  function library(others=false){
   const cfg=getConfig(),choices=(others?other:two).filter(([family])=>cfg.templates.some(t=>t.family===family)||root.HPLinkCatalog.templates.some(t=>t.family===family));
   let current=cfg.templates.find(t=>t.id===getSelected());let family=others?familyOther:familyTwo;
   if(current && choices.some(([key])=>key===current.family))family=current.family;
   if(!choices.some(([key])=>key===family))family=choices[0][0];
   if(others)familyOther=family;else familyTwo=family;
   if(!current || current.family!==family)current=cfg.templates.find(t=>t.family===family);
   if(current)setSelected(current.id);
   const wrap=el('div',null,'settings-workspace'),tabs=el('div',null,'family-tabs');tabs.setAttribute('aria-label','Nhóm cài đặt liên kết');
   for(const [key,label]of choices)tabs.append(button(label,()=>{const t=cfg.templates.find(t=>t.family===key);if(t)setSelected(t.id);if(others)familyOther=key;else familyTwo=key;navigate(others?'other':'library');},family===key?'active':''));wrap.append(tabs);
   const layout=el('div',null,'connector-settings'),list=el('aside',null,'preset-list'),body=el('section',null,'preset-body');layout.append(list,body);wrap.append(layout);
   function add(clone=false){if(cfg.templates.length>=100)return toast('Tối đa 100 mẫu trong cấu hình HP LINK.');const source=current||root.HPLinkCatalog.templates.find(t=>t.family===family);if(!source)return;const t=copy(source);t.id=uuid();t.name=clone?source.name+' — bản sao':(names[family]||family)+' mới';const def=t.fields.find(f=>f.key==='default');if(def)def.value=false;cfg.templates.push(t);setSelected(t.id);persist();navigate(others?'other':'library');}
   const actions=el('div',null,'preset-actions');actions.append(button('+ Thêm',()=>add(false),'primary'),button('Nhân bản mẫu',()=>add(true)),button('Xóa mẫu',()=>{
    if(!current)return;
    if(cfg.templates.length<=1)return toast('Cần giữ ít nhất một mẫu trong cấu hình.');
    if(cfg.templates.some(t=>t.fields.some(f=>f.kind==='template'&&f.value===current.id)))return toast('Mẫu đang được dùng trong liên kết tổ hợp. Hãy đổi mẫu tổ hợp trước.');
    if(!confirm('Xóa mẫu '+current.name+'?'))return;
    cfg.templates=cfg.templates.filter(t=>t.id!==current.id);cfg.rules.forEach(r=>{if(r.template===current.id){r.template='none';r.enabled=false;}});setSelected(cfg.templates.find(t=>t.family===family)?.id||'');persist();navigate(others?'other':'library');
   }));list.append(actions);
   const search=el('input');search.placeholder='Tìm tên mẫu…';search.setAttribute('aria-label','Tìm mẫu');list.append(search);const rows=el('div');list.append(rows);
   function showList(){rows.replaceChildren();cfg.templates.filter(t=>t.family===family&&t.name.toLocaleLowerCase('vi').includes(search.value.toLocaleLowerCase('vi'))).forEach(t=>rows.append(button(t.name,()=>{setSelected(t.id);navigate(others?'other':'library');},current?.id===t.id?'active':'')));}search.oninput=showList;showList();
   if(!current){body.append(el('p','Chưa có mẫu trong nhóm này. Bấm + Thêm để tạo mẫu.'));return wrap;}
   const head=el('div',null,'preset-heading');head.append(el('h2',names[family]||family),el('p',current.name));const save=button('Lưu cài đặt',()=>{persist();if(root.sketchup?.hp_link_config)root.sketchup.hp_link_config(JSON.stringify(cfg));toast('Đã lưu cài đặt '+current.name+'. Liên kết đã tạo vẫn giữ mẫu cũ: bấm "Áp dụng cho liên kết đã tạo" để cập nhật chúng.');},'primary');head.append(save,button('Áp dụng cho liên kết đã tạo',()=>{persist();if(root.sketchup?.hp_link_refresh_template)root.sketchup.hp_link_refresh_template(JSON.stringify({id:current.id,config:cfg}));else toast('Mở trong SketchUp để cập nhật các liên kết đang dùng mẫu này.');}));body.append(head);
   const columns=el('div',null,'preset-columns'),left=el('div'),right=el('div');columns.append(left,right,diagram(family));body.append(columns);
   function section(column,title,fields){if(!fields.length)return;const part=el('section',null,'parameter-section');part.append(el('h3',title));const form=el('div',null,'parameter-fields');fields.forEach(f=>{
    const kind=f.key==='distance_range'?'textarea':f.key==='color'?'color':f.kind==='template'?'select':f.kind;
    const options=f.kind==='template'?cfg.templates.filter(t=>t.id!==current.id&&!isOther(t)&&t.family!=='Tổ hợp').map(t=>[t.id,t.name]):(f.choices||[]).map(v=>[v,({drill:'Khoan',inside:'Cắt trong',outside:'Cắt ngoài',pocket:'Phay hốc',pocket2:'Phay hốc 2',on_vector:'Theo vector',circle:'Circle',edges:'Edges',face:'Mặt'})[v]||v]);
    const node=field(fieldLabel(f),f.value,v=>{f.value=v;if(family==='Dogbone'&&['female_depth','tool.cutDepth'].includes(f.key)){const key=f.key==='female_depth'?'tool.cutDepth':'female_depth',linked=current.fields.find(x=>x.key===key);if(linked)linked.value=v;const input=body.querySelector('[data-setting-key="'+key+'"] input');if(input)input.value=v;}if(f.key==='default'&&v)cfg.templates.filter(t=>t.id!==current.id&&t.oneclick_type===current.oneclick_type).forEach(t=>{const df=t.fields.find(x=>x.key==='default');if(df)df.value=false;});persist();},kind,options);node.dataset.settingKey=f.key;form.append(node);
   });part.append(form);column.append(part);}
   const nameBlock=el('section',null,'parameter-section');nameBlock.append(el('h3','Thông tin mẫu'),field('Tên mẫu',current.name,v=>{current.name=v;persist();showList();head.querySelector('p').textContent=v;}));left.append(nameBlock);
   section(left,'Vị trí, khoảng cách và tùy chọn',current.fields.filter(f=>f.group==='Bố trí'&&!f.key.startsWith('mark')&&!(current.oneclick_type==='dogbone'&&f.key==='opposite')));
   section(left,'Đánh dấu',current.fields.filter(f=>f.key.startsWith('mark')));
   section(left,'Gia công rãnh / dao',current.fields.filter(f=>f.group==='tool'));
   for(const slot of ['holeD','holeD1','holeD2','holeD3']){
    const column=['holeD','holeD1'].includes(slot)?left:right;
    section(column,current.oneclick_type==='hinge'&&slot==='holeD1'?'Lỗ khoan mồi trên cánh (D1) — dùng cùng L2, L3':'Gia công '+slot.replace('hole',''),current.fields.filter(f=>f.group===slot&&!f.key.includes('.sideTool')));
    section(column,'Lỗ bên '+slot.replace('hole',''),current.fields.filter(f=>f.group===slot&&f.key.includes('.sideTool')));
   }
   for(const group of [...new Set(current.fields.map(f=>f.group))].filter(g=>!['Bố trí','tool','holeD','holeD1','holeD2','holeD3'].includes(g)))section(right,({'end_connector':'Liên kết hai đầu','middle_connector':'Liên kết ở giữa'})[group]||group,current.fields.filter(f=>f.group===group));
   if(supported(current)&&family!=='Tổ hợp'){
    const layers=el('section',null,'parameter-section');layers.append(el('h3','Layer đầu ra trong từng chi tiết'));current.output_layers ||= {};
    const roles=family==='Rãnh'?[['groove','Layer rãnh']]:family==='Dán cạnh'?[['edge_banding','Layer dán cạnh']]:family==='Dogbone'?[['male','Layer mộng dương'],['female','Layer mộng âm'],['pin','Layer lỗ chốt kèm']]:family==='Cam'?[['cam','Layer CAM mặt'],['pin','Layer lỗ chốt / khoan']]:[['pin','Layer lỗ chốt / khoan']];
    for(const [key,label]of roles)layers.append(field(label,current.output_layers[key]||'',v=>{current.output_layers[key]=v;persist();}));layers.append(el('p','Để trống dùng layer mặc định theo loại: Fuji Groove, OneClick_edge_banding hoặc HP CAM/chốt/mộng. Có thể nhập tên Fuji/ABF của xưởng.','muted'));right.append(layers);
   }
   if(family==='Dogbone')right.append(el('p','Mộng dương và mộng âm được tạo thành hai đường bao kín trong hai chi tiết. Sâu âm và độ sâu dao được đồng bộ; mặc định dùng Fuji_dogbone_male / Fuji_dogbone_female đã thấy trong file mẫu.','reference-note'));
   const native=el('div',null,'preset-run');native.append(el('p',supported(current)?'Mẫu này dùng được cho tạo biên tự động và thủ công. Biên nằm trong từng tấm; giữ nguyên hình học tấm.':'Có đầy đủ cài đặt để lưu/xuất .data. Bộ tạo biên HP LINK hiện chưa hỗ trợ nhóm này.','muted'));
   if(['Cam','Dogbone','Tổ hợp'].includes(family))native.append(field('Mặt cam trên tấm A','1',v=>{native.dataset.face=v;},'select',[['1','Mặt 1'],['-1','Đảo mặt']]));
   const actionsRun=el('div',null,'buttons');for(const [label,dry]of [[family==='Dán cạnh'?'Kiểm tra tấm':'Kiểm tra 2 tấm',true],[family==='Dán cạnh'?'Dán cạnh tấm đang chọn':'Tạo trên 2 tấm đang chọn',false]]){const b=button(label,()=>{if(!root.sketchup?.hp_link_apply)return toast('Tạo liên kết chạy trong SketchUp sau khi cài RBZ.');root.sketchup.hp_link_apply(JSON.stringify({config:cfg,template:current,catalog:cfg.templates,face_sign:Number(native.dataset.face||1)}),dry);},dry?'':'primary');b.disabled=!supported(current);actionsRun.append(b);}actionsRun.append(button('Mở liên kết thủ công',()=>{api.selectManual(current.id);navigate('manual');}));native.append(actionsRun);body.append(native);return wrap;
  }
  return {library,isOther};
 }
 root.HPLinkSettings={create,isOther};
})(typeof globalThis!=='undefined'?globalThis:this);
