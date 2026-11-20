# encoding: UTF-8
module HPLink3
  class << self
    def selected_output_paths(model,roots)
      queue=roots.map(&:dup);found=[];visits=0
      until queue.empty?
        ids=queue.pop
        begin;path=resolve(model,ids);rescue ArgumentError;next;end
        node=path.last;visits+=1
        raise ArgumentError, 'Đối tượng quá lớn để xóa một lượt (giới hạn 20000 group).' if visits>20000
        if node.get_attribute(DICT,'generated',false)
          found << ids
        else
          entities(node).each { |child| queue << ids+[child.persistent_id] if instance?(child) }
        end
      end
      found
    end
    def remove_selected
      model=Sketchup.active_model;prefix=(model.active_path || []).map(&:persistent_id)
      selected=model.selection.select { |e| instance?(e) }.map { |e| prefix+[e.persistent_id] }
      raise ArgumentError, 'Chọn tấm/cụm cần xóa tất cả liên kết HP LINK.' if selected.empty?
      remove_in_paths(model,selected)
    end
    # Counts what remove_in_paths would erase, for the confirmation prompt.
    def removal_summary(model,selected)
      data=records(model)
      relations=data.count { |r| selected.any? { |path| [r['a'],r['b']].any? { |p| p.first(path.length)==path } } }
      [relations,selected_output_paths(model,selected).length]
    end
    def remove_in_paths(model,selected)
      data=records(model);found=selected_output_paths(model,selected)
      remove=data.select { |r| selected.any? { |path| [r['a'],r['b']].any? { |p| p.first(path.length)==path } || (r['outputs'] || []).any? { |ref| ref['path']==path } || path==[r['output_pid']] } }
      raise ArgumentError, 'Đối tượng đang chọn không có liên kết HP LINK.' if remove.empty? && found.empty?
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: xóa tất cả liên kết trong đối tượng',true);started=true
        roles=JSON.parse(model.get_attribute(DICT,'roles','{}'));selection_map=selected.to_h { |ids| [ids.join('/'),true] }
        # Include orphaned/copy-owned contours while isolating their stock occurrence.
        pending=found.map { |ids| ids[0...-1] }.reject(&:empty?).uniq.map { |ids| {'a'=>ids,'b'=>ids.dup} }
        isolate_sources!(model,data,remove+pending,[roles,selection_map])
        note_removed!(model,remove)
        remove.each { |r| erase_outputs(model,r) }
        current_roots=selection_map.keys.map { |key| key.split('/').map(&:to_i) }
        remaining=selected_output_paths(model,current_roots)
        remaining.each { |ids| resolve(model,ids).last.erase! }
        save_records(model,data-remove);model.set_attribute(DICT,'roles',JSON.generate(roles));model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false;relation_status
      result("Đã xóa #{remove.length} quan hệ và các biên dạng HP LINK còn lại trong đối tượng đang chọn.")
    end
    def delete_relation(payload)
      model=Sketchup.active_model;data=records(model);record=data.find { |r| r['id']==payload.fetch('id') }
      raise ArgumentError, 'Liên kết không còn tồn tại.' unless record
      station=payload['station']
      if station
        raise ArgumentError, 'Mã vị trí liên kết không hợp lệ' unless station.is_a?(String) && station.length<=100
        prepared=plan(model,record)
        raise ArgumentError, 'Vị trí đã bị xóa hoặc không còn tồn tại.' unless prepared[:features].any? { |f| f['station']==station }
        record['excluded_stations']=(record.fetch('excluded_stations',[])+[station]).uniq
        prepared=plan(model,record)
      end
      @busy=true;started=false
      begin
        model.start_operation(station ? 'HP LINK: xóa một vị trí liên kết' : 'HP LINK: xóa một quan hệ',true);started=true
        roles=JSON.parse(model.get_attribute(DICT,'roles','{}'));isolate_sources!(model,data,[record],[roles])
        if station
          render_output(model,record,prepared[:features]);record['signature']=prepared[:signature]
          record['status']=prepared[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=prepared[:suppressed]
        else
          note_removed!(model,[record])
          erase_outputs(model,record);data.delete(record)
        end
        save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles));model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false;relation_status
      result(station ? 'Đã xóa cả cặp biên dạng cam/chốt hoặc mộng âm/dương của vị trí đã chọn.' : 'Đã xóa quan hệ và các biên dạng tương ứng trên hai tấm.')
    end
    def delete_picked_station
      model=Sketchup.active_model;prefix=model.active_path || []
      groups=model.selection.select { |e| instance?(e) && e.get_attribute(DICT,'generated',false) }
      if groups.length!=1
        # Nothing usable selected: switch to the click tool instead of failing.
        model.select_tool(DeleteStationTool.new)
        return result('Bấm vào điểm liên kết (cam, chốt, mộng, rãnh) cần xóa trên model. Esc để thoát.')
      end
      delete_station_path(model,prefix+[groups.first])
    end
    # entity_path: full instance path from the model root down to the output group.
    def delete_station_path(model,entity_path)
      group=entity_path.last;id=group.get_attribute(DICT,'relation_id');data=records(model);record=data.find { |r| r['id']==id }
      feature=JSON.parse(group.get_attribute(DICT,'feature','{}'))
      return delete_orphan_station(model,entity_path,feature) unless record
      path=entity_path.map(&:persistent_id)
      # A shared definition shows the same group under every copy; match the group itself.
      owned=(record['outputs'] || []).any? { |ref| ref['path']==path || ref['path'].last==group.persistent_id }
      return delete_orphan_station(model,entity_path,feature) unless owned
      raise ArgumentError, 'Biên dạng bản cũ chưa có mã vị trí. Bấm Cập nhật một lần, rồi chọn lại vị trí cần xóa.' if record.fetch('operation',Operations.kind(record['template']))=='connector' && !feature['station']
      delete_relation({'id'=>id,'station'=>feature['station']}.compact)
    end
    # Contours copied together with a cabinet keep a relation_id that no record owns.
    # Remove the clicked contour and its partner of the same station near it.
    def delete_orphan_station(model,entity_path,feature)
      group=entity_path.last;id=group.get_attribute(DICT,'relation_id');station=feature['station']
      scope=entity_path.length>=3 ? entities(entity_path[-3]) : model.entities
      victims=[group]
      queue=scope.select { |e| instance?(e) }.map { |e| [e,0] }
      until queue.empty?
        node,depth=queue.shift
        if node.get_attribute(DICT,'generated',false)
          other=JSON.parse(node.get_attribute(DICT,'feature','{}')) rescue {}
          victims << node if node.get_attribute(DICT,'relation_id')==id && station && other['station']==station
        elsif depth<4
          entities(node).each { |child| queue << [child,depth+1] if instance?(child) }
        end
      end
      # Groups that a relation still owns (the original board's contours) are never touched.
      owned=records(model).flat_map { |r| (r['outputs'] || []).map { |ref| ref['path'].last } }
      victims=victims.uniq.reject { |e| owned.include?(e.persistent_id) }
      raise ArgumentError, 'Biên dạng này thuộc liên kết đang dùng; dùng Xóa vị trí trên đúng tấm gốc.' if victims.empty?
      raise ArgumentError, 'Thoát chỉnh sửa group liên kết HP LINK trước khi xóa.' if (model.active_path || []).any? { |e| victims.include?(e) }
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: xóa biên dạng bản sao',true);started=true
        victims.each { |e| e.erase! if e.valid? }
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false
      result("Đã xóa #{victims.length} biên dạng bản sao chưa gắn quan hệ HP LINK.")
    end
  end
end
