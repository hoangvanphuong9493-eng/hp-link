# encoding: UTF-8
# Joints made by other plugins (OneClick's cam / chốt / bản lề / rãnh groups, or any other
# plugin's machining group) for the Xóa, Đảo mặt cam and Di chuyển tools. Such a joint is a
# group or component sitting directly inside a board that HP LINK did not make (not an HP
# contour, not a label, not a board itself). The parts of one position are found by
# OneClick's minifixID (cam in board A, bolt hole in board B, side bore in A's edge); a
# group without it is a position on its own. Edits are plain SketchUp transforms / erases
# in one undo step; HP LINK stores nothing about them.
module HPLink3
  FOREIGN_CAMS=%w[oc_cam minifix cam].freeze
  class << self
    def foreign_id(e)
      id=e.get_attribute('fuji_dict','minifixID') || (e.definition.get_attribute('fuji_dict','minifixID') rescue nil)
      id.to_s.empty? ? nil : id.to_s
    end
    def foreign_type(e)
      (e.get_attribute('fuji_dict','type') || (e.definition.get_attribute('fuji_dict','type') rescue nil)).to_s
    end
    def foreign_cam?(e)
      FOREIGN_CAMS.include?(foreign_type(e)) || (foreign_type(e).empty? && e.name.to_s.match?(/\bcam\b/i))
    end
    def foreign_child?(e)
      return false unless instance?(e) && !e.get_attribute(DICT,'generated',false) && !label_node?(e)
      foreign_id(e) || !foreign_type(e).empty? || !read_panel_quiet(e)
    end
    def read_panel_quiet(e)
      entities(e).grep(Sketchup::Face).length>=MIN_BOARD_FACES && (read_panel([e]) rescue nil)
    end
    # [board path, fitting] when the path runs through a board into a foreign group.
    def foreign_split(instances)
      (instances.length-1).downto(1) do |n|
        next unless (read_panel(instances.first(n)) rescue nil)
        child=instances[n];return foreign_child?(child) ? instances.first(n+1) : nil
      end
      nil
    end
    # Foreign group really under the cursor.
    def foreign_direct(view,x,y)
      model=view.model;helper=view.pick_helper;helper.do_pick(x,y)
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        instances=full_pick_path(model,picked).take_while { |e| instance?(e) }
        next if instances.any? { |e| e.get_attribute(DICT,'generated',false) }
        path=foreign_split(instances);return path if path
      end
      nil
    end
    # The nearest foreign group of the board under the cursor (a small hole is hard to hit).
    def foreign_near(view,x,y,reach_mm=15)
      model=view.model;helper=view.pick_helper;helper.do_pick(x,y);best=nil
      point=Sketchup::InputPoint.new;point.pick(view,x,y);return nil unless point.valid?
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        instances=full_pick_path(model,picked).take_while { |e| instance?(e) }
        instances.length.downto(1) do |n|
          board=instances.first(n);next unless (read_panel(board) rescue nil)
          world=world_of(board)
          entities(board.last).each do |child|
            next unless foreign_child?(child)
            box=Geom::BoundingBox.new;8.times { |k| box.add(child.bounds.corner(k).transform(world)) }
            distance=box.center.distance(point.position).to_f
            best=[board+[child],distance] if distance<=[box.diagonal.to_f/2,10/25.4].max+reach_mm/25.4 && (!best || distance<best[1])
          end
          break
        end
      end
      best && best[0]
    end
    def foreign_at(view,x,y);foreign_direct(view,x,y) || foreign_near(view,x,y);end
    # Where to look for the other parts of a position: the cabinet around the board.
    # (path [] = the whole model).
    def foreign_scope(path)
      frame=path[0..-3].rindex { |e| fuji_frame?(e) }
      frame ? path.first(frame+1) : (path.length>=4 ? path[0..-4] : [])
    end
    def foreign_parts(model,path)
      id=foreign_id(path.last);return [path] unless id
      scope=foreign_scope(path);found=[];queue=[[scope,0]]
      until queue.empty?
        current,depth=queue.shift
        (current.empty? ? model.entities : entities(current.last)).each do |child|
          next unless instance?(child) && !child.get_attribute(DICT,'generated',false)
          if foreign_id(child)==id then found << current+[child]
          elsif depth<6 then queue << [current+[child],depth+1]
          end
        end
      end
      found.empty? ? [path] : found
    end
    def foreign_segments(path,depth=0)
      world=world_of(path)
      own=entities(path.last).grep(Sketchup::Edge).flat_map { |e| [e.start.position.transform(world),e.end.position.transform(world)] }
      own=[path.last.bounds.min,path.last.bounds.max].map { |p| p.transform(world_of(path[0..-2])) } if own.empty? && depth==0
      own+(depth<3 ? entities(path.last).select { |c| instance?(c) }.flat_map { |c| foreign_segments(path+[c],depth+1) } : [])
    end
    def foreign_name(e)
      type=foreign_type(e);name=e.name.to_s.empty? ? e.definition.name.to_s : e.name.to_s
      [type.empty? ? nil : type,name.empty? ? nil : name].compact.uniq.join(' · ').then { |s| s.empty? ? 'liên kết plugin khác' : s }
    end
    def foreign_boards(parts);parts.map { |p| p[0..-2].map(&:persistent_id) }.uniq.sort;end
    def foreign_key(p);foreign_id(p.last) || "pid:#{p.last.persistent_id}";end
    # Hover info for the delete / flip / move tools. whole: every position of that joint
    # (same kind between the same boards).
    def foreign_info(model,path,whole=false)
      parts=foreign_parts(model,path)
      if whole
        pair=foreign_boards(parts);kind=foreign_type(path.last)
        candidates=pair.flat_map do |ids|
          board=(resolve(model,ids) rescue nil);next [] unless board
          entities(board.last).select { |c| foreign_child?(c) && foreign_type(c)==kind }.map { |c| board+[c] }
        end
        parts=candidates.map { |c| foreign_parts(model,c) }.select { |list| foreign_boards(list)==pair }.flatten(1).uniq { |p| p.map(&:persistent_id) }
      end
      positions=parts.map { |p| foreign_key(p) }.uniq.length
      {foreign:parts,segments:parts.flat_map { |p| foreign_segments(p) },partners:[],
       label:"#{foreign_name(path.last)} (plugin khác) · #{whole ? "cả liên kết (#{positions} vị trí)" : '1 vị trí'}#{parts.length>1 && !whole ? " · #{parts.length} phần" : ''}"}
    end
    # One undo step. A board shared by copies (copied cabinet) gets its own definition first,
    # so only this cabinet changes; the block gets the parts as they are after that.
    def foreign_edit(model,title,parts)
      parts=parts.select { |p| p.all?(&:valid?) }
      raise ArgumentError, 'Tủ / tấm đang bị khóa.' if parts.any? { |p| p.any?(&:locked?) }
      @busy=true;started=false
      begin
        model.start_operation(title,true);started=true
        data=records(model);roles=JSON.parse(model.get_attribute(DICT,'roles','{}'))
        keys=parts.to_h { |p| [p.map(&:persistent_id).join('/'),true] }
        isolate_sources!(model,data,parts.map { |p| ids=p[0..-2].map(&:persistent_id);{'a'=>ids,'b'=>ids} },[roles,keys])
        yield keys.keys.filter_map { |k| (resolve(model,k.split('/').map(&:to_i)) rescue nil) }
        save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles))
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      parts.length
    end
    def delete_foreign(model,parts)
      foreign_edit(model,'HP LINK 3: xóa liên kết plugin khác',parts) { |live| live.each { |p| p.last.erase! if p.last.valid? } }
    end
    # The cam board of a position: the board holding the cam part (else the clicked one).
    def foreign_cam_board(parts)
      cam=parts.find { |p| foreign_cam?(p.last) } || parts.first
      cam[0..-2]
    end
    # Mirror every part across the cam board's middle plane: the cam goes to the other face,
    # the bolt hole in the other board and the side bore in the edge follow it.
    # A position that can change face: it has a cam part, or it comes from a plugin that
    # does not name its parts (then the user pointed at it as a cam).
    def foreign_flippable?(list);list.any? { |p| foreign_cam?(p.last) } || list.all? { |p| foreign_type(p.last).empty? };end
    def flip_foreign(model,parts)
      parts=parts.group_by { |p| foreign_key(p) }.values.select { |list| foreign_flippable?(list) }.flatten(1)
      raise ArgumentError, 'Chỉ đảo mặt được cam (bản lề, rãnh, mộng của plugin khác giữ nguyên).' if parts.empty?
      foreign_edit(model,'HP LINK 3: đảo mặt cam (plugin khác)',parts) do |live|
        live.group_by { |p| foreign_key(p) }.each_value do |list|
          board=read_panel(foreign_cam_board(list));n=board[:normal];d=Core.dot(board[:center],n)
          mirror=Geom::Transformation.new(reflection_matrix(n,d))
          list.each do |p|
            parent=world_of(p[0..-2])
            p.last.transformation=parent.inverse*mirror*parent*p.last.transformation
          end
        end
      end
    end
    # 4x4 reflection across the plane n·x = d (mm), as SketchUp's column-major array.
    def reflection_matrix(n,d)
      n=Core.unit(n);m=Array.new(4) { |i| Array.new(4) { |j| i==j ? 1.0 : 0.0 } }
      3.times { |i| 3.times { |j| m[i][j]-=2*n[i]*n[j] } }
      3.times { |i| m[i][3]=2*d*n[i]/25.4 }
      (0..3).flat_map { |j| (0..3).map { |i| m[i][j] } }
    end
    # Direction a position can move: along the joint (between the cam board and the other
    # board), else along the board's long or short side, whichever the user points to.
    def foreign_axes(model,parts)
      boards=parts.map { |p| p[0..-2] }.uniq { |b| b.map(&:persistent_id) }.filter_map { |b| read_panel(b) rescue nil }
      if boards.length>=2
        axis=Core.cross(boards[0][:normal],boards[1][:normal])
        return [Core.unit(axis)] if Core.length(axis)>1.0e-6
      end
      a=boards.first;return [] unless a
      a[:axes].each_index.reject { |i| i==a[:ti] }.map { |i| a[:axes][i] }
    end
    def move_foreign(model,parts,vector)
      raise ArgumentError, 'Khoảng cách phải khác 0' if Core.length(vector)<0.01
      foreign_edit(model,'HP LINK 3: di chuyển liên kết (plugin khác)',parts) do |live|
        live.each do |p|
          local=Geom::Vector3d.new(vector.map { |v| v/25.4 }).transform(world_of(p[0..-2]).inverse)
          p.last.transformation=Geom::Transformation.translation(local)*p.last.transformation
        end
      end
    end
    # Cams of other plugins on one face of a board (for "point at the face with cams").
    def foreign_face_cams(model,panel,side)
      path=resolve(model,panel[:path]);world=world_of(path);n=panel[:normal];mid=Core.dot(panel[:center],n)
      entities(path.last).select { |c| foreign_child?(c) && foreign_cam?(c) }.flat_map do |c|
        centre=mm_point(c.bounds.center.transform(world))
        (Core.dot(centre,n)-mid)*side>0.01 ? foreign_parts(model,path+[c]) : []
      end.uniq { |p| p.map(&:persistent_id) }
    end
    # Face marks (as Workflow.face_marks) of other plugins' fittings on a board, so hand-made
    # joints keep clear of them too. Fittings in the edge (side bores) are left out.
    def foreign_marks(model,panel)
      path=(resolve(model,panel[:path]) rescue nil);return [] unless path
      world=world_of(path);n=panel[:normal];mid=Core.dot(panel[:center],n)
      axes=panel[:axes].each_index.reject { |k| k==panel[:ti] }.map { |k| panel[:axes][k] }
      entities(path.last).select { |c| foreign_child?(c) }.filter_map do |c|
        corners=Array.new(8) { |k| mm_point(c.bounds.corner(k).transform(world)) }
        centre=corners.transpose.map { |v| v.sum/8.0 };offset=Core.dot(centre,n)-mid
        next if offset.abs<panel[:thickness]/4 # in the edge
        depth=corners.map { |q| (Core.dot(q,n)-mid).abs }.then { |v| panel[:thickness]/2-v.min }
        box=axes.map { |u| v=corners.map { |q| Core.dot(q,u) };[v.min,v.max] }
        [panel[:path],offset>0 ? 1 : -1,Core.sub(centre,Core.mul(n,offset)),[depth,0.1].max,box,panel[:thickness],nil]
      end
    end
    # A door already carrying another plugin's hinge cups (OneClick "BẢN LỀ C" …).
    def foreign_hinge?(board)
      return false unless board
      entities(board).any? { |c| foreign_child?(c) && (c.get_attribute('fuji_dict','hinge_type') || c.get_attribute('fuji_dict','automatic_hinge_mark')) }
    rescue StandardError
      false
    end
    # Every foreign joint inside the given roots (for Xóa tất cả liên kết trong đối tượng).
    def foreign_in(model,roots)
      found=[];queue=roots.map { |r| [r,0] }
      until queue.empty?
        path,depth=queue.shift;node=path.last
        next if node.get_attribute(DICT,'generated',false) || label_node?(node) || depth>20
        if (read_panel(path) rescue nil)
          entities(node).each { |c| found << path+[c] if foreign_child?(c) }
        else
          entities(node).each { |c| queue << [path+[c],depth+1] if instance?(c) }
        end
      end
      found
    end
  end
end
