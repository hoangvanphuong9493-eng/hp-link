# encoding: UTF-8
module HPLink3
  # Di chuyển liên kết: click a joint position, click on the side to move it to, type the
  # distance (or type it straight in the Measurements box). Ctrl: every position of the joint.
  # Moves run along the joint (cam / dogbone row, hinge height) and are kept by Cập nhật.
  class MoveStationTool
    include HighlightDrawing
    def initialize;@hit=nil;@pick=nil;@distance=0.0;@end=nil;end
    def activate
      @pick=nil;@hit=nil
      Sketchup.status_text='HP LINK: bấm vào vị trí liên kết cần di chuyển (giữ Ctrl: cả liên kết). Esc để thoát.'
      Sketchup.vcb_label='Khoảng cách (mm)';Sketchup.vcb_value=''
    end
    def highlight_points;(@pick || @hit || {})[:segments] || [];end
    def onCancel(reason,view)
      if @pick then @pick=nil;@end=nil;activate;view.invalidate
      else Sketchup.active_model.select_tool(nil) end
    end
    def onMouseMove(flags,x,y,view)
      if @pick
        point=Sketchup::InputPoint.new;point.pick(view,x,y);return unless point.valid?
        mm=HPLink3.mm_point(point.position);delta=Core.sub(mm,@pick[:origin])
        # A joint of another plugin with no mating board moves along the board side pointed to.
        @pick[:axis]=@pick[:axes].max_by { |a| Core.dot(delta,a).abs } if @pick[:axes] && !@pick[:axes].empty?
        @distance=Core.dot(delta,@pick[:axis])
        @end=Core.add(@pick[:origin],Core.mul(@pick[:axis],@distance))
        Sketchup.vcb_value=format('%g',@distance.abs.round)
        view.tooltip="#{@distance>=0 ? '→' : '←'} #{@distance.abs.round} mm · bấm để nhập kích thước"
      else
        @hit=target(view,x,y,(flags & COPY_MODIFIER_MASK)!=0)
        view.tooltip=@hit ? (@hit[:error] || 'Di chuyển: '+@hit[:label]) : 'Trỏ vào vị trí liên kết'
      end
      view.invalidate
    rescue StandardError => e
      @hit=nil;Sketchup.status_text='HP LINK: '+e.message
    end
    def onLButtonDown(flags,x,y,view)
      unless @pick
        hit=(target(view,x,y,(flags & COPY_MODIFIER_MASK)!=0) rescue nil)
        return UI.beep unless hit
        raise ArgumentError, hit[:error] if hit[:error]
        @pick=hit;@distance=0.0;@end=nil
        Sketchup.status_text='HP LINK: bấm về phía muốn dời liên kết rồi nhập khoảng cách, hoặc gõ số mm rồi Enter (số âm: ngược lại). Esc để chọn lại.'
        return view.invalidate
      end
      return UI.beep if @distance.abs<0.5
      answer=UI.inputbox(['Khoảng cách di chuyển (mm)'],[@distance.abs.round.to_s],'HP LINK — Di chuyển liên kết');return unless answer
      apply(Float(answer[0].to_s.tr(',','.'))*(@distance<0 ? -1 : 1),view)
    rescue StandardError => e
      HPLink3.result('Không di chuyển được: '+e.message);Sketchup.status_text='HP LINK: '+e.message
    end
    def onUserText(text,view)
      return UI.beep unless @pick
      value=Float(text.to_s.tr(',','.'))
      apply(@distance<0 ? -value : value,view)
    rescue StandardError => e
      HPLink3.result('Không di chuyển được: '+e.message)
    end
    # HP LINK position, else a joint of another plugin (OneClick …).
    def target(view,x,y,whole)
      foreign=HPLink3.foreign_direct(view,x,y)
      return HPLink3.foreign_move_info(view.model,foreign,whole) if foreign
      path=HPLink3.station_path(view,x,y,8)
      hit=path && HPLink3.move_info(view.model,path,whole)
      hit || ((near=HPLink3.foreign_near(view,x,y)) && HPLink3.foreign_move_info(view.model,near,whole))
    end
    def apply(value,view)
      if @pick[:foreign]
        HPLink3.move_foreign(view.model,@pick[:foreign],Core.mul(@pick[:axis],value))
        Sketchup.status_text="HP LINK 3: đã di chuyển #{format('%g',value.round(1))} mm. Ctrl+Z để hoàn tác."
      else
        HPLink3.move_stations(@pick[:id],@pick[:stations],value)
      end
      @pick=nil;@end=nil;@hit=nil;activate;view.invalidate
    end
    def draw(view)
      segments=highlight_points
      unless segments.empty?
        view.line_width=4;view.drawing_color=Sketchup::Color.new(234,88,12);view.draw(GL_LINES,segments)
      end
      return unless @pick && @end
      view.line_width=2;view.line_stipple='-';view.drawing_color=Sketchup::Color.new(234,88,12)
      view.draw(GL_LINES,[HPLink3.su_point(@pick[:origin]),HPLink3.su_point(@end)]);view.line_stipple=''
      view.draw_points([HPLink3.su_point(@end)],10,2,Sketchup::Color.new(234,88,12))
    end
  end
  class << self
    def move_info(model,path,whole=false)
      return nil unless path
      hover_memo([:move,path.map(&:persistent_id),whole]) { move_info!(model,path,whole) }
    end
    def move_info!(model,path,whole=false)
      group=path.last;id=group.get_attribute(DICT,'relation_id');record=records_view(model).find { |r| r['id']==id }
      return nil unless record
      feature=output_feature(group);station=feature['station'];label=(record['template'] || {})['name'].to_s
      return {error:'Vị trí này không di chuyển được.',segments:[],label:label} unless station
      key=[record['id'],record['signature']]
      @axis_cache=nil unless @axis_cache && @axis_cache[0]==key
      axis=(@axis_cache ||= [key,plan(model,record)[:move_axis]])[1]
      return {error:'Chỉ di chuyển được cam / chốt / mộng / bản lề (dán cạnh, rãnh chạy cả cạnh).',segments:[],label:label} unless axis
      contours=relation_contours(model,record)
      stations=whole ? contours.map { |_,f| f['station'] }.compact.uniq : [station]
      segments=contours.select { |_,f| stations.include?(f['station']) }.flat_map { |ref,_| (contour_segments(resolve(model,ref['path'])) rescue []) }
      # Where the joint is drawn now (the cabinet may have moved since the last render).
      origin=mm_point(world_of(path).origin)
      {id:id,stations:stations,axis:Core.unit(axis),origin:origin,segments:segments,
       label:"#{label} · #{whole ? "cả liên kết (#{stations.length} vị trí)" : '1 vị trí'}"}
    end
    def foreign_move_info(model,path,whole=false)
      info=foreign_info(model,path,whole);axes=foreign_axes(model,info[:foreign])
      return info.merge(error:'Không xác định được hướng di chuyển.') if axes.empty?
      info.merge(axis:axes.first,axes:axes.length>1 ? axes : nil,origin:mm_point(path.last.bounds.center.transform(world_of(path[0..-2]))))
    end
    def move_stations(id,stations,value)
      raise ArgumentError, 'Khoảng cách phải khác 0' if value.abs<0.01
      change_relations('HP LINK: di chuyển liên kết',[id],"Đã di chuyển #{stations.length} vị trí #{format('%g',value.round(1))} mm. Ctrl+Z để hoàn tác.") do |record|
        moves=(record['station_moves'] ||= {})
        stations.each { |s| moves[s]=(moves[s].to_f+value).round(3);moves.delete(s) if moves[s].abs<0.01 }
        record['face_locked']=true;record['user_moved']=true
      end
    end
    def move_station_command
      Sketchup.active_model.select_tool(MoveStationTool.new)
      result('Bấm vào vị trí liên kết, bấm về phía muốn dời rồi nhập khoảng cách (mm). Giữ Ctrl khi chọn: dời cả liên kết. Esc để thoát.')
    end
  end
end
