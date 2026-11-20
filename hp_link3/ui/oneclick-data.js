(function (root) {
  'use strict';
  const copy=x=>JSON.parse(JSON.stringify(x));
  const categories={minifix:'Cam',dogbone:'Dogbone',connector_pattern:'Tổ hợp',chot_dot:'Tùy chỉnh',hinge:'Bản lề',lockdowel:'Lockdowel',hidden_spring_pin:'Chốt âm',layer:'Liên kết khác',custom_path:'Đường gia công',groove:'Rãnh',cabineo:'Cabineo',drawer_door_fitting:'Hộc kéo',mark_slide:'Đánh dấu ray',edge_banding:'Dán cạnh',flatten:'Dát phẳng',halved_joint:'Mộng giao',intersect_edge:'Cạnh giao',khoan_moi:'Khoan',patV:'Pát V',rafix:'Rafix',plastic_joint:'Tấm nhựa'};
  const labels={distance_range:'Phạm vi số lượng',distance_l:'L',distance_l1:'L1',distance_l2:'L2',distance_l3:'L3',distance_l4:'L4',distance_l5:'L5',distance_l6:'L6',distance_h:'H',distance_m:'M',diameter:'Đường kính',toolDiameter:'Đường kính dao',toolName:'Tên dao',cutDepth:'Độ sâu',cutPass:'Số lượt',cutType:'Kiểu đường cắt',default:'Mẫu mặc định',opposite:'Mặt đối diện',itemKey:'Mã vật tư',extra_grooves:'Nới dài rãnh',tolerance:'Nới rộng rãnh',female_depth:'Sâu âm',sideToolDiameter:'Đường kính cạnh',sideToolDepth:'Sâu cạnh',sideToolName:'Dao cạnh',reverse_link_direction:'Đảo hướng',layer:'Tên Layer',entity_type:'Loại đối tượng',edge_distance:'Cách hai đầu',hole_at_corner:'Liên kết ở góc',above_side_number:'Số lỗ trên',under_side_number:'Số lỗ dưới',n_number:'n',l1_depth:'Sâu cấp 1',l2_depth:'Sâu cấp 2',side_diameter:'D cạnh',side_depth:'Sâu cạnh',side_tool_name:'Dao cạnh',markToolName:'Dao đánh dấu',markToolDiameter:'Đường kính đánh dấu',markCutDepth:'Sâu đánh dấu',antiRotationCup:'Bản lề chống xoay',cupWidth:'Rộng chén chống xoay'};
  const products={wardrobe:'Tủ / tủ trang trí',plastic:'Tủ nhựa',bed:'Giường',wall:'Vách',drawer:'Hộc kéo',unidentified:'Tấm chưa xác định'};
  const roleNames={hoi_noc:'Hồi trái / phải – nóc',hoi_day:'Hồi trái / phải – đáy',hoi_tam_dung:'Hồi – đợt cố định',hoi_tam_di_dong:'Hồi – đợt di động',chia_noc_day:'Chia đứng – nóc / đáy',chia_ngang_chia_dung_tiep_xuc:'Chia ngang – chia đứng tiếp xúc',chia_ngang_chia_dung_cat_nhau:'Chia ngang – chia đứng cắt nhau',ranh_day_ngan_keo:'Rãnh đáy ngăn kéo',tam_chua_xac_dinh_tiep_xuc:'Hai tấm chưa xác định tiếp xúc',ban_le:'Bản lề',bat_vit_khong_lo_vit:'Bắt vít tấm không lộ vít',len_chan:'Len chân – tấm đáy',len_chan_hoi:'Len chân – hồi trái / phải',len_noc_noc:'Len nóc – tấm nóc',len_noc_hoi:'Len nóc – hồi trái / phải',lien_ket_tam_ngan_keo:'Liên kết các tấm hộc kéo',back_groove:'Rãnh hậu',edge_banding:'Dán cạnh'};
  function fromData(data,base){
    if(!data || typeof data!=='object' || !Array.isArray(data.minifix) || !data.general_setting)throw Error('Không phải cấu hình OneClick hỗ trợ');
    const cfg=copy(base);cfg.templates=[];
    for(const[type,family]of Object.entries(categories))for(const raw of data[type]||[]){
      if(!raw || typeof raw.id!=='string' || typeof raw.name!=='string')throw Error('Mẫu OneClick thiếu ID/tên');
      const fields=[];
      function flatten(obj,prefix=''){
        for(const[key,value]of Object.entries(obj)){
          if(!prefix && ['id','name'].includes(key))continue;
          if(prefix.endsWith('_connector') && key==='type')continue;
          const path=prefix?prefix+'.'+key:key;
          if(value && typeof value==='object' && !Array.isArray(value))flatten(value,path);
          else if(['string','number','boolean'].includes(typeof value)){
            const choices=key==='cutType'?['drill','inside','outside','pocket','pocket2','on_vector']:key==='entity_type'?['circle','edges','face']:null;
            fields.push({key:path,label:key==='config_id'?'Mẫu liên kết':labels[key]||key,value,kind:typeof value==='boolean'?'checkbox':key==='config_id'?'template':choices?'select':'text',value_type:typeof value,group:prefix||'Bố trí',...(choices?{choices}: {})});
          }
        }
      }
      flatten(raw);
      if(type==='hidden_spring_pin')fields.push({key:'pin_depth',label:'Sâu lỗ cạnh (RC, nhập theo phụ kiện)',value:'',kind:'text',value_type:'string',group:'RC bổ sung',hp_only:true});
      cfg.templates.push({id:raw.id,name:raw.name,family,fields,oneclick_type:type,raw:copy(raw),source:'Cấu hình OneClick của xưởng',note:family==='Cam'?'RC có bộ sinh đường gia công tham chiếu cho hai tấm vuông góc. Chưa xác minh OneClick nhận hình học HP LINK.':'Có thông số thật từ file .data. Có thể xuất lại cấu hình OneClick; bộ sinh hình học riêng chưa bao phủ mẫu này.'});
    }
    if(!cfg.templates.length || cfg.templates.length>100)throw Error('Số mẫu ngoài giới hạn');
    for(const f of cfg.settings)if(Object.prototype.hasOwnProperty.call(data.general_setting,f.key))f.value=data.general_setting[f.key];
    // Files without a rule set (older nesting exports) keep the rule sets already configured.
    if(!Array.isArray(data.automatic_connection_rule_sets) || !data.automatic_connection_rule_sets.length){
      cfg.rule_sets=copy(base.rule_sets||[]);cfg.rules=copy(base.rules||[]);cfg.rule_sets_kept=true;
    } else {cfg.rule_sets=copy(data.automatic_connection_rule_sets);cfg.rules=[];}
    for(const set of cfg.rule_sets_kept?[]:cfg.rule_sets){
      for(const[product,values]of Object.entries(set.products||{}))for(const[key,ref]of Object.entries(values)){
        if(typeof ref!=='string')continue;
        cfg.rules.push({id:set.id+'/'+product+'/'+key,set_id:set.id,product,key,group:products[product]||product,name:roleNames[key]||key,template:ref?ref.split('/').slice(1).join('/'):'none',enabled:!!ref});
      }
      for(const key of ['back_groove','edge_banding'])if(typeof set[key]==='string')cfg.rules.push({id:set.id+'/'+key,set_id:set.id,product:null,key,group:roleNames[key],name:roleNames[key],template:set[key]?set[key].split('/').slice(1).join('/'):'none',enabled:!!set[key]});
    }
    // A nesting file may omit template lists its rule set still points to (e.g. edge_banding).
    for(const r of cfg.rules){
      if(!r.enabled || r.template==='none' || cfg.templates.some(t=>t.id===r.template))continue;
      const fallback=(base.templates||[]).find(t=>t.id===r.template);
      if(fallback && cfg.templates.length<100)cfg.templates.push(copy(fallback));
      else {r.enabled=false;r.missing_template=true;}
    }
    return cfg;
  }
  // Accepts the settings .data and the nesting .data (which embeds the same settings under "config").
  function readData(text){
    const cleaned=text.trim();if(cleaned.length>48*1048576)throw Error('Giới hạn file .data 48 MiB');
    const binary=atob(cleaned),bytes=Uint8Array.from(binary,c=>c.charCodeAt(0));
    const data=JSON.parse(new TextDecoder('utf-8',{fatal:true}).decode(bytes));
    if(data && !Array.isArray(data.minifix) && data.config && Array.isArray(data.config.minifix))return data.config;
    return data;
  }
  function writeData(original,cfg){
    if(!original)throw Error('Nạp file .data gốc trước để giữ post processor và các mục không chỉnh sửa.');
    const next=copy(original);
    function setValue(obj,path,value){const parts=path.split('.');if(parts.some(k=>['__proto__','constructor','prototype'].includes(k)))throw Error('Khóa không hợp lệ');let current=obj;for(const key of parts.slice(0,-1)){if(!current[key]||typeof current[key]!=='object')current[key]={};current=current[key];}current[parts[parts.length-1]]=value;}
    for(const type of Object.keys(categories)){
      const templates=cfg.templates.filter(t=>t.oneclick_type===type);
      if(!Object.prototype.hasOwnProperty.call(next,type)&&!templates.length)continue;
      next[type]=templates.map(t=>{
        const raw=copy(t.raw||{});raw.id=t.id;raw.name=t.name;
        for(const f of t.fields){if(f.hp_only)continue;let value=f.value;if(f.value_type==='number'){if(String(value).trim()==='' || !Number.isFinite(Number(value)))throw Error(t.name+': '+f.label+' cần là số');value=Number(value);}if(f.value_type==='boolean')value=Boolean(value);setValue(raw,f.key,value);}
        for(const key of ['end_connector','middle_connector']){
          if(!raw[key]?.config_id)continue;
          const ref=cfg.templates.find(p=>p.id===raw[key].config_id);
          if(!ref || ref.id===t.id)throw Error(t.name+': mẫu đầu/giữa không tồn tại hoặc tự tham chiếu');
          if(!['minifix','dogbone','chot_dot','cabineo','lockdowel','rafix','hidden_spring_pin','khoan_moi','patV','plastic_joint'].includes(ref.oneclick_type))throw Error(t.name+': mẫu đầu/giữa cần là mẫu liên kết hai tấm');
          raw[key].type=ref.oneclick_type;
        }
        return raw;
      });
    }
    for(const f of cfg.settings){if(!Object.prototype.hasOwnProperty.call(next.general_setting,f.key))continue;const value=Number(f.value);if(!Number.isFinite(value)||String(f.value).trim()==='')throw Error(f.label+' cần là số');next.general_setting[f.key]=value;}
    // automatic_connection_rule_sets exactly as OneClick writes them: anti_warp, back_groove,
    // code, edge_banding, id, name, products{bed,drawer,plastic,unidentified,wall,wardrobe};
    // a rule without template is left out, an empty groove / banding is null. Rules that
    // only HP LINK knows (own role pairs) are not written.
    if(cfg.rule_sets?.length){
      const PRODUCTS=['bed','drawer','plastic','unidentified','wall','wardrobe'];
      const refOf=r=>{const t=cfg.templates.find(x=>x.id===r.template);if(r.enabled&&r.template!=='none'&&!t)throw Error('Quy luật tham chiếu mẫu không tồn tại: '+r.name);return r.enabled&&t?t.oneclick_type+'/'+t.id:'';};
      next.automatic_connection_rule_sets=cfg.rule_sets.map(set=>{
        const products={};for(const p of PRODUCTS)products[p]={};
        const own=cfg.rules.filter(r=>r.set_id===set.id&&!r.custom);
        for(const r of own){
          if(['__proto__','constructor','prototype'].includes(r.product)||['__proto__','constructor','prototype'].includes(r.key))throw Error('Khóa quy luật không hợp lệ');
          if(!r.product||!PRODUCTS.includes(r.product))continue;const ref=refOf(r);if(ref)products[r.product][r.key]=ref;
        }
        const single=key=>{const r=own.find(x=>!x.product&&x.key===key);return r?(refOf(r)||null):(set[key]||null);};
        const aw=set.anti_warp||{bottom:'',depth:'',diameter:'',edge:75,enabled:false,length:1550,tool:''};
        return {anti_warp:{bottom:aw.bottom??'',depth:aw.depth??'',diameter:aw.diameter??'',edge:aw.edge??75,enabled:!!aw.enabled,length:aw.length??1550,tool:aw.tool??''},
          back_groove:single('back_groove'),code:set.code||'',edge_banding:single('edge_banding'),id:set.id,name:set.name||'',products};
      });
    }
    const bytes=new TextEncoder().encode(JSON.stringify(next));let binary='';for(const byte of bytes)binary+=String.fromCharCode(byte);
    return btoa(binary);
  }
  root.HPLinkOneClickData={fromData,readData,writeData};
  if(typeof module!=='undefined'&&module.exports)module.exports=root.HPLinkOneClickData;
})(typeof globalThis!=='undefined'?globalThis:this);
