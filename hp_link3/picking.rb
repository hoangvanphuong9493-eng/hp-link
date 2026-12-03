# encoding: UTF-8
module HPLink3
  class PairTool
    def initialize(payload)
      @payload=payload;@first=nil;@hover=nil;@point=nil;@candidates=[];@pick=0;@edge=nil
    end
    def banding?;Operations.kind(@payload['template'])=='edge_banding';end
    def glue_all?;@payload['glue_all_edges']==true;end
    # Options ticked in the panel while the tool is running apply to the next click.
    def update_options(options);@payload=@payload.merge(options);end
    def activate
      hint={'edge_banding'=>'trỏ vào mặt cạnh hoặc sát mép tấm (cạnh sáng xanh) để dán 1 cạnh, trỏ giữa mặt lớn để dán các cạnh của tấm','hinge'=>'bấm cánh, sau đó bấm hồi / chia đứng','groove'=>'bấm tấm hậu, sau đó tấm nhận rãnh'}
      name=(@payload['template']||{})['name']
      Sketchup.status_text="HP LINK — #{name}: #{hint.fetch(Operations.kind(@payload['template']),'bấm tấm A, sau đó tấm B')}. Mũi tên ↑/↓: chọn tấm bị che phía sau. Tab: bật / tắt X-ray. Esc để thoát."
      # Normal view: the board picked is the one whose face is seen under the cursor (X-ray
      # made every board see-through, so the board lit was often not the one aimed at).
      # Boards behind: ↑/↓, or Tab for X-ray.
    end
    def toggle_xray(view)
      options=view.model.rendering_options
      if @xray_on then restore_xray
      else @xray_before=options['ModelTransparency'] ? true : false;options['ModelTransparency']=!@xray_before;@xray_on=true
      end
      view.invalidate
    end
    def restore_xray
      return unless @xray_on
      Sketchup.active_model.rendering_options['ModelTransparency']=@xray_before;@xray_before=nil;@xray_on=false
    end
    def deactivate(view);restore_xray;view.invalidate;end
    def onCancel(reason,view)
      @first=nil;@hover=nil;view.invalidate
      Sketchup.active_model.select_tool(nil)
    end
    # Every board under the cursor, nearest first, each with the face that was hit.
    def picked_panels(view,x,y)
      helper=view.pick_helper;helper.do_pick(x,y);found={};prefix=Sketchup.active_model.active_path || []
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        instances=picked.take_while { |e| HPLink3.instance?(e) };leaf=picked[instances.length]
        path=prefix+instances
        next if path.any? { |e| e.get_attribute(HPLink3::DICT,'generated',false) }
        path.length.downto(prefix.length+1) do |length|
          panel=(HPLink3.read_panel(path.first(length)) rescue nil);next unless panel
          key=panel[:path];found[key] ||= panel.merge(hit_face:length==path.length && leaf.is_a?(Sketchup::Face) ? leaf : nil)
          break
        end
      end
      eye=HPLink3.mm_point(view.camera.eye)
      found.values.sort_by { |p| Core.length(Core.sub(p[:center],eye)) }
    end
    # Edge to band from the cursor: the side face itself, or on the large face the edge the
    # cursor is near (about 20 px on screen, at most a quarter of the board). Elsewhere: all edges.
    def edge_of(panel,point=@point,near_mm=@near_mm || 60.0)
      face=panel[:hit_face]
      if face && panel[:faces]
        group=HPLink3.edge_face_groups(panel).find { |g| g[:faces].include?(face) }
        return group[:key] if group
      end
      return nil unless point
      major=panel[:axes].each_index.reject { |i| i==panel[:ti] }
      near=major.map do |i|
        d=Core.dot(Core.sub(point,panel[:center]),panel[:axes][i])
        [panel[:sizes][i]/2-d.abs,"#{i}:#{d>0 ? 1 : -1}"]
      end.min_by(&:first)
      limit=[near_mm,0.25*major.map { |i| panel[:sizes][i] }.min].min
      near && near[0]<=limit ? near[1] : nil
    end
    def onMouseMove(flags,x,y,view)
      list=picked_panels(view,x,y)
      @pick=0 if list.map { |p| p[:path] }.sort!=@candidates.map { |p| p[:path] }.sort # same boards: keep the ↑/↓ choice
      @candidates=list;@hover=list[@pick % [list.length,1].max]
      point=Sketchup::InputPoint.new;point.pick(view,x,y)
      @point=point.valid? ? HPLink3.mm_point(point.position) : nil
      if point.valid?
        @near_mm=view.pixels_to_model(20,point.position).to_f*25.4 if banding?
        # The board whose face is really under the cursor (front-most) comes first, not the
        # board with the nearest centre; ↑/↓ then walk to the boards behind it.
        seen=point.face && list.index { |p| (p[:faces] || []).include?(point.face) }
        if seen && seen>0
          list=[list[seen].merge(hit_face:point.face)]+list.reject.with_index { |_,i| i==seen }
          @candidates=list
        elsif seen
          list[0]=list[0].merge(hit_face:point.face);@candidates=list
        end
        @hover=list[@pick % [list.length,1].max]
      end
      # "Dán tất cả các cạnh": a click anywhere on the board bands every edge.
      @edge=banding? && @hover && !glue_all? ? edge_of(@hover) : nil
      name=@hover ? @hover[:name].to_s : ''
      more=@candidates.length>1 ? " (#{(@pick % @candidates.length)+1}/#{@candidates.length}, ↑/↓ đổi tấm)" : ''
      what=banding? ? (@edge ? ' · dán cạnh này' : glue_all? ? ' · dán tất cả các cạnh' : ' · dán các cạnh') : ''
      view.tooltip=@hover ? "HP LINK — #{name.empty? ? 'Tấm gỗ' : name}#{what}#{more}" : 'Bấm vào tấm Group/Component'
      view.invalidate
    rescue StandardError => e
      @hover=nil;Sketchup.status_text='HP LINK: '+e.message
    end
    def onKeyDown(key,repeat,flags,view)
      if key==9 # Tab
        toggle_xray(view);return true
      end
      return false unless @candidates.length>1 && [VK_UP,VK_DOWN,VK_LEFT,VK_RIGHT].include?(key)
      @pick+=[VK_DOWN,VK_RIGHT].include?(key) ? 1 : -1
      @hover=@candidates[@pick % @candidates.length];@edge=banding? && !glue_all? ? edge_of(@hover) : nil
      view.tooltip="HP LINK — #{@hover[:name]} (#{(@pick % @candidates.length)+1}/#{@candidates.length})";view.invalidate
      true
    end
    def onLButtonDown(flags,x,y,view)
      return unless @hover
      if banding?
        payload=@payload.merge('a_path'=>@hover[:path],'b_path'=>@hover[:path])
        payload['edges']=[@edge] if @edge
        HPLink3.manual_execute(payload,false)
        @hover=nil;view.invalidate;return
      end
      if @first.nil?
        @first=@hover;@anchor=@point;@first_normal=seen_face(view,@hover)
        Sketchup.status_text='HP LINK: đã chọn A. Bấm tấm B để tạo liên kết (↑/↓ chọn tấm bị che); Esc để thoát.'
      else
        raise ArgumentError, 'Chọn tấm B khác tấm A.' if @hover[:path]==@first[:path]
        payload=@payload.merge('a_path'=>@first[:path],'b_path'=>@hover[:path])
        payload['anchor_world']=@anchor if @anchor && (@payload['placement']||{})['mode']=='single'
        payload['pick_normals']={JSON.generate(@first[:path])=>@first_normal,JSON.generate(@hover[:path])=>seen_face(view,@hover)}.compact
        HPLink3.manual_execute(payload,false)
        @first=nil;@hover=nil
        Sketchup.status_text='HP LINK: đã tạo liên kết. Bấm tấm A tiếp theo hoặc Esc để thoát.'
      end
      view.invalidate
    rescue StandardError => e
      HPLink3.result('Không tạo được liên kết: '+e.message)
      Sketchup.status_text='HP LINK: '+e.message
    end
    # Outward normal of the large face of a board that was clicked: the face turned to the
    # eye (also through X-ray), or the face really hit when the board is seen edge-on.
    def seen_face(view,panel)
      eye=HPLink3.mm_point(view.camera.eye);at=@point || panel[:center]
      look=Core.sub(eye,at);n=panel[:normal]
      if Core.length(look)>1.0e-6 && Core.dot(Core.unit(look),n).abs>0.2
        return Core.mul(n,Core.dot(look,n)>0 ? 1 : -1)
      end
      face=panel[:hit_face];return nil unless face
      normal=Core.unit(face.normal.transform(panel[:world]).to_a)
      Core.dot(normal,n).abs>0.99 ? Core.mul(n,Core.dot(normal,n)>0 ? 1 : -1) : nil
    rescue StandardError
      nil
    end
    def corners(panel)
      Array.new(8) do |mask|
        p=panel[:center].dup
        3.times { |i| p=Core.add(p,Core.mul(panel[:axes][i],((mask>>i)&1)==1 ? panel[:sizes][i]/2 : -panel[:sizes][i]/2)) }
        HPLink3.su_point(p)
      end
    end
    def draw_panel(view,panel,color)
      c=corners(panel);lines=[]
      8.times { |i| 3.times { |axis| j=i^(1<<axis);lines.concat([c[i],c[j]]) if j>i } }
      view.drawing_color=color;view.line_width=3;view.draw(GL_LINES,lines)
    end
    def draw_edge(view,panel,edge)
      group=panel[:faces] && HPLink3.edge_face_groups(panel).find { |g| g[:key]==edge }
      if group
        view.drawing_color=Sketchup::Color.new(6,182,212);view.line_width=6;view.draw(GL_LINES,HPLink3.band_segments(panel,group))
        return
      end
      axis,sign=edge.split(':').map(&:to_i);c=corners(panel)
      side=(0..7).select { |m| ((m>>axis)&1)==(sign>0 ? 1 : 0) }
      lines=[];side.combination(2).each { |a,b| lines.concat([c[a],c[b]]) if (a^b).to_s(2).count('1')==1 }
      view.drawing_color=Sketchup::Color.new(6,182,212);view.line_width=6;view.draw(GL_LINES,lines)
    end
    def draw(view)
      draw_panel(view,@first,Sketchup::Color.new(23,167,119)) if @first
      draw_panel(view,@hover,Sketchup::Color.new(36,99,235)) if @hover && (!@first || @hover[:path]!=@first[:path])
      draw_edge(view,@hover,@edge) if @hover && @edge
    end
  end

end
module HPLink3
  class << self
    # PickHelper paths start at the active edit context; make them start at the model root.
    def full_pick_path(model,picked)
      prefix=model.active_path || []
      return picked if prefix.empty? || picked.empty? || picked.first.parent==model
      prefix+picked
    end
    def world_of(path)
      path.inject(Geom::Transformation.new) { |t,node| t*node.transformation }
    end
    def contour_segments(path)
      world=world_of(path)
      entities(path.last).grep(Sketchup::Edge).flat_map { |edge| [edge.start.position.transform(world),edge.end.position.transform(world)] }
    end
    def output_feature(group)
      JSON.parse(group.get_attribute(DICT,'feature','{}'))
    rescue JSON::ParserError
      {}
    end
    # Finds the HP LINK contour under the cursor at any nesting depth. A click on the
    # contour edge wins; otherwise the nearest contour inside the panel that was hit.
    def station_hit(view,x,y)
      path=station_path(view,x,y);path && station_info(view.model,path)
    end
    def station_path(view,x,y,reach_mm=15)
      model=view.model;helper=view.pick_helper;helper.do_pick(x,y);owners=[]
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        instances=full_pick_path(model,picked).take_while { |e| instance?(e) }
        index=instances.index { |e| e.get_attribute(DICT,'generated',false) }
        return instances.first(index+1) if index
        owners << instances unless instances.empty?
      end
      point=Sketchup::InputPoint.new;point.pick(view,x,y);return nil unless point.valid?
      position=point.position;best=nil
      owners.uniq.each do |instances|
        instances.length.downto(1) do |length|
          owner=instances.first(length)
          groups=entities(owner.last).select { |e| instance?(e) && e.get_attribute(DICT,'generated',false) }
          next if groups.empty?
          world=world_of(owner)
          groups.each do |group|
            box=Geom::BoundingBox.new
            8.times { |k| box.add(group.bounds.corner(k).transform(world)) }
            reach=[box.diagonal.to_f/2,10/25.4].max+reach_mm/25.4
            distance=box.center.distance(position).to_f
            best=[owner+[group],distance] if distance<=reach && (!best || distance<best[1])
          end
          break
        end
      end
      best && best[0]
    end
    # A banded side face under the cursor (edge banding has no outline group of its own).
    def band_face_hit(view,x,y)
      model=view.model;helper=view.pick_helper;helper.do_pick(x,y)
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        face=picked.last;next unless face.is_a?(Sketchup::Face) && (id=face.get_attribute(DICT,'band_relation'))
        instances=full_pick_path(model,picked).take_while { |e| instance?(e) }
        record=records_view(model).find { |r| r['id']==id };panel=(read_panel(instances) rescue nil);next unless record && panel && record['a']==panel[:path]
        group=edge_face_groups(panel).find { |g| g[:faces].include?(face) };next unless group
        return {band:id,station:"edge:#{group[:key]}",segments:band_segments(panel,group),partners:[],label:"Dán cạnh #{(record['template'] || {})['name']} · cạnh này"}
      end
      nil
    end
    # Outline of the side faces of one edge (a curved edge shows every face of its run).
    def band_segments(panel,group)
      group[:faces].flat_map do |face|
        points=face.outer_loop.vertices.map { |v| v.position.transform(panel[:world]) }
        points.each_with_index.flat_map { |p,k| [p,points[(k+1)%points.length]] }
      end
    end
    def station_info(model,path)
      group=path.last;feature=output_feature(group);id=group.get_attribute(DICT,'relation_id')
      record=records_view(model).find { |r| r['id']==id };partners=[]
      if record && feature['station']
        output_groups(model,record).each do |other|
          next if other==group || output_feature(other)['station']!=feature['station']
          ref=record['outputs'].find { |r| r['path'].last==other.persistent_id }
          partners.concat(contour_segments(resolve(model,ref['path']))) rescue nil
        end
      end
      name=feature['name'] || group.name.to_s.sub(/\AHP LINK — /,'')
      label=[record ? (record['template'] || {})['name'] : 'Bản sao chưa gắn quan hệ',name,feature['station']].compact.join(' · ')
      {path:path,label:label,segments:contour_segments(path),partners:partners}
    end
  end
  module HighlightDrawing
    def extents_for(points)
      box=Geom::BoundingBox.new;points.each { |p| box.add(p) };box
    end
    def getExtents
      points=highlight_points
      points.empty? ? Sketchup.active_model.bounds : extents_for(points)
    end
    def resume(view);view.invalidate;end
    def deactivate(view);view.invalidate;end
    def onCancel(reason,view)
      Sketchup.active_model.select_tool(nil)
    end
  end
  # Click a cam/pin/dowel/groove contour to delete that position (and its pair on the
  # mating panel). Works inside nested groups/components without opening them.
  class DeleteStationTool
    include HighlightDrawing
    def initialize;@hit=nil;end
    def activate
      Sketchup.status_text='HP LINK: bấm vào điểm liên kết cần xóa (có thể ở trong group lồng nhau). Esc để thoát.'
    end
    def highlight_points;@hit ? @hit[:segments]+@hit[:partners] : [];end
    # HP LINK position under the cursor, else a joint of another plugin (OneClick …).
    def target(view,x,y)
      foreign=HPLink3.foreign_direct(view,x,y)
      return HPLink3.foreign_info(view.model,foreign) if foreign
      path=HPLink3.station_path(view,x,y);key=path && path.map(&:persistent_id)
      hit=key ? (@cache && @cache[0]==key ? @cache[1] : HPLink3.station_info(view.model,path)) : HPLink3.band_face_hit(view,x,y)
      @cache=[key,hit] if key
      hit || ((near=HPLink3.foreign_near(view,x,y)) && HPLink3.foreign_info(view.model,near))
    end
    def onMouseMove(flags,x,y,view)
      @hit=target(view,x,y)
      view.tooltip=@hit ? 'Xóa: '+@hit[:label] : 'Di chuột tới cam / chốt / mộng / rãnh (HP LINK hoặc plugin khác)'
      view.invalidate
    rescue StandardError => e
      @hit=nil;Sketchup.status_text='HP LINK: '+e.message
    end
    def onLButtonDown(flags,x,y,view)
      hit=target(view,x,y)
      return UI.beep unless hit
      if hit[:foreign] then HPLink3.delete_foreign(view.model,hit[:foreign])
      elsif hit[:band] then HPLink3.delete_relation({'id'=>hit[:band],'station'=>hit[:station]})
      else HPLink3.delete_station_path(view.model,hit[:path]) end
      @hit=nil;@cache=nil;view.invalidate
      Sketchup.status_text='HP LINK: đã xóa vị trí. Bấm vị trí khác hoặc Esc để thoát. Ctrl+Z để hoàn tác.'
    rescue StandardError => e
      HPLink3.result('Không xóa được: '+e.message);Sketchup.status_text='HP LINK: '+e.message
    end
    def draw(view)
      return unless @hit
      view.line_width=5;view.drawing_color=Sketchup::Color.new(220,38,38)
      view.draw(GL_LINES,@hit[:segments]) unless @hit[:segments].empty?
      view.line_width=3;view.drawing_color=Sketchup::Color.new(245,158,11)
      view.draw(GL_LINES,@hit[:partners]) unless @hit[:partners].empty?
    end
  end
  # Click a cabinet (or hold Ctrl for the single panel under the cursor) to delete all
  # HP LINK relations and contours inside it.
  class RemoveObjectTool
    include HighlightDrawing
    def initialize;@target=nil;@deep=false;end
    def activate
      Sketchup.status_text='HP LINK: bấm vào cụm/tấm để xóa tất cả liên kết bên trong. Giữ Ctrl để chỉ chọn tấm dưới chuột. Esc để thoát.'
    end
    def highlight_points
      return [] unless @target
      world=HPLink3.world_of(@target[0...-1]);box=@target.last.bounds
      Array.new(8) { |i| box.corner(i).transform(world) }
    end
    def target_at(view,x,y,deep)
      helper=view.pick_helper;helper.do_pick(x,y);picked=helper.path_at(0);return nil unless picked
      model=view.model;prefix=model.active_path || []
      instances=HPLink3.full_pick_path(model,picked).take_while { |e| HPLink3.instance?(e) && !e.get_attribute(HPLink3::DICT,'generated',false) }
      return nil if instances.length<=prefix.length
      return instances.first(prefix.length+1) unless deep
      instances.length.downto(prefix.length+1) do |length|
        begin
          HPLink3.read_panel(instances.first(length));return instances.first(length)
        rescue ArgumentError
          next
        end
      end
      instances.first(prefix.length+1)
    end
    def onMouseMove(flags,x,y,view)
      @deep=(flags & COPY_MODIFIER_MASK)!=0
      @target=target_at(view,x,y,@deep)
      view.tooltip=@target ? 'Xóa tất cả liên kết trong: '+HPLink3.display_name(@target.last) : ''
      view.invalidate
    end
    def onLButtonDown(flags,x,y,view)
      target=target_at(view,x,y,(flags & COPY_MODIFIER_MASK)!=0);return UI.beep unless target
      HPLink3.confirm_remove(view.model,[target.map(&:persistent_id)],HPLink3.display_name(target.last))
      @target=nil;view.invalidate
    rescue StandardError => e
      HPLink3.result('Không xóa được: '+e.message);Sketchup.status_text='HP LINK: '+e.message
    end
    def draw(view)
      corners=highlight_points;return if corners.empty?
      lines=[];8.times { |i| 3.times { |axis| j=i^(1<<axis);lines.concat([corners[i],corners[j]]) if j>i } }
      view.line_width=3;view.drawing_color=Sketchup::Color.new(220,38,38);view.draw(GL_LINES,lines)
    end
  end
  class << self
    def display_name(entity)
      name=entity.name.to_s;name=entity.definition.name.to_s if name.empty?;name.empty? ? 'đối tượng' : name
    end
    # Joints of other plugins (OneClick …) in the object are offered too.
    def confirm_remove(model,paths,label)
      relations,contours=removal_summary(model,paths)
      foreign=foreign_in(model,paths.filter_map { |ids| resolve(model,ids) rescue nil })
      own=relations>0 || contours>0
      raise ArgumentError, "#{label}: không có liên kết nào." if !own && foreign.empty?
      if foreign.empty?
        answer=UI.messagebox("Xóa tất cả liên kết HP LINK trong \"#{label}\"?\n#{relations} quan hệ · #{contours} biên dạng.\nCó thể hoàn tác bằng Ctrl+Z.",MB_YESNO)
        return remove_in_paths(model,paths) if answer==IDYES
        return
      end
      text="Trong \"#{label}\": #{relations} quan hệ HP LINK (#{contours} biên dạng) và #{foreign.length} chi tiết liên kết của plugin khác (OneClick …).\n\n"
      if own
        answer=UI.messagebox(text+"Có: xóa tất cả, kể cả của plugin khác.\nKhông: chỉ xóa liên kết HP LINK.\nCó thể hoàn tác bằng Ctrl+Z.",MB_YESNOCANCEL)
        return if answer==IDCANCEL
        delete_foreign(model,foreign) if answer==IDYES
        remove_in_paths(model,paths)
      else
        answer=UI.messagebox(text+"Xóa các liên kết của plugin khác?\nCó thể hoàn tác bằng Ctrl+Z.",MB_YESNO)
        return unless answer==IDYES
        count=delete_foreign(model,foreign);result("Đã xóa #{count} chi tiết liên kết của plugin khác trong \"#{label}\".")
      end
    end
    # Toolbar entry: act on the selection when there is one, otherwise pick on the model.
    def remove_command
      model=Sketchup.active_model;prefix=(model.active_path || []).map(&:persistent_id)
      selected=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) }
      if selected.empty?
        model.select_tool(RemoveObjectTool.new)
        return result('Bấm vào cụm/tấm cần xóa liên kết. Giữ Ctrl để chọn đúng tấm dưới chuột.')
      end
      label=selected.length==1 ? display_name(selected.first) : "#{selected.length} đối tượng đang chọn"
      confirm_remove(model,selected.map { |e| prefix+[e.persistent_id] },label)
    end
    def delete_station_command
      Sketchup.active_model.select_tool(DeleteStationTool.new)
      result('Bấm vào điểm liên kết cần xóa trên model. Esc để thoát.')
    end
  end
end
module HPLink3
  # Flip tool. Point at a cam: that cam position changes face (Ctrl: every cam of that
  # joint). Point at the face of a board: every cam drilled in that board moves to the face
  # you point at. Dogbones, grooves and hinges keep their face. Choices survive updates.
  class FlipFaceTool
    include HighlightDrawing
    def initialize(whole=false);@hit=nil;@key=nil;@base=whole;end
    def activate
      Sketchup.status_text='HP LINK: trỏ vào 1 cam để đảo cam đó (Ctrl: cả liên kết) · trỏ vào mặt tấm để đưa mọi cam của tấm về mặt đó · trỏ vào bản lề hoặc cánh để đổi bản lề sang bên kia. Esc để thoát.'
    end
    def highlight_points;@hit ? @hit[:segments] : [];end
    def mode(flags);(flags & COPY_MODIFIER_MASK)!=0 ? !@base : @base;end
    def target(view,x,y,flags)
      # A cam of another plugin (OneClick …) under the cursor: it changes face with its bolt
      # hole and side bore (Ctrl: every cam of that joint).
      foreign=HPLink3.foreign_direct(view,x,y)
      return HPLink3.foreign_info(view.model,foreign,mode(flags)).merge(flip:true) if foreign
      path=HPLink3.station_path(view,x,y,8)
      if path && %w[hinge hinge_pilot].include?(HPLink3.output_feature(path.last)['layer_role'])
        return HPLink3.hinge_swap_info(view.model,path.last.get_attribute(HPLink3::DICT,'relation_id'))
      end
      if path && HPLink3.output_feature(path.last)['station']
        info=HPLink3.flip_info(view.model,path,mode(flags))
        return info unless info && info[:error] && !info[:stations]
      end
      # A hinged door under the cursor: swap its hinge (a door has no cam to flip, and asking
      # for cams first answered "no cam" and never reached the swap).
      HPLink3.door_swap_info(view,x,y) || HPLink3.flip_panel_info(view,x,y)
    end
    def onMouseMove(flags,x,y,view)
      @hit=target(view,x,y,flags)
      view.tooltip=@hit ? (@hit[:error] || 'Đảo mặt: '+@hit[:label]) : 'Trỏ vào cam hoặc mặt tấm có cam'
      view.invalidate
    rescue StandardError => e
      @hit=nil;Sketchup.status_text='HP LINK: '+e.message
    end
    def onLButtonDown(flags,x,y,view)
      hit=target(view,x,y,flags);return UI.beep unless hit
      raise ArgumentError, hit[:error] if hit[:error]
      if hit[:swap] then HPLink3.swap_hinge(*hit[:swap])
      else
        # Other plugins' cams first: that step may give a copied board its own definition,
        # which HP LINK's records follow.
        HPLink3.flip_foreign(view.model,hit[:foreign]) unless (hit[:foreign] || []).empty?
        HPLink3.flip_relations(hit[:changes]) unless (hit[:changes] || {}).empty?
      end
      @hit=nil;view.invalidate
      Sketchup.status_text='HP LINK: đã đảo mặt. Tiếp tục hoặc Esc để thoát. Ctrl+Z để hoàn tác.'
    rescue StandardError => e
      HPLink3.result('Không đảo được mặt: '+e.message);Sketchup.status_text='HP LINK: '+e.message
    end
    def draw(view)
      return unless @hit && !@hit[:segments].to_a.empty?
      view.line_width=4;view.drawing_color=Sketchup::Color.new(124,58,237);view.draw(GL_LINES,@hit[:segments])
    end
  end
  class << self
    def relation_contours(model,record)
      record.fetch('outputs',[]).filter_map do |ref|
        g=(resolve(model,ref['path']).last rescue nil);g && [ref,output_feature(g)]
      end
    end
    # Hovered cam contour: its own position, or every cam position of the joint.
    def flip_info(model,path,whole=false)
      group=path.last;id=group.get_attribute(DICT,'relation_id');record=records_view(model).find { |r| r['id']==id }
      return nil unless record
      contours=relation_contours(model,record);cams=Operations.cam_stations(contours.map(&:last))
      label=(record['template'] || {})['name'].to_s
      return {error:'Chỉ đảo mặt được liên kết cam (mộng, rãnh, bản lề giữ nguyên).',segments:[],label:label} if cams.empty?
      station=output_feature(group)['station']
      stations=whole ? cams : [station] & cams
      return {error:'Vị trí này không có cam.',segments:[],label:label} if stations.empty?
      segments=contours.select { |_,f| stations.include?(f['station']) }.flat_map { |ref,_| (contour_segments(resolve(model,ref['path'])) rescue []) }
      {changes:{id=>stations},stations:stations,segments:segments,label:"#{label} · #{whole ? "cả liên kết (#{stations.length} cam)" : '1 cam'}"}
    end
    # Board face under the cursor: the cams on that face (joints where this board carries
    # the cam) move to the opposite face. Cams already on the opposite face stay.
    def flip_panel_info(view,x,y)
      model=view.model;helper=view.pick_helper;helper.do_pick(x,y)
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        instances=full_pick_path(model,picked).take_while { |e| instance?(e) };face=picked.last
        next unless face.is_a?(Sketchup::Face) && !instances.any? { |e| e.get_attribute(DICT,'generated',false) }
        panel=(read_panel(instances) rescue nil);next unless panel
        normal=Core.unit(face.normal.transform(panel[:world]).to_a)
        side=Core.dot(normal,panel[:normal]);next unless side.abs>0.99
        side=side>0 ? 1 : -1
        # The cams on the pointed face go to the opposite face.
        changes,segments,count=hover_memo([:flip_panel,panel[:path],-side]) { flip_panel_changes(model,panel,-side) }
        # Cams of other plugins on that face go too.
        foreign=foreign_face_cams(model,panel,side)
        name=panel[:name].to_s
        if changes.empty? && foreign.empty?
          return {error:"#{name}: mặt này không có cam — trỏ vào mặt có cam để chuyển sang mặt đối diện.",segments:[],label:name} if cam_board?(model,panel) || foreign_face_cams(model,panel,-side).any?
          next
        end
        count+=foreign.map { |p| foreign_key(p) }.uniq.length
        return {changes:changes,foreign:foreign,segments:segments+foreign.flat_map { |p| foreign_segments(p) },label:"#{name} · chuyển #{count} cam sang mặt đối diện"}
      end
      nil
    end
    # Cams of the joints where this board carries the cam, not yet on the pointed face.
    def flip_panel_changes(model,panel,side)
      changes={};segments=[];count=0
      records_view(model).each do |record|
        next unless record['a']==panel[:path] && record.fetch('operation',Operations.kind(record['template']))=='connector'
        contours=relation_contours(model,record)
        contours.each do |ref,f|
          next unless f['name']=='CAM mặt' && f['normal'] && f['station']
          current=Core.dot(Core.mul(f['normal'],-1),panel[:normal])>0 ? 1 : -1
          next if current==side
          (changes[record['id']] ||= []) << f['station'];count+=1
        end
        segments.concat(contours.select { |_,f| (changes[record['id']] || []).include?(f['station']) }.flat_map { |ref,_| (contour_segments(resolve(model,ref['path'])) rescue []) })
      end
      changes.each_value(&:uniq!)
      [changes,segments,count]
    end
    def cam_board?(model,panel)
      records_view(model).any? { |r| r['a']==panel[:path] && r.fetch('operation',Operations.kind(r['template']))=='connector' }
    end
    # Re-plans and redraws the given records in one undo step. block(record) edits the record
    # in place; any ArgumentError restores every record and nothing is drawn.
    def change_relations(title,ids,message)
      model=Sketchup.active_model;data=records(model);planned=[];backups=[]
      ids.each do |id|
        record=data.find { |r| r['id']==id };raise ArgumentError, 'Liên kết không còn tồn tại.' unless record
        backups << [record,JSON.parse(JSON.generate(record))]
        yield record
        planned << [record,plan(model,record)]
      end
    rescue ArgumentError
      backups.each { |record,copy| record.replace(copy) };raise
    else
      @busy=true;started=false
      begin
        model.start_operation(title,true);started=true
        before_anchor=anchor_snapshot(data)
        roles=JSON.parse(model.get_attribute(DICT,'roles','{}'));isolate_sources!(model,data,planned.map(&:first),[roles])
        planned.each do |record,prepared|
          render_output(model,record,prepared[:features]);record['signature']=prepared[:signature]
          record['status']=prepared[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=prepared[:suppressed]
        end
        (capture_changed_anchors!(model,data,before_anchor,planned.map { |r,_| r['id'] }) rescue nil)
        save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles));model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false;relation_status;result(message)
    end
    # The support on the other edge of the door (same rule as the rule set) for a hinge relation.
    def hinge_swap_info(model,id)
      hover_memo([:swap,id]) { hinge_swap_info!(model,id) }
    end
    def hinge_swap_info!(model,id)
      record=records_view(model).find { |r| r['id']==id };return nil unless record && hinge_record?(record)
      door=read_panel(resolve(model,record['a']));current=(read_panel(resolve(model,record['b'])) rescue nil)
      now=current && Operations.hinge_contact(door,current)
      # The side the hinge is really on (a side remembered from an earlier swap may be stale:
      # versions before 3.23 put the hinge back and kept the old choice — door [1724]).
      side=(now && now[:side]) || record['hinge_side'] || 1
      # The cabinet first, then the groups around it up to the whole model: the board on the
      # other edge may belong to the room (a wall panel) rather than to the cabinet.
      context={};found=[];near=nil
      (0...record['a'].length).to_a.reverse.map { |n| record['a'].first(n) }.each do |scope| # nearest group out to the model
        Operations.loose_hinges do
          found=scope_scan(model,scope,context)[:panels].filter_map do |item|
            support=item[:panel]
            next if support[:path]==door[:path] || support[:path]==record['b'] || support[:normal][2].abs>0.1
            c=Operations.hinge_contact(door,support);c && c[:side]!=side && [support,c]
          end
        end
        break unless found.empty?
        near ||= nearest_other_edge(door,scope_scan(model,scope,context)[:panels].map { |i| i[:panel] },side,record['b'])
      end
      segments=relation_contours(model,record).flat_map { |ref,_| (contour_segments(resolve(model,ref['path'])) rescue []) }
      name=door[:name].to_s
      if found.empty?
        why=near ? " Tấm đứng gần nhất bên đó: #{near[0][:name].to_s.empty? ? 'không tên' : near[0][:name]}, cách mép cánh #{format('%.1f',near[1])} mm ngang, #{format('%.1f',near[2])} mm sâu (bản lề cần ≤ #{Operations::OVERLAY_GAP.round} mm)." : ' Không có tấm đứng nào ở bên đó.'
        return {error:"#{name}: bên kia của cánh không có hồi / chia đứng để bắt bản lề.#{why}",segments:segments,label:name}
      end
      support,c=found.min_by { |_,cc| Workflow.hinge_rank(cc,-side) }
      {swap:[record['id'],support[:path],c[:type],c[:side]],segments:segments,
       label:"#{name}: đổi bản lề sang #{support[:name].to_s.empty? ? 'bên kia' : support[:name]} (#{c[:type]})"}
    rescue ArgumentError
      nil
    end
    # The standing board nearest to the door's other edge: [panel, gap in width, gap in depth].
    def nearest_other_edge(door,panels,side,current)
      axis=Workflow.door_width_axis(door);nd=door[:normal];dr=Operations.range(door,axis);dd=Operations.range(door,nd)
      edge=side>0 ? dr[0] : dr[1]
      panels.filter_map do |p|
        next if p[:path]==door[:path] || p[:path]==current || p[:normal][2].abs>0.1 || Core.dot(p[:normal],nd).abs>0.1
        r=Operations.range(p,axis);d=Operations.range(p,nd)
        width=side>0 ? edge-r[1] : r[0]-edge;next if width< -p[:thickness]
        depth=[d[0]-dd[1],dd[0]-d[1],0].max
        [p,[width,0].max,depth]
      end.min_by { |_,w,d| w+d }
    end
    # Door under the cursor (no hinge contour hit): swap the side of its hinge relation.
    def door_swap_info(view,x,y)
      model=view.model;helper=view.pick_helper;helper.do_pick(x,y)
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        instances=full_pick_path(model,picked).take_while { |e| instance?(e) }
        next if instances.empty? || instances.any? { |e| e.get_attribute(DICT,'generated',false) }
        ids=instances.map(&:persistent_id)
        record=records_view(model).find { |r| hinge_record?(r) && r['a']==ids };next unless record
        return hinge_swap_info(model,record['id'])
      end
      nil
    end
    def swap_hinge(id,support_path,type,side)
      config=stored_config
      change_relations('HP LINK: đổi bên bản lề',[id],'Đã đổi bản lề sang bên kia của cánh.') do |record|
        record['b']=support_path;record['hinge_side']=side
        # Hung on a board outside the cabinet (a room panel): the rule set of the cabinet
        # cannot see it, so the hinge becomes a hand-made one it leaves alone.
        cab=record.dig('workflow','cabinet')
        record['workflow']=(record['workflow'] || {}).merge('mode'=>'manual') if cab && support_path.first(cab.length)!=cab
        current=(record['template'] || {})['name'].to_s.strip.upcase
        unless current.end_with?(' '+type)
          wanted=hinge_templates(config).find { |t| t['name'].to_s.strip.upcase.end_with?(' '+type) }
          if wanted then record['template']=wanted;record['catalog']=Workflow.catalog_closure(wanted,config['templates']) end
        end
        record.delete('anchors');record.delete('station_moves')
      end
    end
    # changes: {relation id => [stations]} — each station switches face, all in one undo step.
    def flip_relations(changes)
      model=Sketchup.active_model;data=records(model);planned=[]
      changes.each do |id,stations|
        record=data.find { |r| r['id']==id };raise ArgumentError, 'Liên kết không còn tồn tại.' unless record
        backup=JSON.parse(JSON.generate(record))
        record['flipped_stations']=(record.fetch('flipped_stations',[])+stations)-(record.fetch('flipped_stations',[]) & stations)
        record['face_locked']=true
        begin
          planned << [record,plan(model,record)]
        rescue ArgumentError => e
          record.replace(backup);raise ArgumentError, "Mặt bên kia không đặt được cam: #{e.message}"
        end
      end
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: đảo mặt cam',true);started=true
        roles=JSON.parse(model.get_attribute(DICT,'roles','{}'));isolate_sources!(model,data,planned.map(&:first),[roles])
        planned.each do |record,prepared|
          render_output(model,record,prepared[:features]);record['signature']=prepared[:signature]
          record['status']=prepared[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=prepared[:suppressed]
        end
        save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles));model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false;relation_status
      result("Đã đảo mặt #{changes.values.sum(&:length)} cam.")
    end
    def flip_relation(id,stations);flip_relations({id=>stations});end
    def flip_face_command(whole=false)
      Sketchup.active_model.select_tool(FlipFaceTool.new(whole))
      result(whole ? 'Bấm vào cam để đảo mặt cả liên kết (giữ Ctrl: một vị trí). Esc để thoát.' : 'Bấm vào cam để đảo mặt một vị trí (giữ Ctrl: cả liên kết). Esc để thoát.')
    end
  end
end
