# encoding: UTF-8
# Durable relation anchors survive regenerated SketchUp persistent IDs.
module HPLink3
  ANCHOR_VERSION=1
  SOURCE_KEYS=%w[node_id sheet_id fuji_oneclick_id component_id document_id].freeze
  class << self
    def identity_info(entity,stamp=false)
      token=entity.get_attribute(DICT,'source_uuid',nil)
      external={}
      [entity,entity.definition].each_with_index do |holder,index|
        SOURCE_KEYS.each do |key|
          value=holder.get_attribute('fuji_dict',key,nil)
          next unless value.is_a?(String) || value.is_a?(Numeric)
          value=value.to_s
          external["#{index}:#{key}"]=value if !value.empty? && value.length<=160
        end
      end
      # OneClick boards / frames already carry their own ids (sheet_id, node_id...): HP LINK
      # writes nothing on them. Only loose boards get an HP token.
      if stamp && !token && external.empty?
        token=SecureRandom.uuid;entity.set_attribute(DICT,'source_uuid',token)
      end
      {'pid'=>entity.persistent_id,'token'=>token,'external'=>external,'name'=>entity.name.to_s,
       'definition'=>entity.definition.name.to_s.sub(/#\d+\z/,''),'tag'=>entity.layer.name.to_s}
    end
    def identity_score(saved,current)
      return 100 if saved['token'] && saved['token']==current['token']
      matches=(saved['external'] || {}).keys.select { |key| saved['external'][key]==current.fetch('external',{})[key] }
      return 0 if matches.empty?
      base=matches.map { |key| (key.match?(/:(node_id|component_id|document_id)\z/) ? 95 : key.end_with?(':sheet_id') ? 90 : 85)-(key.start_with?('1:') ? 20 : 0) }.max
      base+[matches.length,3].min*0.5
    end
    def watch_sources(model,path)
      watch_entities(model,model.entities)
      path.each { |entity| watch_entities(model,entities(entity)) }
    end
    def watch_entities(model,collection)
      return if safe_mode?
      return unless collection.respond_to?(:add_observer)
      @entity_watchers ||= {};key=[model.object_id,collection.object_id]
      return if @entity_watchers[key]
      observer=EntityWatcher.new(model);collection.add_observer(observer);@entity_watchers[key]=[collection,observer]
    end
    def scope_scan(model,ids,context)
      key=ids.join('/')
      context[key] ||= begin
        root=ids.empty? ? [] : resolve(model,ids)
        world=root.inject(Geom::Transformation.new) { |t,e| t*e.transformation }
        inverse=world.inverse;queue=(root.empty? ? model.entities : entities(root.last)).select { |e| instance?(e) }.map { |e| root+[e] }
        panels=[];visits=0;minimum=[Float::INFINITY]*3;maximum=[-Float::INFINITY]*3
        watch_sources(model,root)
        until queue.empty?
          path=queue.pop;node=path.last;next if node.get_attribute(DICT,'generated',false)
          visits+=1;raise ArgumentError, 'Cụm cần khôi phục vượt giới hạn 50000 đối tượng / 20 cấp.' if visits>50_000 || path.length>20
          begin
            panel=read_panel(path)
            center=mm_point(su_point(panel[:center]).transform(inverse))
            normal=Core.unit(Geom::Vector3d.new(panel[:normal]).transform(inverse).to_a)
            8.times do |mask|
              point=panel[:center].dup
              3.times { |i| point=Core.add(point,Core.mul(panel[:axes][i],panel[:sizes][i]/2.0*(((mask>>i)&1)==1 ? 1 : -1))) }
              local=mm_point(su_point(point).transform(inverse))
              3.times { |i| minimum[i]=[minimum[i],local[i]].min;maximum[i]=[maximum[i],local[i]].max }
            end
            panels << {panel:panel,identity:identity_info(node),center:center,normal:normal,path:path.map(&:persistent_id)}
            watch_sources(model,path)
            raise ArgumentError, "Cụm cần khôi phục vượt giới hạn #{MAX_PANELS} tấm." if panels.length>MAX_PANELS
          rescue ArgumentError => e
            raise if panels.length>MAX_PANELS || e.message.start_with?('Cụm cần khôi phục')
            entities(node).each { |child| queue << path+[child] if instance?(child) }
          end
        end
        panels.each { |item| item[:position]=3.times.map { |i| size=maximum[i]-minimum[i];size>1.0e-6 ? (item[:center][i]-minimum[i])/size : 0.5 } }
        {panels:panels,world:world,inverse:inverse}
      end
    end
    def common_scope(record)
      a,b=record.values_at('a','b');n=0
      n+=1 while n<[a.length,b.length].min-1 && a[n]==b[n]
      a.first(n)
    end
    def source_descriptor(item)
      {'identity'=>item[:identity],'position'=>item[:position],'normal'=>item[:normal],'thickness'=>item[:panel][:thickness]}
    end
    def anchor_pending?(record,manual=false)
      !record['anchors'] && (manual || !record['anchor_error'])
    end
    # Paths of every relation before an edit, to see afterwards which ones moved.
    def anchor_snapshot(data);data.to_h { |r| [r['id'],[r['a'],r['b']]] };end
    # Anchors only for relations that are new, changed (ids), moved by the edit or have none:
    # capturing all of them scanned every cabinet of the model on each change (849 relations
    # in C_V_NH_P_KH_CH__B_P_2.skp — a rule-set run on one cabinet took that long).
    def capture_changed_anchors!(model,data,before,ids=[])
      list=data.select { |r| !r['anchors'] || ids.include?(r['id']) || before[r['id']]!=[r['a'],r['b']] }
      capture_anchors!(model,list) unless list.empty?
    end
    def capture_anchors!(model,data,context={})
      data.each do |record|
        next if record['status']=='error'
        begin
          scope=common_scope(record);scan=scope_scan(model,scope,context)
          paths=%w[a b].map { |owner| resolve(model,record[owner]) }
          paths.each { |path| path.each { |entity| identity_info(entity,true) } }
          chain=scope.empty? ? [] : resolve(model,scope).map { |e| identity_info(e,true) }
          sources={}
          %w[a b].each_with_index do |owner,i|
            item=scan[:panels].find { |entry| entry[:path]==record[owner] }
            raise ArgumentError, 'Không lấy được dấu tấm' unless item
            item[:identity]=identity_info(paths[i].last,true);sources[owner]=source_descriptor(item)
          end
          a=scan[:panels].find { |item| item[:path]==record['a'] }[:panel]
          b=scan[:panels].find { |item| item[:path]==record['b'] }[:panel]
          contact=Operations.context(a,b,record.fetch('operation',Operations.kind(record['template'])))
          if record.fetch('seam_sign',1)==-1 || (!record['datum'] && Core.dot(contact[:seam],Core.cross(a[:normal],b[:normal]))<0)
            contact=contact.merge(seam:Core.mul(contact[:seam],-1))
          end
          seam=Core.unit(Geom::Vector3d.new(contact[:seam]).transform(scan[:inverse]).to_a)
          record['anchors']={'version'=>ANCHOR_VERSION,'scope'=>chain,'sources'=>sources,'seam'=>seam}
          record.delete('anchor_error')
        rescue ArgumentError => e
          record['anchor_error']=e.message
          # Keep any earlier snapshot when the stock is temporarily incomplete.
        end
      end
      remember_idents!(model,data)
    end
    def recover_scope(model,chain)
      path=[];collection=model.entities
      chain.each do |saved|
        candidates=collection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) }
        node=candidates.find { |e| e.persistent_id==saved['pid'] }
        unless node
          ranked=candidates.map { |e| [e,identity_score(saved,identity_info(e))] }.select { |_,score| score>0 }
          best=ranked.map(&:last).max
          choices=ranked.select { |_,score| score==best }
          raise ArgumentError, 'Không xác định duy nhất cụm tủ sau khi OneClick dựng lại. Mở Khôi phục liên kết để gắn lại.' unless choices.length==1
          node=choices.first.first
        end
        path << node;collection=entities(node)
      end
      path.map(&:persistent_id)
    end
    def match_source(saved,scan)
      raise ArgumentError, 'Thiếu dấu chi tiết; dùng Gắn lại trên 2 tấm đang chọn.' unless saved
      candidates=scan[:panels].select do |item|
        Core.dot(saved.fetch('normal'),item[:normal]).abs>0.98 &&
          (item[:panel][:thickness]-saved.fetch('thickness')).abs<=[5.0,saved['thickness']*0.35].max
      end
      ranked=candidates.map { |item| [item,identity_score(saved.fetch('identity'),item[:identity])] }
      best=ranked.map(&:last).max || 0
      candidates=ranked.select { |_,score| score==best }.map(&:first) if best>0
      scored=candidates.map do |item|
        distance=Core.length(Core.sub(saved.fetch('position'),item[:position]))
        [item,distance]
      end.sort_by(&:last)
      limit=best>0 ? 0.45 : 0.10
      raise ArgumentError, 'Không tìm thấy chi tiết tương ứng trong đúng cụm tủ; dùng Gắn lại trên 2 tấm.' if scored.empty? || scored.first.last>limit
      if scored.length>1 && scored[1].last-scored[0].last<0.045
        raise ArgumentError, 'Có nhiều chi tiết tương tự; không tự gắn nhầm. Chọn lại hai tấm để khôi phục.'
      end
      scored.first.first
    end
    def recover_record!(model,record,context)
      paths={};missing=[]
      %w[a b].each do |owner|
        begin;read_panel(resolve(model,record.fetch(owner)));paths[owner]=record[owner]
        rescue ArgumentError;missing << owner;end
      end
      return false if missing.empty?
      anchors=record['anchors']
      raise ArgumentError, 'Liên kết bản cũ chưa có dấu khôi phục. Chọn 2 tấm → Khôi phục liên kết → Gắn lại.' unless anchors && anchors['version']==ANCHOR_VERSION
      scope=recover_scope(model,anchors.fetch('scope'));scan=scope_scan(model,scope,context)
      # Model-wide geometric guessing is deliberately disallowed for loose boards.
      raise ArgumentError, 'Tấm rời bị thay ID; chọn hai tấm để gắn lại.' if scope.empty? && missing.any? { |owner| (anchors['sources'][owner]['identity']['external']||{}).empty? && !anchors['sources'][owner]['identity']['token'] }
      missing.each do |owner|
        item=match_source(anchors.fetch('sources')[owner],scan)
        if scope.empty? && identity_score(anchors['sources'][owner]['identity'],item[:identity])==0
          raise ArgumentError, 'Không dùng vị trí toàn model để đoán tấm rời. Chọn hai tấm để gắn lại.'
        end
        paths[owner]=item[:path]
      end
      raise ArgumentError, 'Không thể gắn hai đầu quan hệ vào cùng một tấm.' if paths['a']==paths['b'] && record.fetch('operation',Operations.kind(record['template']))!='edge_banding'
      registry=context[:assignments] ||= {}
      %w[a b].each do |owner|
        old=record[owner].join('/');target=paths[owner].join('/')
        # Another *old* board already moved onto this one = two boards collapsed into one. A
        # board that simply exists (key == value, e.g. relations already on the new boards)
        # is no conflict.
        raise ArgumentError, 'Ánh xạ chi tiết xung đột giữa các quan hệ.' if registry.any? { |key,value| key!=old && key!=value && value==target } || (registry[old] && registry[old]!=target)
      end
      a=read_panel(resolve(model,paths['a']));b=read_panel(resolve(model,paths['b']));contact=Operations.context(a,b,record.fetch('operation',Operations.kind(record['template'])))
      current_normal=Core.unit(Geom::Vector3d.new(a[:normal]).transform(scan[:inverse]).to_a)
      record['face_sign']=record.fetch('face_sign',1)*(Core.dot(current_normal,anchors['sources']['a']['normal'])<0 ? -1 : 1)
      current_seam=Core.unit(Geom::Vector3d.new(contact[:seam]).transform(scan[:inverse]).to_a)
      record['seam_sign']=Core.dot(current_seam,anchors.fetch('seam'))<0 ? -1 : 1
      record['datum']='a_local'
      %w[a b].each { |owner| registry[record[owner].join('/')]=paths[owner].join('/');record[owner]=paths[owner] }
      true
    end
    def repair_relation(payload)
      model=Sketchup.active_model;data=records(model);old=data.find { |r| r['id']==payload.fetch('id') }
      raise ArgumentError, 'Quan hệ không còn tồn tại.' unless old
      draft=manual_record(model,{'template'=>old['template'],'catalog'=>old['catalog'],'face_sign'=>old.fetch('face_sign',1),'placement'=>old['placement']})
      if data.any? { |r| r['id']!=old['id'] && relation_key(r)==relation_key(draft) }
        raise ArgumentError, 'Hai tấm đang chọn đã có một quan hệ HP LINK khác.'
      end
      draft['id']=old['id'];draft['workflow']=old['workflow'];draft['excluded_stations']=old['excluded_stations'] if old['excluded_stations']
      %w[outputs output_pid output_format].each { |key| draft[key]=old[key] if old.key?(key) }
      prepared=plan(model,draft)
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: gắn lại liên kết',true);started=true
        before_anchor=anchor_snapshot(data)
        roles=JSON.parse(model.get_attribute(DICT,'roles','{}'));isolate_sources!(model,data,[draft],[roles])
        render_output(model,draft,prepared[:features]);draft['signature']=prepared[:signature];draft['status']=prepared[:suppressed] ? 'suppressed' : 'ok';draft['suppressed_reason']=prepared[:suppressed]
        data.delete(old);data << draft;capture_changed_anchors!(model,data,before_anchor,[draft['id']])
        save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles));model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false;relation_status;result('Đã gắn lại quan hệ vào hai tấm đang chọn.')
    end
    def refresh_template(payload)
      config=check_config(payload.fetch('config'));id=payload.fetch('id')
      templates=config.fetch('templates');raise ArgumentError, 'Mẫu không tồn tại.' unless templates.any? { |t| t['id']==id }
      data=records(Sketchup.active_model);count=0
      data.each do |record|
        next unless record['template']['id']==id || (record['catalog']||[]).any? { |t| t['id']==id }
        replacement=templates.find { |t| t['id']==record['template']['id'] }
        raise ArgumentError, 'Thiếu mẫu gốc của quan hệ tổ hợp.' unless replacement
        record['template']=replacement;record['catalog']=Workflow.catalog_closure(replacement,templates)
        record['settings_dirty']=true;count+=1
      end
      store_config(config)
      return result('Model chưa có liên kết dùng mẫu này.') if count.zero?
      update(Sketchup.active_model,false,data)
    end
    # Stations listed per relation, recomputed only when its drawn output changed.
    def relation_stations(r)
      cache=(@station_cache ||= {});key=r['output_fingerprint'].to_s
      return cache[r['id']][1] if cache[r['id']] && cache[r['id']][0]==key && !key.empty?
      list=output_groups(Sketchup.active_model,r).map { |g| (JSON.parse(g.get_attribute(DICT,'feature','{}'))['station'] rescue nil) }.compact.uniq
      cache[r['id']]=[key,list];list
    end
    def relation_status
      return [] unless @dialog && @dialog.visible? # the list is only for the open dialog
      rows=records(Sketchup.active_model).map do |r|
        {'id'=>r['id'],'template'=>(r['template']||{})['name'] || '(Mẫu không xác định)','operation'=>r.fetch('operation',Operations.kind(r['template'])),'status'=>r['status'],'error'=>r['error'],'suppressed_reason'=>r['suppressed_reason'],
         'stations'=>relation_stations(r),
         'anchored'=>!!r['anchors'],'anchor_error'=>r['anchor_error'],'mode'=>(r['workflow']||{})['mode'],'pair'=>(r.dig('anchors','sources')||{}).values.map { |s| s.dig('identity','name') }.compact.join(' ↔ ')}
      end
      @dialog.execute_script("window.HPLinkRelations(#{JSON.generate(rows)})") if @dialog && @dialog.visible?
      rows
    end
  end
end
