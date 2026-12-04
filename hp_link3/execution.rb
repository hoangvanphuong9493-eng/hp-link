# encoding: UTF-8
module HPLink3
  class SelectionWatcher < Sketchup::SelectionObserver
    def onSelectionBulkChange(selection);HPLink3.selection_changed;end
    def onSelectionAdded(selection,entity);HPLink3.selection_changed;end
    def onSelectionRemoved(selection,entity);HPLink3.selection_changed;end
    def onSelectionCleared(selection);HPLink3.selection_changed;end
  end
  class << self
    def checked_payload(json)
      raise ArgumentError, 'Cấu hình quá lớn' if json.to_s.bytesize>1_048_576
      value=JSON.parse(json)
      raise ArgumentError, 'Cấu hình không hợp lệ' unless value.is_a?(Hash)
      value
    end
    def check_config(config)
      raise ArgumentError, 'Thiếu cấu hình liên kết' unless config.is_a?(Hash) && config['templates'].is_a?(Array)
      raise ArgumentError, 'Cấu hình vượt giới hạn' if config['templates'].length>100 || (config['rule_sets']||[]).length>50 || (config['rules']||[]).length>3000
      ids=config['templates'].map { |t| t['id'] }
      raise ArgumentError, 'ID mẫu liên kết bị trùng' unless ids.uniq==ids
      config['templates'].each do |t|
        raise ArgumentError, 'Thông số mẫu không hợp lệ' unless t['name'].is_a?(String) && t['fields'].is_a?(Array) && t['fields'].length<=150
      end
      config
    end
    # HP LINK 3 keeps its configuration in its own file (%APPDATA%\HP_LINK3). The first run
    # copies the templates / rule sets of an older HP LINK (%APPDATA%\HP_LINK) once; the two
    # files are never shared afterwards. The SketchUp registry is not read (it evaluates long
    # strings on Windows).
    def config_base;ENV['APPDATA'] || ENV['HOME'] || Dir.home;end
    def config_file;File.join(config_base,'HP_LINK3','configuration.json');end
    def legacy_config_file;File.join(config_base,'HP_LINK','configuration.json');end
    def stored_config
      return @stored_config if defined?(@stored_config) && @stored_config
      raw=File.exist?(config_file) ? File.read(config_file,encoding:'UTF-8') : legacy_config
      @stored_config=raw ? check_config(JSON.parse(raw)) : nil
      store_config(@stored_config) if @stored_config && !File.exist?(config_file)
      @stored_config
    rescue StandardError,ScriptError
      nil
    end
    def legacy_config
      return nil unless File.exist?(legacy_config_file)
      raw=File.read(legacy_config_file,encoding:'UTF-8')
      raw.strip.empty? ? nil : raw
    rescue StandardError
      nil
    end
    def store_config(config)
      check_config(config)
      require 'fileutils'
      FileUtils.mkdir_p(File.dirname(config_file))
      File.write(config_file,JSON.generate(config),encoding:'UTF-8')
      @stored_config=config;reset_auto_update
    end
    def selection_info
      model=Sketchup.active_model
      chosen=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) }
      key=[(model.active_path||[]).map(&:persistent_id),chosen.map(&:persistent_id).sort].to_s
      {'count'=>chosen.length,'model_id'=>model.object_id.to_s,'key'=>key,'names'=>chosen.first(4).map { |e| e.name.to_s.empty? ? e.definition.name.to_s : e.name.to_s }}
    end
    # Selecting 1000 objects fires 1000 events: send the dialog one update when it settles.
    def selection_changed
      return unless @dialog && @dialog.visible?
      return if @selection_timer
      @selection_timer=UI.start_timer(0.25,false) do
        @selection_timer=nil
        begin
          @dialog.execute_script("window.HPLinkSelection(#{JSON.generate(selection_info)})") if @dialog && @dialog.visible?
        rescue StandardError
          nil
        end
      end
    end
    def oneclick_attribute(node,key)
      [node,node.definition].each do |holder|
        value=holder.get_attribute('fuji_dict',key,nil)
        return value.to_s if value.is_a?(String) && !value.empty?
      end
      dunghinh_attribute(node,key)
    end
    # Boards built with HP Dựng Hình (TuCauThang plugin) carry no OneClick data, only the kind
    # of part (TuCauThang_Tam / loai): read as the OneClick sheet type it stands for, so
    # roles, drawers, doors, plinths and the rules work as on a OneClick cabinet.
    DUNGHINH_DICT='TuCauThang_Tam'.freeze
    DUNGHINH_SHEETS={'hoi_trai'=>'ENDL','hoi_phai'=>'ENDR','noc'=>'TOP','day'=>'BOTTOM','hau'=>'smart_back','canh'=>'smart_door',
      'vach'=>'VER_DIV','dot'=>'HOZ_DIV','len_chan'=>'TOEBASE','thanh_chan'=>'BOTTOM_STRETCHER','chan_phu'=>'BOTTOM_STRETCHER',
      'giang_tren'=>'TOP_STRETCHER','chan_canh'=>'DRAWER_SUPPORT','nk_thanh_trai'=>'ENDL_DRAWER','nk_thanh_phai'=>'ENDR_DRAWER',
      'nk_truoc'=>'FRONT_DRAWER','nk_sau'=>'BACK_DRAWER','nk_day'=>'BOTTOM_DRAWER','nk_mat'=>'DRAWER_DOOR'}.freeze
    DUNGHINH_COMPS={'hau'=>'back','canh'=>'door'}.freeze
    def dunghinh_attribute(node,key)
      kind=node.get_attribute(DUNGHINH_DICT,'loai',nil).to_s rescue ''
      return nil if kind.empty?
      case key
      when 'sheet_type' then DUNGHINH_SHEETS[kind]
      when 'comp_type' then DUNGHINH_COMPS[kind]
      when 'sheet_id' then (uid=node.get_attribute(DUNGHINH_DICT,'uid',nil).to_s).empty? ? nil : "tct:#{uid}"
      when 'material','material_name' then (v=node.get_attribute(DUNGHINH_DICT,'vat_lieu',nil).to_s).empty? ? nil : v
      end
    rescue StandardError
      nil
    end
    def scan_panels(model)
      prefix=model.active_path || []
      roots=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) }
      raise ArgumentError, 'Chọn cụm tủ hoặc các tấm cần liên kết trước.' if roots.empty?
      scan_roots(model,roots.map { |root| prefix+[root] })
    end
    # Boards under the given root paths (a cabinet each), as the rule set sees them.
    def scan_roots(model,root_paths,include_hidden=false)
      panels=[];rejected=[];visits=0;seen={}
      root_paths.each do |root_path|
        queue=[[root_path,0]];scope=root_path.map(&:persistent_id).join('/')
        until queue.empty?
          path,depth=queue.pop;key=path.map(&:persistent_id)
          next if seen[key];seen[key]=true;visits+=1
          raise ArgumentError, 'Vùng chọn quá lớn: giới hạn 50000 instance / 20 cấp lồng.' if visits>50_000 || depth>20
          node=path.last;next if node.get_attribute(DICT,'generated',false) || (node.hidden? && !include_hidden)
          begin
            panel=read_panel(path)
            long_axes=panel[:sizes].each_with_index.reject { |_,i| i==panel[:ti] }.map(&:first)
            # Slats, strips and fillers (25 mm lam, 20 mm nẹp) are parts too: named, tagged and
            # banded; joints keep their own length / thickness limits.
            raise ArgumentError, "Chi tiết quá nhỏ để nhận là tấm (hai cạnh phải từ #{MIN_PART_SIDE} mm)" if long_axes.min<MIN_PART_SIDE
            panel[:scope]=(path==root_path ? 'selection' : scope)
            panel[:definition_name]=node.definition.name.to_s;panel[:tag]=node.layer.name.to_s
            panel[:oc_sheet_type]=oneclick_attribute(node,'sheet_type');panel[:oc_comp_type]=oneclick_attribute(node,'comp_type')
            panel[:dh_hinge]=(node.get_attribute(DUNGHINH_DICT,'ban_le',nil) rescue nil)
            # Up of the cabinet the board is in (its outermost OneClick / Dựng Hình frame): a
            # bed is a cabinet laid on its back, its boards face as in the standing cabinet.
            if (frame=path.index { |n| fuji_frame?(n) })
              t=path[0..frame].inject(Geom::Transformation.new) { |m,n| m*n.transformation }
              up=Geom::Vector3d.new(0,0,1).transform(t).to_a;panel[:frame_up]=Core.unit(up) if Core.length(up)>1.0e-9
            end
            panel[:name]=node.name.to_s.empty? ? node.definition.name.to_s : node.name.to_s
            panel[:name]="Tấm #{panels.length+1}" if panel[:name].empty?
            panels << panel
            raise ArgumentError, "Vùng chọn vượt giới hạn #{MAX_PANELS} tấm" if panels.length>MAX_PANELS
          rescue ArgumentError => e
            raise if panels.length>MAX_PANELS
            children=entities(node).select { |child| instance?(child) && !child.get_attribute(DICT,'generated',false) && !child.get_attribute(DICT,'label',false) }
            if children.empty?
              rejected << {'name'=>node.name.to_s,'reason'=>e.message}
            else
              children.each { |child| queue << [path+[child],depth+1] }
            end
          end
        end
      end
      {'panels'=>panels,'rejected'=>rejected,'visits'=>visits}
    end
    def record_for(a,b,template,catalog,face_sign=1,placement=nil,workflow=nil)
      {'id'=>SecureRandom.uuid,'a'=>a,'b'=>b,'datum'=>'a_local','template'=>template,'catalog'=>Workflow.catalog_closure(template,catalog),
       'operation'=>Operations.kind(template),'production_settings'=>Operations.policy(Workflow.settings(stored_config || {})),
       'face_sign'=>face_sign,'placement'=>placement,'workflow'=>workflow || {'mode'=>'manual'},'status'=>'new'}
    end
    def manual_record(model,payload)
      config=payload['config'] && check_config(payload['config']);store_config(config) if config
      template=payload.fetch('template');catalog=payload.fetch('catalog',[template])
      raise ArgumentError, "#{template['name']}: bộ tạo hình học chưa hỗ trợ mẫu này" unless Operations.supported?(template,catalog)
      if payload['a_path'] && payload['b_path']
        a=payload['a_path'];b=payload['b_path']
      else
        chosen=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) }
        raise ArgumentError, 'Chọn 1 tấm để dán cạnh; chọn đúng 2 tấm cho cam/chốt/rãnh.' unless chosen.length==(Operations.kind(template)=='edge_banding' ? 1 : 2)
        chosen << chosen.first if chosen.length==1
        prefix=model.active_path || []
        a=(prefix+[chosen[0]]).map(&:persistent_id);b=(prefix+[chosen[1]]).map(&:persistent_id)
      end
      raise ArgumentError, 'Hai tấm phải khác nhau' if a==b && Operations.kind(template)!='edge_banding'
      pa=read_panel(resolve(model,a));pb=read_panel(resolve(model,b));type=Operations.kind(template)
      if type=='hinge'
        # Door first; accept the two boards in either order.
        pa,pb=pb,pa if !Operations.hinge_contact(pa,pb) && Operations.hinge_contact(pb,pa)
      end
      contact=type=='connector' ? Workflow.oriented_contact(pa,pb) : Operations.context(pa,pb,type)
      if type=='groove' && !Operations.groove_contact(pa,pb,true) && Operations.groove_contact(pb,pa,true)
        contact=Operations.context(pb,pa,type)
      end
      face=payload.fetch('face_sign',1)
      if face=='click'
        # Cam on the face that was clicked on the cam board (the face turned to the eye).
        seen=(payload['pick_normals'] || {})[JSON.generate(contact[:a][:path])]
        face=seen.is_a?(Array) && Core.dot(seen,contact[:a][:normal]).abs>0.5 ? (Core.dot(seen,contact[:a][:normal])>0 ? 1 : -1) : 0
      end
      face=manual_face_sign(model,contact[:a],contact[:b]) if face==0 || face=='auto'
      record=record_for(contact[:a][:path],contact[:b][:path],template,catalog,face,payload['placement'])
      if type=='hinge'
        letter=template['name'].to_s.strip.upcase[/\s([ABC])\z/,1]
        record['hinge_type_locked']=true if letter && letter!=contact[:type]
      end
      record['workflow']['glue_all_edges']=payload['glue_all_edges']==true if type=='edge_banding'
      record['workflow']['edges']=payload['edges'] if type=='edge_banding' && payload['edges'].is_a?(Array)
      if type=='connector' && payload['anchor_world'] && record['placement'] && record['placement']['mode']=='single'
        value=Core.dot(Core.sub(payload['anchor_world'],contact[:base]),contact[:seam])
        raise ArgumentError, 'Điểm bấm nằm ngoài đoạn tiếp xúc hai tấm' unless value.between?(0,contact[:span])
        record['placement']={'mode'=>'single','ratio'=>value/contact[:span]}
      end
      record
    end
    # "Tự động" face for manual links: as the rule sets, a face another board lies against
    # first (cam_face_hidden), then the 1700 mm rule measured from the SketchUp origin (or the
    # foot of the top-level object holding board A, cam_face_datum 0).
    def manual_face_sign(model,a,b=nil)
      top=resolve(model,a[:path].first(1)).last;box=top.bounds
      policy=Operations.policy(Workflow.settings(stored_config || {}))
      up=[0,0,1];low=policy['cam_face_datum']>0 ? 0.0 : box.min.z.to_f*25.4;middle=mm_point(box.center)
      limit=policy['cam_face_height']
      gaps=b && policy['cam_face_hidden']>0 ? Workflow.cover_gaps(a,b,solid_index(model)) : nil
      Workflow.cam_face_sign(a,low,middle,up,limit,gaps) || 1
    end
    def public_report(report,mode,dry,created=0,updated=0,removed=0)
      {'mode'=>mode,'dry'=>dry,'panels'=>report.fetch('panels',[]),'contacts'=>report.fetch('contacts',0),
       'rows'=>report.fetch('plans',[]).map { |r| {'pair'=>r['_pair'],'template'=>r['template']['name'],'features'=>(r['_features']||[]).length,'operation'=>r.fetch('operation','connector'),'layers'=>(r['_features']||[]).map { |f| f['layer'] }.uniq,'suppressed'=>r['_suppressed']} },
       'skipped'=>report.fetch('skipped',[]),'errors'=>report.fetch('errors',[]),'created'=>created,'updated'=>updated,'removed'=>removed}
    end
    def workflow_result(value)
      if @dialog && @dialog.visible?
        @dialog.execute_script("window.HPLinkWorkflowResult(#{JSON.generate(value)})")
      end
      value
    end
    def commit_plans(model,items,replace_existing=true,role_overrides=nil,reconcile_paths=nil,forget_cabinets=[])
      data=records(model);updates=0;created=0;chosen=[]
      items.each do |record,prepared|
        existing=data.find { |r| relation_key(r)==relation_key(record) }
        next if existing && !replace_existing
        if existing
          assert_no_output_duplicates!(model,existing)
          record['id']=existing['id']
          %w[output_pid outputs output_format output_fingerprint].each { |key| record[key]=existing[key] if existing.key?(key) };updates+=1
        else
          created+=1
        end
        chosen << [record,prepared,existing]
      end
      retired=replace_existing && reconcile_paths ? data.select { |r| r.dig('workflow','mode')=='auto' && %w[a b].all? { |owner| reconcile_paths.include?(r[owner]) } && !chosen.any? { |_,_,old| old==r } && !items.any? { |new,_| relation_key(new)==relation_key(r) } } : []
      raise ArgumentError, 'Vùng chọn đã có liên kết; bật Thay thế liên kết HP LINK để tạo lại.' if chosen.empty? && retired.empty?
      raise ArgumentError, "Model vượt #{MAX_RELATIONS} quan hệ HP LINK" if data.length+created-retired.length>MAX_RELATIONS
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: tạo liên kết vùng chọn',true);started=true
        forget_removed!(model,forget_cabinets)
        roles=JSON.parse(model.get_attribute(DICT,'roles','{}'))
        new_records=chosen.map(&:first);before_anchor=anchor_snapshot(data)
        isolate_sources!(model,data,new_records+retired,[roles,role_overrides].compact)
        purge_copied_outputs!(model,data,new_records)
        retired.each { |record| erase_outputs(model,record);data.delete(record) }
        chosen.each do |record,prepared,existing|
          render_output(model,record,prepared[:features]);record['signature']=prepared[:signature];record['status']=prepared[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=prepared[:suppressed]
          data.delete(existing) if existing;data << record
        end
        capture_changed_anchors!(model,data,before_anchor,new_records.map { |r| r['id'] })
        save_records(model,data)
        if role_overrides
          role_overrides.each { |key,value| value=='auto' ? roles.delete(key) : roles[key]=value }
          # The same choices by OneClick sheet_id, so they survive a redraw (refresh.rb).
          by_ident=(JSON.parse(model.get_attribute(DICT,'roles_ident','{}')) rescue {})
          role_overrides.each do |key,value|
            entity=(resolve(model,key.split('/').map(&:to_i)).last rescue nil);next unless entity
            value=='auto' ? by_ident.delete(panel_ident(entity)) : by_ident[panel_ident(entity)]=value
          end
          model.set_attribute(DICT,'roles_ident',JSON.generate(by_ident))
        end
        model.set_attribute(DICT,'roles',JSON.generate(roles))
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false
      refresh_labels(model)
      relation_status
      [created,updates,retired.length]
    end
    def relation_key(record)
      op=record.fetch('operation',Operations.kind(record['template']))
      # One hinge set per door, whatever it hangs on (a new hinge replaces the old one).
      return [[record['a']],op] if op=='hinge'
      key=[[record['a'],record['b']].sort,op]
      # Edge banding: one relation per board and band type, so edges can carry different bands.
      key << (record['template'] || {})['id'] if op=='edge_banding' && record.dig('workflow','edges')
      key
    end
    def all_edge_keys(panel)
      return edge_face_groups(panel).map { |g| g[:key] } if panel[:faces] && panel[:local_box]
      panel[:axes].each_index.reject { |i| i==panel[:ti] }.flat_map { |i| ["#{i}:-1","#{i}:1"] }
    end
    def edge_painted?(panel,record,edge)
      group=(edge_face_groups(panel).find { |g| g[:key]==edge } rescue nil)
      faces=group ? group[:faces] : panel[:faces]
      faces.any? { |f| f.valid? && f.get_attribute(DICT,'band_relation')==record['id'] }
    end
    def hand_band_edge(model,data,record,edge,panel)
      record=JSON.parse(JSON.generate(record));old=data.find { |r| r['id']==record['id'] }
      record['workflow']['hand_edges']=((record['workflow']['hand_edges'] || [])+[edge]).uniq
      prepared=plan(model,record)
      unless prepared[:features].any? { |f| f['edge_key']==edge }
        return result("Cạnh này ngắn hơn chiều dài dán cạnh tối thiểu: không dán #{record['template']['name']}.")
      end
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: dán một cạnh',true);started=true
        before_anchor=anchor_snapshot(data)
        render_output(model,record,prepared[:features]);record['signature']=prepared[:signature]
        record['status']=prepared[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=prepared[:suppressed]
        data[data.index(old)]=record
        capture_changed_anchors!(model,data,before_anchor,[record['id']]);save_records(model,data)
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false;refresh_labels(model);relation_status
      result("Đã dán cạnh #{record['template']['name']} cho 1 cạnh của #{panel[:name]} (cạnh quy tắc tự động bỏ qua vì sát tấm khác — dán theo tay, giữ khi Cập nhật).")
    end
    def repaint_banding(model,data,record)
      prepared=plan(model,record)
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: dán lại cạnh',true);started=true
        render_output(model,record,prepared[:features]);record['signature']=prepared[:signature]
        record['status']=prepared[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=prepared[:suppressed]
        save_records(model,data);model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      result("Đã dán lại cạnh #{record['template']['name']} (dấu dán cạnh của tấm bị mất khi tấm được dựng lại).")
    end
    # Manual one-edge banding: the edge moves to the chosen band type on this board.
    def band_edge(model,payload)
      record=manual_record(model,payload);edge=payload.fetch('edges').first
      panel=read_panel(resolve(model,record['a']));data=records(model);changes=[];drops=[]
      data.each do |r|
        next unless r.fetch('operation',Operations.kind(r['template']))=='edge_banding' && r['a']==record['a']
        edges=r.dig('workflow','edges') || all_edge_keys(panel)
        same=(r['template'] || {})['id']==record['template']['id']
        if same && edges.include?(edge) && !r.dig('workflow','edges')
          return result("Cạnh này đã dán #{record['template']['name']}.") if edge_painted?(panel,r,edge)
          planned=((plan(model,r)[:features] rescue nil) || []).map { |f| f['edge_key'] }
          # The relation says banded but the faces lost their band (another plugin — HP Dogbone —
          # rebuilt the board's faces): paint the board's banding again instead of refusing.
          return repaint_banding(model,data,r) if planned.include?(edge)
          # The rule set leaves this edge bare (a board or door stands against it): banded by
          # hand, the edge is glued anyway and stays glued through Cập nhật.
          return hand_band_edge(model,data,r,edge,panel)
        end
        if same && r.dig('workflow','edges')
          record['id']=r['id'];%w[outputs output_format output_fingerprint anchors].each { |k| record[k]=r[k] if r.key?(k) }
          record['workflow']['edges']=(edges+[edge]).uniq;drops << r
        elsif edges.include?(edge)
          rest=edges-[edge];r=JSON.parse(JSON.generate(r))
          (r['workflow'] ||= {})['edges']=rest
          changes << r
        end
      end
      record['workflow']['edges'] ||= [edge]
      prepared=plan(model,record)
      planned=changes.map { |r| [r,r['workflow']['edges'].empty? ? nil : plan(model,r)] }
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: dán một cạnh',true);started=true
        roles=JSON.parse(model.get_attribute(DICT,'roles','{}'));before_anchor=anchor_snapshot(data)
        isolate_sources!(model,data,[record],[roles])
        planned.each do |r,prep|
          old=data.find { |x| x['id']==r['id'] }
          if prep
            render_output(model,r,prep[:features]);r['signature']=prep[:signature];r['status']=prep[:suppressed] ? 'suppressed' : 'ok'
            data[data.index(old)]=r
          else
            erase_outputs(model,old);data.delete(old)
          end
        end
        render_output(model,record,prepared[:features]);record['signature']=prepared[:signature]
        record['status']=prepared[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=prepared[:suppressed]
        drops.each { |r| data.delete(r) };data << record
        capture_changed_anchors!(model,data,before_anchor,[record['id']]+planned.map { |r,_| r['id'] });save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles))
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false;refresh_labels(model);relation_status
      result("Đã dán cạnh #{record['template']['name']} cho 1 cạnh của #{panel[:name]}.")
    end
    # Accept relations one by one; a relation whose holes collide with already accepted
    # ones on the same board is dropped and reported instead of blocking the whole run.
    def filter_shared_plans(items,cache,errors)
      accepted=[];by_owner=Hash.new { |h,k| h[k]=[] }
      items.each do |record,prepared|
        context={};own=[]
        %w[a b].each { |owner| context[record[owner].join('/').to_sym]=cache[record[owner]] }
        prepared[:features].each { |f| own << f.merge('owner'=>record[f['owner']].join('/')) }
        keys=own.map { |f| f['owner'] }.uniq
        begin
          Core.validate_features(keys.flat_map { |k| by_owner[k] }+own,context) unless own.empty?
          own.each { |f| by_owner[f['owner']] << f };accepted << [record,prepared]
        rescue ArgumentError => e
          errors << {'pair'=>record['_pair'] || 'Liên kết','reason'=>e.message+' — bỏ qua liên kết này, các liên kết khác vẫn được tạo'}
        end
      end
      accepted
    end
    # Every solid of the model (boards, walls, fillers: a group or component with faces of its
    # own) as 8 world corners in mm, for the hidden-face test of cams. HP LINK's contours and
    # tags are left out; hidden objects count (hiding a door to look inside changes nothing).
    def solid_index(model)
      list=[];boxes={};stack=model.entities.select { |e| instance?(e) }.map { |e| [[e],e.transformation] }
      until stack.empty?
        path,tr=stack.pop;node=path.last
        next if node.get_attribute(DICT,'generated',false) || label_node?(node) || label_set?(node)
        ents=entities(node)
        local,thick=boxes.fetch(node.definition) do
          faces=ents.grep(Sketchup::Face);box=nil;big=nil
          if faces.length>=MIN_BOARD_FACES
            box=Geom::BoundingBox.new;faces.each { |f| f.vertices.each { |v| box.add(v.position) } }
            # Thicker than any board (a wall, a pillar): its own large faces are tested.
            big=faces.select { |f| f.area*645.16>=2500 } if [box.width,box.height,box.depth].map(&:to_f).min*25.4>60
          end
          boxes[node.definition]=[box,big]
        end
        if local
          walls=thick && thick.map do |f|
            normal=f.normal.transform(tr).normalize.to_a;points=f.vertices.map { |v| mm_point(v.position.transform(tr)) }
            [normal,Core.dot(normal,points.first),(0..2).map { |i| points.map { |q| q[i] }.min },(0..2).map { |i| points.map { |q| q[i] }.max }]
          end
          list << Workflow.solid(path.map(&:persistent_id),(0..7).map { |i| mm_point(local.corner(i).transform(tr)) },walls)
        end
        break if list.length>=50_000
        ents.each { |e| stack << [path+[e],tr*e.transformation] if instance?(e) } if path.length<20
      end
      list
    end
    def auto_execute(payload,dry=false)
      panel_memo_reset
      model=Sketchup.active_model;config=check_config(payload.fetch('config'));store_config(config)
      scan=scan_panels(model);panels=scan['panels']
      saved_roles=JSON.parse(model.get_attribute(DICT,'roles','{}'))
      overrides=saved_roles.merge(payload.fetch('roles',{}))
      # Doors whose hinge side was swapped by hand keep that side when the rule set runs again.
      sides=records(model).select { |r| r['hinge_side'] && hinge_record?(r) }.to_h { |r| [r['a'].join('/'),r['hinge_side']] }
      options=payload.fetch('options',{}).merge('hinge_sides'=>sides,'solids'=>lambda { solid_index(model) })
      report=Workflow.auto_plan(panels,config,payload.fetch('rule_set_id'),payload.fetch('product','wardrobe'),overrides,options)
      report['skipped']+=scan['rejected'].map { |r| {'pair'=>r['name'],'reason'=>r['reason']} }
      # Doors whose hinge type was chosen by hand keep that hinge.
      locked=records(model).select { |r| hinge_record?(r) && (r['hinge_type_locked'] || (r['hinge_side'] && r.dig('workflow','mode')=='manual')) }.map { |r| r['a'] }
      report['plans'].reject! do |draft|
        next false unless draft['operation']=='hinge' && locked.include?(draft['a'])
        report['skipped'] << {'pair'=>draft['_pair'],'key'=>'ban_le','reason'=>'Bản lề chọn tay (khóa loại A/B/C hoặc đổi bên sang tấm ngoài tủ): giữ nguyên'};true
      end
      cache=panels.each_with_object({}) { |p,h| h[p[:path]]=p };cache[:selection_panels]=panels;items=[];sources={};existing_records=records(model)
      report['plans'].each do |draft|
        record=draft.reject { |k,_| k.start_with?('_') };record['id']=SecureRandom.uuid;record['datum']='a_local'
        # Remember the cabinet and the run options: Cập nhật links this cabinet again with them.
        scope=(cache[record['a']] || {})[:scope]
        record['workflow']=record['workflow'].merge('run'=>payload.fetch('options',{}).reject { |k,_| k=='hinge_sides' })
        record['workflow']['cabinet']=scope.split('/').map(&:to_i) if scope && scope!='selection'
        # Keep a face the user flipped by hand (Đảo mặt tool) when the rule set is re-run.
        # Edges banded by hand on top of the rule set's banding stay banded.
        if record['operation']=='edge_banding' && (hand=existing_records.find { |r| r.dig('workflow','hand_edges') && relation_key(r)==relation_key(record) })
          record['workflow']['hand_edges']=hand['workflow']['hand_edges']
        end
        locked=existing_records.find { |r| r['face_locked'] && relation_key(r)==relation_key(record) }
        if locked
          record['face_sign']=locked['face_sign'];record['face_locked']=true
          record['flipped_stations']=locked['flipped_stations'] if locked['flipped_stations']
          record['station_moves']=locked['station_moves'] if locked['station_moves']
        end
        begin
          prepared=plan(model,record,cache,draft['_features']);record['_pair']=draft['_pair'];sources[record.object_id]=draft;items << [record,prepared]
        rescue ArgumentError => e
          report['errors'] << {'pair'=>draft['_pair'],'reason'=>e.message}
        end
      end
      items=filter_shared_plans(items,cache,report['errors'])
      # Drop pairs that failed so the report table matches what is written.
      kept=items.map { |record,_| sources[record.object_id] }
      items.each { |record,_| record.delete('_pair') }
      report['plans']=report['plans'].select { |draft| kept.any? { |k| k.equal?(draft) } }
      if dry || (payload['stop_on_error']==true && !report['errors'].empty?)
        return workflow_result(public_report(report,'auto',true))
      end
      if items.empty? && !records(model).any? { |r| r.dig('workflow','mode')=='auto' && %w[a b].all? { |owner| panels.any? { |p| p[:path]==r[owner] } } }
        return workflow_result(public_report(report,'auto',false))
      end
      # A deliberate run of the rule set regenerates everything it produces on these cabinets.
      forget=items.filter_map { |record,_| (c=record.dig('workflow','cabinet')) && c.join('/') }.uniq
      created,updated,removed=commit_plans(model,items,payload.fetch('replace_existing',true),payload.fetch('roles',{}),panels.map { |p| p[:path] },forget)
      workflow_result(public_report(report,'auto',false,created,updated,removed))
    end
    # A hand-made joint keeps clear of the machining already on its two boards (HP LINK's and
    # other plugins' fittings): a hole on
    # the same spot of the same face, or closer than two_face_offset on the other face (as
    # the rule sets stagger), moves along the joint (10, 20 … 60 mm either way) until clear.
    # Returns [prepared, warnings].
    def avoid_existing!(model,record,prepared,cache,replace=true)
      return [prepared,[]] unless record.fetch('operation',Operations.kind(record['template']))=='connector' && prepared && !prepared[:suppressed]
      offset=Operations.policy(record['production_settings'] || {})['two_face_offset'];offset=10.0 if offset<=0
      boards=[record['a'],record['b']];key=relation_key(record)
      far_obstacles=[]
      obstacles=records(model).flat_map do |r|
        next [] if r['id']==record['id'] || (replace && relation_key(r)==key) || ([r['a'],r['b']] & boards).empty?
        next [] unless %w[ok suppressed].include?(r['status'])
        features=(plan(model,r,cache)[:features] rescue nil) || []
        far_obstacles+=Workflow.far_face_marks(cache[r['a']],cache[r['b']],features)
        Workflow.face_marks(cache[r['a']],cache[r['b']],features,true)
      end
      obstacles+=[cache[record['a']],cache[record['b']]].compact.uniq { |b| b[:path] }.flat_map { |b| foreign_marks(model,b) }
      return [prepared,[]] if obstacles.empty?
      overlap=lambda { |p,q,gap| p.zip(q).all? { |(a0,a1),(b0,b1)| [a1,b1].min-[a0,b0].max>gap } }
      # Pilot holes drilled from the far face (dogbone Mặt đối diện) and slots reaching
      # through the board (dogbone 13 + 13 in 17.5) on a shared side / divider keep clear too.
      clash=lambda do |m,far=false|
        obstacles.any? do |o|
          next false unless o[0]==m[0]
          if o[1]==m[1] # same face: holes touch; a far-face hole: closer than the offset
            overlap.call(m[4],o[4],-1.0) || ((far || far_obstacles.include?(o)) && overlap.call(m[4],o[4],-offset+0.01))
          else # other face: closer than the offset; outlines over each other right through
            Core.length(Core.sub(o[2],m[2]))<offset-0.01 || (m[3]+o[3]>=m[5]-0.01 && overlap.call(m[4],o[4],0.01))
          end
        end
      end
      clashing=lambda do |features|
        a,b=cache[record['a']],cache[record['b']];far=Workflow.far_face_marks(a,b,features)
        (Workflow.face_marks(a,b,features,true).select { |m| clash.call(m) }+far.select { |m| clash.call(m,true) }).map { |m| m[6] }.compact.uniq
      end
      warnings=[]
      clashing.call(prepared[:features]).each do |station|
        moves=record['auto_moves'] || {};done=false
        (1..12).flat_map { |k| [k*offset,-k*offset] }.each do |step|
          trial=moves.merge(station=>moves[station].to_f+step);saved=record['auto_moves']
          record['auto_moves']=trial
          attempt=(plan(model,record,cache) rescue nil)
          if attempt && !attempt[:suppressed] && attempt[:features].length==prepared[:features].length && !clashing.call(attempt[:features]).include?(station)
            prepared=attempt;done=true;break
          end
          saved.nil? ? record.delete('auto_moves') : record['auto_moves']=saved
        end
        warnings << "Vị trí #{station}: không né được lỗ khoan đã có trên tấm (kiểm tra lại bằng tay)." unless done
      end
      [prepared,warnings]
    end
    # Banding by hand on what is selected when it is not one board: a group of boards (the
    # CÁNH group of a cabinet, a whole cabinet) or several boards get every board banded.
    def band_selection?(model,payload)
      return false if payload['a_path'] || payload['b_path'] || Operations.kind(payload.fetch('template'))!='edge_banding'
      chosen=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) && !label_node?(e) }
      return false if chosen.empty?
      chosen.length>1 || !(read_panel((model.active_path || [])+[chosen.first]) rescue nil)
    end
    def band_selection(model,payload,dry)
      config=payload['config'] && check_config(payload['config']);store_config(config) if config
      template=payload.fetch('template');catalog=payload.fetch('catalog',[template])
      prefix=model.active_path || []
      roots=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) && !label_node?(e) }
      scan=scan_roots(model,roots.map { |root| prefix+[root] })
      raise ArgumentError, 'Vùng chọn không có tấm nào để dán cạnh.' if scan['panels'].empty?
      cache={};items=[];errors=[]
      scan['panels'].each do |panel|
        cache[panel[:path]]=panel
        record=record_for(panel[:path],panel[:path],template,catalog)
        record['workflow']['glue_all_edges']=payload['glue_all_edges']==true
        begin
          items << [record,plan(model,record,cache)]
        rescue ArgumentError => e
          errors << {'pair'=>panel[:name],'reason'=>e.message}
        end
      end
      report={'plans'=>items.map { |r,prep| r.merge('_features'=>prep[:features],'_suppressed'=>prep[:suppressed],'_pair'=>cache[r['a']][:name]) },
        'panels'=>[],'contacts'=>0,'errors'=>errors,
        'skipped'=>items.filter_map { |r,prep| {'pair'=>cache[r['a']][:name],'reason'=>prep[:suppressed]} if prep[:suppressed] }+scan['rejected'].map { |r| {'pair'=>r['name'],'reason'=>r['reason']} }}
      return workflow_result(public_report(report,'manual',true)) if dry || items.empty?
      created,updated=commit_plans(model,items,payload.fetch('replace_existing',true))
      workflow_result(public_report(report,'manual',false,created,updated))
    end
    def manual_execute(payload,dry=false)
      panel_memo_reset
      model=Sketchup.active_model
      return band_edge(model,payload) if !dry && payload['edges'].is_a?(Array) && !payload['edges'].empty?
      return band_selection(model,payload,dry) if band_selection?(model,payload)
      record=manual_record(model,payload);cache={};prepared=plan(model,record,cache)
      prepared,warnings=avoid_existing!(model,record,prepared,cache,payload.fetch('replace_existing',true))
      report={'plans'=>[record.merge('_features'=>prepared[:features],'_suppressed'=>prepared[:suppressed],'_pair'=>"#{cache[record['a']][:name]} ↔ #{cache[record['b']][:name]}")],
        'panels'=>[],'contacts'=>1,'skipped'=>prepared[:suppressed] ? [{'pair'=>'Thủ công','reason'=>prepared[:suppressed]}] : [],
        'errors'=>warnings.map { |w| {'pair'=>'Thủ công','reason'=>w} }}
      return workflow_result(public_report(report,'manual',true)) if dry
      created,updated=commit_plans(model,[[record,prepared]],payload.fetch('replace_existing',true))
      workflow_result(public_report(report,'manual',false,created,updated))
    end
  end
end
