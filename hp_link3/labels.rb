# encoding: UTF-8
# Board labels as OneClick puts them — written on the board face itself: group, part
# name, material and a grain-direction arrow — but light: every character is one
# component shared by the whole model (outline edges of Liberation Sans, SIL Open Font
# License, label_font.json), so a label is only a group of instances: no faces, no new
# edges per board. The label lies in the face plane (the board's size does not change), on
# its own tag HP_NHAN.
# The tags of a cabinet live in one group "HP LINK 3 — Tem" next to its boards (inside the
# cabinet), never inside a board: a board shared by copies, mirrored or scaled keeps its
# definition (no Make Unique, the file does not grow), and each tag is placed from its
# board's own position. Labelled cabinets get their tags rewritten on Cập nhật.
module HPLink3
  # Đổi hướng vân: click a board (its face or its label) to turn its grain 90°; the label
  # is rewritten at once. Esc to leave.
  # Xoay tem: type the angle in the Measurements box (default 90°, Enter), then click a board
  # or its tag: the grain arrow turns by that angle; the text stays readable. Esc to leave.
  class GrainTool
    def initialize;@angle=90.0;end
    def enableVCB?;true;end
    def activate
      Sketchup.vcb_label='Góc xoay (độ)';Sketchup.vcb_value=format('%g',@angle)
      Sketchup.status_text="HP LINK 3 — Xoay tem #{format('%g',@angle)}°: bấm vào tấm hoặc tem của tấm. Gõ góc khác rồi Enter để đổi (vd 45, -90, 180). Esc để thoát."
    end
    def onCancel(reason,view);Sketchup.active_model.select_tool(nil);end
    def onUserText(text,view)
      @angle=Float(text.to_s.tr(',','.').delete('°'));activate
      Sketchup.status_text='HP LINK 3 — Xoay tem 0: bấm vào tấm để đưa mũi tên vân về theo cạnh dài (tự động). Esc để thoát.' if @angle.zero?
    rescue ArgumentError
      UI.beep;Sketchup.status_text='HP LINK 3: góc phải là số (độ).'
    end
    def onMouseMove(flags,x,y,view)
      @hit=HPLink3.board_at(view,x,y)
      view.tooltip=@hit ? "Xoay tem #{format('%g',@angle)}°: #{@hit[:name]}" : 'Bấm vào tấm';view.invalidate
    end
    def onLButtonDown(flags,x,y,view)
      hit=HPLink3.board_at(view,x,y);return UI.beep unless hit
      HPLink3.turn_label(view.model,hit,@angle)
    rescue StandardError => e
      HPLink3.result('Không xoay được tem: '+e.message);Sketchup.status_text='HP LINK 3: '+e.message
    end
  end
  LABEL_LAYER='HP_NHAN'
  LABEL_LINE=1.4 # line pitch, in character heights
  # Layout version of a tag: 2 = text always level, only the grain arrow turns (3.8).
  # 3 = placed from each board in world units (3.10); 4 = the key holds the board size and
  # grain side (a resized board gets its tag redrawn), tags sit in their board when the
  # board is not shared (3.11).
  LABEL_FORMAT=4
  class << self
    # One board's tag (3.10: in the cabinet's tag group; up to 3.9: inside the board; 2.1
    # wrote a screen Text — still recognised, to replace them).
    def label_text?(e)
      return true if e.is_a?(Sketchup::Text) && e.get_attribute(DICT,'label',false)
      instance?(e) && e.get_attribute(DICT,'label',false) && !e.get_attribute(DICT,'label_set',false) ? true : false
    end
    # HP LINK's tag group or tag: never a board, never a joint of another plugin.
    def label_node?(e);instance?(e) && e.get_attribute(DICT,'label',false);end
    # Tags of 3.9 and older inside a board.
    def board_labels(node);entities(node).select { |e| label_text?(e) };end
    def label_set?(e);instance?(e) && e.get_attribute(DICT,'label_set',false);end
    def label_font
      @label_font ||= JSON.parse(File.read(File.join(__dir__,'label_font.json'),encoding:'UTF-8'))
    end
    def grain_command;Sketchup.active_model.select_tool(GrainTool.new);end
    # Board under the cursor (a click on its label counts), as a panel.
    def board_at(view,x,y)
      model=view.model;helper=view.pick_helper;helper.do_pick(x,y)
      helper.count.times do |i|
        picked=helper.path_at(i);next unless picked
        instances=full_pick_path(model,picked).take_while { |e| instance?(e) }
        cut=instances.index { |e| label_node?(e) }
        if cut
          tag=instances[cut..-1].find { |e| e.get_attribute(DICT,'board') }
          board=tag && (resolve(model,tag.get_attribute(DICT,'board').split('/').map(&:to_i)) rescue nil)
          instances=board || instances.first(cut)
        end
        next if instances.empty? || instances.any? { |e| e.get_attribute(DICT,'generated',false) }
        instances.length.downto(1) do |n|
          panel=(read_panel(instances.first(n)) rescue nil);next unless panel
          name=instances[n-1].name.to_s;return panel.merge(name:name.empty? ? instances[n-1].definition.name.to_s : name)
        end
      end
      nil
    end
    # degrees 0: back to automatic (grain along the long side).
    def turn_label(model,panel,degrees=90)
      root=resolve(model,panel[:path])
      model.start_operation('HP LINK 3: xoay tem',true)
      begin
        # Kept on the board itself (a copied cabinet turns its own tags) and by sheet id (a
        # board OneClick redraws gets it back).
        angle=degrees.to_f.zero? ? 0.0 : ((label_angle(model,panel)+degrees.to_f)%360).round(3)
        angle=0.0 if angle.abs<1.0e-6 || (360-angle).abs<1.0e-6
        board=panel[:entity];holder=root[0..-2]
        # A board inside a group shared with a copied cabinet: that group gets its own
        # definition (only its list of parts), so only this cabinet's tag turns.
        if holder.any? { |e| e.definition.instances.length>1 }
          data=records(model);roles=JSON.parse(model.get_attribute(DICT,'roles','{}'));keys={panel[:path].join('/')=>true}
          isolate_sources!(model,data,[{'a'=>holder.map(&:persistent_id),'b'=>holder.map(&:persistent_id)}],[roles,keys])
          root=resolve(model,keys.keys.first.split('/').map(&:to_i));board=root.last
          save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles))
        end
        board.set_attribute(DICT,'label_angle',angle)
        map=angle_map(model);key=panel_ident(panel[:entity]);angle.zero? ? map.delete(key) : map[key]=angle
        model.set_attribute(DICT,'label_angle',JSON.generate(map));model.commit_operation
      rescue StandardError
        model.abort_operation;raise
      end
      # Rewrite the tags of the labelled cabinet holding the board (its tag lives there).
      ids=root.map(&:persistent_id)
      owner=labeled_roots(model).select { |rp| ids.first(rp.length)==rp.map(&:persistent_id) }.max_by(&:length)
      write_labels(model,[owner || root],false,true)
      Sketchup.status_text="HP LINK 3: #{panel[:name]} — hướng vân xoay #{format('%g',angle)}°. Ctrl+Z để hoàn tác."
    end
    def label_command
      panel_memo_reset
      reset_old_turns!(Sketchup.active_model)
      model=Sketchup.active_model;prefix=model.active_path || []
      roots=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) }
      raise ArgumentError, 'Chọn tủ hoặc các tấm cần gắn nhãn trước.' if roots.empty?
      count=write_labels(model,roots.map { |r| prefix+[r] },true)
      result("Đã gắn tem trên mặt #{count} tấm (tag #{LABEL_LAYER}: tắt tag để ẩn nhãn). Nhãn tự cập nhật khi bấm Cập nhật liên kết.")
    end
    # Xóa tem: every HP LINK tag under the selection (in the boards, in the cabinet tag
    # groups, exploded leftovers on tag HP_NHAN), also the tags kept for the selected boards
    # in the group around them; nothing selected: the whole model.
    def remove_labels_command
      model=Sketchup.active_model
      picked=model.selection.to_a
      everything=picked.empty?
      start=everything ? model.entities.to_a : picked
      victims=[];ids={};boards=[]
      visit=lambda do |e,depth|
        if e.is_a?(Sketchup::Edge) || e.is_a?(Sketchup::Text)
          victims << e if e.get_attribute(DICT,'label_edge',false) || label_text?(e)
          return
        end
        return unless instance?(e)
        return victims << e if label_node?(e)
        ids[e.persistent_id]=true;boards << e
        return if depth>20
        entities(e).each { |c| visit.call(c,depth+1) }
      end
      start.each { |e| visit.call(e,0) }
      # Tags of selected boards kept in a tag group next to them.
      unless everything
        holders=picked.filter_map { |e| e.respond_to?(:parent) ? e.parent : nil }.uniq
        holders.each do |h|
          ents=h.respond_to?(:entities) ? h.entities : (h.is_a?(Sketchup::Model) ? h.entities : nil);next unless ents
          ents.select { |x| label_set?(x) }.each do |set|
            set.entities.each { |t| victims << t if label_text?(t) && ids[t.get_attribute(DICT,'board').to_s.split('/').last.to_i] }
          end
        end
      end
      victims.uniq!
      @busy=true;model.start_operation('HP LINK 3: xóa tem',true)
      begin
        removed=victims.count { |v| v.valid? && (label_text?(v) || v.get_attribute(DICT,'label_edge',false) ? true : false) && !label_set?(v) }
        removed+=victims.select { |v| v.valid? && label_set?(v) }.sum { |v| v.entities.count { |t| label_text?(t) } }
        victims.each { |v| v.erase! if v.valid? }
        (boards+picked).uniq.each { |e| next unless e.valid? && instance?(e);e.delete_attribute(DICT,'labels');e.delete_attribute(DICT,'tagged') }
        model.entities.each { |e| e.delete_attribute(DICT,'labels') if instance?(e) } if everything
        model.set_attribute(DICT,'labels_on',false) if everything || labeled_roots(model).empty?
        model.commit_operation
        result("Đã xóa #{removed} tem.")
      rescue StandardError
        model.abort_operation;raise
      ensure
        @busy=false
      end
    end
    # Ẩn / hiện tem: the HP_NHAN tag on or off (nothing is deleted).
    def toggle_labels_command
      model=Sketchup.active_model;layer=model.layers[LABEL_LAYER]
      return result('Chưa có tem nào (tag HP_NHAN).') unless layer
      layer.visible=!layer.visible?
      result(layer.visible? ? 'Đã hiện tem.' : 'Đã ẩn tem (bấm lại để hiện).')
    end
    def walk_instances(node,depth=0,&block)
      return if depth>20 || node.get_attribute(DICT,'generated',false) || label_node?(node)
      yield node
      entities(node).each { |child| walk_instances(child,depth+1,&block) if instance?(child) }
    end
    # Cabinets / boards labelled with Gắn nhãn, as root paths (entities).
    def labeled_roots(model)
      found=[]
      visit=lambda do |path,depth|
        node=path.last
        return if depth>20 || node.get_attribute(DICT,'generated',false) || label_node?(node)
        return found << path if node.get_attribute(DICT,'labels',false)
        # A board that had a tag but whose cabinet is gone (exploded): kept up to date alone.
        return found << path if node.get_attribute(DICT,'tagged',false) && (read_panel(path) rescue nil)
        entities(node).each { |child| visit.call(path+[child],depth+1) if instance?(child) }
      end
      model.entities.each { |e| visit.call([e],0) if instance?(e) }
      found
    end
    # Where a root keeps its tags: inside the cabinet (the root itself), or for a single
    # board labelled on its own, in the group around it ([] = the model).
    def label_container(rp);(read_panel(rp) rescue nil) ? rp[0..-2] : rp;end
    def label_holder(model,cpath);cpath.empty? ? model.entities : entities(cpath.last);end
    def find_label_set(model,cpath);label_holder(model,cpath).find { |e| label_set?(e) };end
    # A board keeps its tag inside itself (it follows the board when the cabinet is exploded
    # or the board copied) unless its definition is shared — copied cabinets, components —
    # then the tag sits in the cabinet's tag group: no board is ever made unique for a tag.
    # Shown in one place only: the board and every group above it used once.
    def tag_inside?(panel)
      path=(resolve(Sketchup.active_model,panel[:path]) rescue [panel[:entity]])
      path.all? { |e| e.definition.instances.length==1 }
    end
    # The tags each root should have: {board key => [text, place, panel, inside?]} with the
    # place relative to where the tag goes (the board, or the cabinet's tag group holder).
    def wanted_labels(model,rp,data=nil)
      cpath=label_container(rp);cworld=world_of(cpath)
      scan_roots(model,[rp])['panels'].to_h do |panel|
        frame=label_frame(panel)[0];inside=tag_inside?(panel)
        [panel[:path].join('/'),[label_key(model,panel,data),(inside ? panel[:world] : cworld).inverse*frame,panel,inside]]
      end
    end
    def same_place?(a,b);a.to_a.zip(b.to_a).all? { |x,y| (x-y).abs<1.0e-6 };end
    # A tag drawn with characters / words; one exploded into loose edges must be redrawn.
    def tag_intact?(tag);tag.entities.all? { |e| e.is_a?(Sketchup::ComponentInstance) };end
    def tag_layer(model);model.layers[LABEL_LAYER] || model.layers.add(LABEL_LAYER);end
    def ensure_label_set(model,cpath)
      set=find_label_set(model,cpath)
      # A cabinet copied with its tags: the copy's tag group is still shared with the
      # original's — it gets its own before anything is written.
      set.make_unique if set && set.definition.instances.length>1
      return set if set
      set=label_holder(model,cpath).add_group;set.name='HP LINK 3 — Tem';set.layer=tag_layer(model)
      set.set_attribute(DICT,'label',true);set.set_attribute(DICT,'label_set',true)
      set
    end
    # Labels the boards under the root paths, in one undo step. Only the cabinet (the group
    # holding the tag group) gets its own definition when copies share it; boards never.
    def write_labels(model,root_paths,mark=false,transparent=false)
      data=records(model);roles=JSON.parse(model.get_attribute(DICT,'roles','{}'))
      @busy=true;started=false;count=0
      begin
        model.start_operation('HP LINK: gắn nhãn',true,false,transparent);started=true
        keys=root_paths.to_h { |rp| [rp.map(&:persistent_id).join('/'),true] }
        # Only a cabinet gets its own definition (so a copy shows its own tags); a board
        # labelled on its own (an exploded cabinet) never makes anything unique.
        pending=root_paths.select { |rp| label_container(rp).length==rp.length }.uniq.select { |c| c.any? { |e| e.definition.instances.length>1 } }.map { |c| ids=c.map(&:persistent_id);{'a'=>ids,'b'=>ids} }
        isolate_sources!(model,data,pending,[roles,keys]) unless pending.empty?
        root_paths=keys.keys.filter_map { |k| (resolve(model,k.split('/').map(&:to_i)) rescue nil) }
        layer=tag_layer(model);merge_label_definitions(model)
        write_root=lambda do |rp|
          wanted=wanted_labels(model,rp,data);cpath=label_container(rp);prefix=rp.map(&:persistent_id).join('/')
          own=cpath.length==rp.length # the cabinet's own tag group (not the group around a board)
          set=find_label_set(model,cpath)
          # (a board labelled alone shares the tag group around it: never made unique)
          set=(own ? ensure_label_set(model,cpath) : (set || ensure_label_set(model,cpath))) if set || wanted.values.any? { |w| !w[3] }
          old=set ? set.entities.select { |t| label_text?(t) }.group_by { |t| t.get_attribute(DICT,'board').to_s } : {}
          old.each do |key,tags|
            next if (wanted.key?(key) && !wanted[key][3]) || !(own || key.start_with?(prefix))
            tags.each(&:erase!) # board gone, redrawn by OneClick, copied from the original, or its tag now inside it
          end
          wanted.each do |key,(text,place,panel,inside)|
            inner=board_labels(panel[:entity])
            if inside
              tags=inner
            else
              inner.each(&:erase!) # a shared board shows no tag of its own
              tags=(old[key] || []).select(&:valid?)
            end
            tags.drop(1).each(&:erase!);tag=tags.first
            panel[:entity].set_attribute(DICT,'tagged',true)
            # Its own turn from now on: a copy turned later (same sheet id) does not move it.
            panel[:entity].set_attribute(DICT,'label_angle',label_angle(model,panel)) if panel[:entity].get_attribute(DICT,'label_angle').nil?
            if tag && tag.valid? && tag.get_attribute(DICT,'text')==text && tag_intact?(tag)
              tag.transformation=place unless same_place?(tag.transformation,place)
              next
            end
            tag.erase! if tag && tag.valid?
            write_label!(model,inside ? panel[:entity] : set,key,panel,text,place,layer);count+=1
          end
          set.erase! if set && set.valid? && set.entities.none? { |t| label_text?(t) }
        end
        root_paths.each(&write_root)
        # Another labelled cabinet may share boards with these (a copy): a tag that had to
        # leave a shared board is put back for it at once, in the same step.
        done=root_paths.map { |rp| rp.map(&:persistent_id) }
        inside_done=lambda { |rp| ids=rp.map(&:persistent_id);done.any? { |d| ids.first(d.length)==d } }
        others=labeled_roots(model).reject(&inside_done)
        others.select { |rp| labels_stale?(model,[rp]) }.each(&write_root) unless others.empty?
        root_paths.each { |rp| rp.last.set_attribute(DICT,'labels',true) if rp.last.valid? } if mark
        model.set_attribute(DICT,'labels_on',true) if mark
        save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles))
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      count
    end
    # Rewrites the labels of labelled cabinets after Cập nhật; nothing to do in most files.
    # Turns set before 3.12 were made to make up for arrows drawn wrong (fixed since): they
    # are cleared once, so every arrow follows its board's long side again.
    def reset_old_turns!(model)
      return if model.get_attribute(DICT,'label_turns_reset',0).to_i>=1
      @busy=true;model.start_operation('HP LINK 3: đặt lại góc xoay tem',true,false,true)
      begin
        seen={};queue=model.entities.select { |e| instance?(e) }
        until queue.empty?
          e=queue.shift;next if seen[e];seen[e]=true
          e.delete_attribute(DICT,'label_angle') if e.get_attribute(DICT,'label_angle')
          next if label_node?(e) || e.get_attribute(DICT,'generated',false)
          entities(e).each { |c| queue << c if instance?(c) }
        end
        %w[label_angle grain].each { |k| model.delete_attribute(DICT,k) }
        model.set_attribute(DICT,'label_turns_reset',1);model.commit_operation
      rescue StandardError
        model.abort_operation
      ensure
        @busy=false
      end
    end
    def refresh_labels(model)
      return unless model.get_attribute(DICT,'labels_on',false)
      reset_old_turns!(model)
      roots=labeled_roots(model)
      merge_label_definitions(model,true) # copies of the character components (tủ chép từ file khác)
      purge_orphan_tags(model)
      return if roots.empty?
      # A labelled cabinet unchanged since its tags were last checked is skipped.
      prints=((@label_prints ||= {})[model.object_id] ||= {})
      extra=[LABEL_FORMAT,model.get_attribute(DICT,'label_angle',''),model.get_attribute(DICT,'grain','')]
      print_of=lambda { |rp| (p=scope_print(model,rp.map(&:persistent_id))) && [p,extra] }
      changed=roots.reject { |rp| prints[rp.map(&:persistent_id)]==print_of.call(rp) }
      if !changed.empty? && labels_stale?(model,changed)
        write_labels(model,changed,false,true)
        purge_orphan_tags(model)
      end
      (panel_memo_reset;print_memo_reset) unless changed.empty?
      labeled_roots(model).each { |rp| prints[rp.map(&:persistent_id)]=print_of.call(rp) }
    rescue StandardError => e
      Sketchup.status_text="HP LINK: không cập nhật được nhãn: #{e.message}"
    end
    # A tag missing, outdated, out of place, exploded or in the wrong place (inside a
    # shared board / in the group for an unshared one), or a cabinet shared with a copy.
    def labels_stale?(model,root_paths)
      data=records_view(model)
      root_paths.any? do |rp|
        cpath=label_container(rp);wanted=wanted_labels(model,rp,data)
        next true if !cpath.empty? && cpath.last.definition.instances.length>1 && wanted.values.any? { |w| !w[3] }
        set=find_label_set(model,cpath)
        next true if set && set.definition.instances.length>1
        tags=set ? set.entities.select { |t| label_text?(t) }.group_by { |t| t.get_attribute(DICT,'board').to_s } : {}
        prefix=rp.map(&:persistent_id).join('/');own=cpath.length==rp.length
        next true if tags.any? { |k,_| (own || k.start_with?(prefix)) && !(wanted.key?(k) && !wanted[k][3]) }
        wanted.any? do |key,(text,place,panel,inside)|
          inner=board_labels(panel[:entity]);mine=inside ? inner : (tags[key] || [])
          tag=mine.first
          (!inside && !inner.empty?) || !tag || mine.length>1 || tag.get_attribute(DICT,'text')!=text || !tag_intact?(tag) || !same_place?(tag.transformation,place)
        end
      end
    end
    # Tags whose board no longer exists (exploded or deleted cabinet, redrawn boards),
    # anywhere in the model: removed. Returns how many.
    def purge_orphan_tags(model)
      gone=[]
      collect=lambda do |ents,depth|
        ents.each do |e|
          next unless instance?(e)
          if label_set?(e)
            e.entities.each { |t| gone << t if label_text?(t) && !(resolve(model,t.get_attribute(DICT,'board').to_s.split('/').map(&:to_i)) rescue nil) }
          elsif !label_node?(e) && depth<20 && !e.get_attribute(DICT,'generated',false)
            collect.call(entities(e),depth+1)
          end
        end
      end
      collect.call(model.entities,0)
      return 0 if gone.empty?
      @busy=true;model.start_operation('HP LINK 3: dọn tem mồ côi',true,false,true)
      begin
        gone.each { |t| t.erase! if t.valid? }
        model.entities.select { |e| label_set?(e) && e.entities.none? { |t| label_text?(t) } }.each(&:erase!)
        model.commit_operation
      rescue StandardError
        model.abort_operation;raise
      ensure
        @busy=false
      end
      gone.length
    end
    # Character / word / arrow components copied in from other files come in renamed
    # ("HP_LINK3_CHU_U+0068#3"): their instances go back to the one component and the copies
    # are dropped. quick: only when such a copy exists.
    def merge_label_definitions(model,quick=false)
      defs=model.definitions.to_a.select { |d| d.name.start_with?('HP_LINK3_') }
      copies=defs.select { |d| d.name.match?(/#\d+\z/) };return 0 if copies.empty?
      by_name=defs.reject { |d| d.name.match?(/#\d+\z/) }.to_h { |d| [d.name,d] }
      merged=0
      run=lambda do
        copies.each do |copy|
          base=by_name[copy.name.sub(/#\d+\z/,'')]
          unless base
            copy.name=copy.name.sub(/#\d+\z/,'');by_name[copy.name]=copy;next
          end
          copy.instances.to_a.each { |i| i.definition=base }
          (model.definitions.remove(copy) rescue nil) if model.definitions.respond_to?(:remove) && copy.instances.empty?
          merged+=1
        end
      end
      if quick
        @busy=true;model.start_operation('HP LINK 3: gộp chữ tem trùng',true,false,true)
        begin;run.call;model.commit_operation;rescue StandardError;model.abort_operation;raise;ensure;@busy=false;end
      else
        run.call
      end
      (@glyph_defs ||= {}).delete(model.object_id)
      merged
    end
    # Draws one board's tag into holder (the board, or the cabinet's tag group).
    # key: "<lines>\n#góc:<degrees> #tem:<format> #kt:<size>".
    def write_label!(model,set,board_key,panel,key,place,layer)
      lines=key.split("\n");angle=lines.pop[/#góc:(-?[\d.]+)/,1].to_f;font=label_font
      width=lambda { |line| line.each_char.sum { |ch| (font[ch] || font['?'])['w'] }/1000.0 }
      _,du,dv,grain_across=label_frame(panel)
      widest=lines.map(&width).max.to_f
      # The text always stays level and upright; only the grain arrow turns (the board's long
      # side, plus the angle set with Xoay tem). Level arrow: under the text. Any other:
      # beside it, as tall as the text block (in character heights: ln long, wr wide).
      phi=(grain_across ? 90.0 : 0.0)+angle;t=phi*Math::PI/180;c=Math.cos(t).abs;sn=Math.sin(t).abs
      across=sn>0.2
      block=lines.length*LABEL_LINE
      ln=across ? [block/sn,2*block].min : nil;wr=across ? ln*c+sn : 0
      wb=across ? widest+0.5+wr : [widest,4].max;hb=(lines.length+(across ? 0 : 1))*LABEL_LINE
      # Character height h (mm): the tag fits in 85 % x 80 % of the face, 30 mm at most.
      h=[0.85*du/wb,0.8*dv/hb,30.0].min
      group=entities(set).add_group;group.name='HP LINK 3 — Nhãn'
      group.layer=layer;group.set_attribute(DICT,'label',true);group.set_attribute(DICT,'text',key);group.set_attribute(DICT,'board',board_key)
      group.transformation=place
      inch=lambda { |mm| mm/25.4 }
      rows=lines.length+(across ? 0 : 1)
      top=(rows*LABEL_LINE-(LABEL_LINE-1))*h/2;shift=across ? -(wr+0.5)*h/2 : 0
      # One instance per word: the words ("Nhóm:", "TỦ", "chia", "AC050T" …) are components
      # shared by every tag of the model, so a tag is a dozen instances, not one per letter.
      lines.each_with_index do |line,row|
        x=shift-width.call(line)*h/2;y=top-(row*LABEL_LINE+0.75)*h
        line.split(/( +)/).each do |word|
          if word.start_with?(' ') || word.empty?
            x+=width.call(word)*h;next
          end
          spot=Geom::Transformation.translation([inch.call(x),inch.call(y),0])*Geom::Transformation.scaling(inch.call(h))
          group.entities.add_instance(word_definition(model,word),spot)
          x+=width.call(word)*h
        end
      end
      if across
        length=ln*h;centre=[shift+widest*h/2+0.5*h+wr*h/2,0]
      else
        length=[widest*h,4*h].max;centre=[0,top-(lines.length*LABEL_LINE+0.5)*h]
      end
      turn=Geom::Transformation.rotation(Geom::Point3d.new(0,0,0),Geom::Vector3d.new(0,0,1),t)
      spot=Geom::Transformation.translation([inch.call(centre[0]),inch.call(centre[1]),0])*turn*Geom::Transformation.scaling(inch.call(length),inch.call(h),1)
      group.entities.add_instance(arrow_definition(model),spot)
      group
    end
    # Double-headed grain arrow shared by the whole model: 1 long, 1 high, centred.
    def arrow_definition(model)
      cache=((@glyph_defs ||= {})[model.object_id] ||= {});name='HP_LINK3_MUI_TEN_VAN'
      return cache[name] if cache[name] && cache[name].valid?
      found=model.definitions[name];return cache[name]=found if found && found.valid?
      definition=model.definitions.add(name);definition.description='HP LINK 3: mũi tên hướng vân'
      pts=[[-0.5,0],[-0.3,0.5],[-0.3,0.15],[0.3,0.15],[0.3,0.5],[0.5,0],[0.3,-0.5],[0.3,-0.15],[-0.3,-0.15],[-0.3,-0.5]].map { |x,y| Geom::Point3d.new(x,y,0) }
      (definition.entities.add_edges(pts+[pts.first]) || []).each { |e| e.layer=tag_layer(model);e.set_attribute(DICT,'label_edge',true) }
      cache[name]=definition
    end
    # One component per word for the whole model, made of the character components:
    # 1 unit = 1 character height.
    def word_definition(model,word)
      require 'digest'
      name="HP_LINK3_TU_#{Digest::MD5.hexdigest(word)[0,12]}"
      cache=((@glyph_defs ||= {})[model.object_id] ||= {})
      return cache[name] if cache[name] && cache[name].valid?
      found=model.definitions[name];return cache[name]=found if found && found.valid? && found.description=="HP LINK 3: #{word}"
      definition=model.definitions.add(name);definition.description="HP LINK 3: #{word}"
      font=label_font;x=0.0
      word.each_char do |ch|
        glyph=font[ch] || font['?']
        definition.entities.add_instance(glyph_definition(model,ch,glyph),Geom::Transformation.translation([x,0,0])) unless glyph['c'].empty?
        x+=glyph['w']/1000.0
      end
      cache[name]=definition
    end
    # One component per character for the whole model: 1 unit = 1 character height.
    def glyph_definition(model,ch,glyph)
      name="HP_LINK3_CHU_U+#{format('%04X',ch.ord)}"
      cache=((@glyph_defs ||= {})[model.object_id] ||= {})
      return cache[name] if cache[name] && cache[name].valid?
      found=model.definitions[name];return cache[name]=found if found && found.valid?
      definition=model.definitions.add(name)
      definition.description='HP LINK 3: ký tự nhãn tấm'
      layer=tag_layer(model)
      glyph['c'].each do |flat|
        pts=flat.each_slice(2).map { |x,y| Geom::Point3d.new(x/1000.0,y/1000.0,0) }
        # Exploded tags leave these edges behind: on tag HP_NHAN and marked, so they can be
        # hidden and found by Xóa tem.
        (definition.entities.add_edges(pts+[pts.first]) || []).each { |e| e.layer=layer;e.set_attribute(DICT,'label_edge',true) }
      end
      cache[name]=definition
    end
    # Where a tag lies, so it is easy to read: lying boards on the top face, text along the
    # long side reading from the front; standing boards on the face looking out of the
    # cabinet, text level and upright. Worked out in the model (world) from the board's own
    # position, in true millimetres — a board scaled, mirrored or turned gets its tag right.
    # Returns [transformation (world, unscaled), size along the text mm, size across mm,
    # grain (the board's longest side) across the text?].
    def label_frame(panel)
      panel[:label_frame] ||= label_frame!(panel)
    end
    def label_frame!(panel)
      ti=panel[:ti];axes=panel[:axes];z=[0,0,1]
      major=[0,1,2].reject { |i| i==ti }.sort_by { |i| -panel[:sizes][i] }
      lying=Core.dot(panel[:normal],z).abs>0.7
      if lying
        side=Core.dot(z,panel[:normal])>=0 ? 1 : -1;ui=major[0]
      else
        cabinet=resolve_top(panel);outward=cabinet ? Core.sub(panel[:center],cabinet) : [0,-1,0]
        side=Core.dot(outward,panel[:normal]);side=side.abs<1 ? 1 : (side>0 ? 1 : -1)
        ui=major.min_by { |i| Core.dot(axes[i],z).abs } # the level side of the board
      end
      vi=(major-[ui]).first
      n_w=Core.mul(axes[ti],side)
      if lying
        x=axes[ui];su=(x[0].abs>1.0e-6 ? x[0] : x[1])>=0 ? 1 : -1
      else
        su=Core.dot(Core.cross(n_w,axes[ui]),z)>=0 ? 1 : -1 # text up = world up
      end
      u_w=Core.mul(axes[ui],su);v_w=Core.cross(n_w,u_w)
      origin=Core.add(panel[:center],Core.mul(n_w,panel[:thickness]/2))
      du,dv=panel[:sizes][ui],panel[:sizes][vi]
      # A board that is not a rectangle (stair gusset, trapezoid door, cut corner): the tag
      # goes at the middle of its real face, scaled down until it sits inside the outline.
      fit=label_fit(panel,origin,u_w,v_w,du,dv)
      if fit
        cu,cv,scale=fit;origin=Core.add(origin,Core.add(Core.mul(u_w,cu),Core.mul(v_w,cv)));du*=scale;dv*=scale
      end
      frame=Geom::Transformation.axes(su_point(origin),Geom::Vector3d.new(u_w),Geom::Vector3d.new(v_w),Geom::Vector3d.new(n_w))
      [frame,du,dv,ui!=major[0]]
    end
    # [shift u, shift v, scale] for a board whose large face is not its full box; nil for a
    # rectangle. Outline in tag coordinates around the box centre.
    def label_fit(panel,origin,u_w,v_w,du,dv)
      return nil unless panel[:faces] && panel[:world]
      n=panel[:normal]
      face=panel[:faces].select { |f| f.valid? && Core.dot(Core.unit(f.normal.transform(panel[:world]).to_a),n).abs>0.999 }.max_by { |f| f.outer_loop.vertices.length }
      return nil unless face
      pts=face.outer_loop.vertices.map { |v| q=Core.sub(mm_point(v.position.transform(panel[:world])),origin);[Core.dot(q,u_w),Core.dot(q,v_w)] }
      return nil if pts.length<3
      area=0.0;cx=0.0;cy=0.0
      pts.each_index { |i| x0,y0=pts[i];x1,y1=pts[(i+1)%pts.length];c=x0*y1-x1*y0;area+=c;cx+=(x0+x1)*c;cy+=(y0+y1)*c }
      return nil if area.abs<1.0e-6 || area.abs/2>=0.98*du*dv # a full rectangle (or near): as before
      cx/=3*area;cy/=3*area
      inside=lambda do |x,y|
        hit=false
        pts.each_index { |i| x0,y0=pts[i];x1,y1=pts[(i+1)%pts.length];hit=!hit if (y0>y)!=(y1>y) && x<(x1-x0)*(y-y0)/(y1-y0)+x0 }
        hit
      end
      fits=lambda { |k| [[-1,-1],[1,-1],[1,1],[-1,1]].all? { |a,b| inside.call(cx+a*k*du/2,cy+b*k*dv/2) } }
      lo,hi=0.0,1.0
      return [cx,cy,1.0] if fits.call(1.0)
      18.times { mid=(lo+hi)/2;fits.call(mid) ? lo=mid : hi=mid }
      lo>0.02 ? [cx,cy,lo] : nil
    rescue StandardError
      nil
    end
    def resolve_top(panel)
      path=resolve(Sketchup.active_model,panel[:path]);frame=path[0..-2].reverse.find { |e| fuji_frame?(e) } || (path.length>1 ? path.first : nil)
      return nil unless frame
      top=path.first(path.index(frame)+1)
      key=[top.map(&:object_id),top.map { |n| n.transformation.to_a }]
      (@top_memo ||= {})[key] ||= mm_point(frame.definition.bounds.center.transform(world_of(top)))
    rescue StandardError
      nil
    end
    # The lines of a label: group (cabinet), part, material (the part already carries its ID).
    def label_lines(model,panel,data=nil)
      node=panel[:entity];path=resolve(model,panel[:path])
      frame=path[0..-2].reverse.find { |e| fuji_frame?(e) } || (path.length>1 ? path[-2] : nil)
      group=frame ? (frame.name.to_s.empty? ? frame.definition.name.to_s : frame.name.to_s) : ''
      group='' if group.match?(/\A(Group|Component|Nhóm|Thành phần)\d*#\d+\z/i) # SketchUp's own name: no group name
      group=node.get_attribute(DICT,'group_name').to_s if node.get_attribute(DICT,'group_name') # Đặt tên nhóm
      ["Nhóm: #{group.empty? ? '—' : group}",
       "Chi tiết: #{panel[:name].to_s.empty? ? 'Tấm' : panel[:name]}",
       "VL: #{board_material(panel)}"]
    end
    # Material shown on the tag, as SketchUp shows the board: the board's own material, else
    # the most used material of its faces (front or back side, banded edges left out), else
    # the material it inherits from the group / cabinet around it, else OneClick's material
    # attribute.
    def board_material(panel)
      node=panel[:entity]
      return material_name(node.material) if node.material
      # HP Dựng Hình writes the material code of each board (vat_lieu).
      own=(dunghinh_attribute(node,'material') rescue nil);return own if own
      counts=Hash.new(0)
      panel[:faces].each do |f|
        next if f.get_attribute(DICT,'band_relation') || f.get_attribute('fuji_dict','edge_banding')
        # A face painted with a band colour ("#70FFFF") whose band mark was lost is a band.
        [f.material,(f.back_material if f.respond_to?(:back_material))].compact.each { |m| n=material_name(m);counts[n]+=1 unless n.match?(/\A#\h{6}\z/) }
      end
      return counts.max_by(&:last).first unless counts.empty?
      path=(resolve(Sketchup.active_model,panel[:path]) rescue [node])
      inherited=path[0..-2].reverse.find(&:material)
      return material_name(inherited.material) if inherited
      %w[material material_name].each { |k| v=oneclick_attribute(node,k);return v if v }
      '—'
    end
    def material_name(m)
      n=m.respond_to?(:display_name) ? m.display_name.to_s : ''
      n.empty? ? m.name.to_s : n
    end
    # Grain direction of a board: along its long side unless turned with Đổi hướng vân.
    # Kept by OneClick sheet id, so a redrawn board keeps it.
    # Turn of each tag (degrees), kept by OneClick sheet id so a redrawn board keeps it.
    # 3.2 stored "short" grain: that is a 90° turn.
    def angle_map(model)
      map=JSON.parse(model.get_attribute(DICT,'label_angle','{}'))
      JSON.parse(model.get_attribute(DICT,'grain','{}')).each { |k,v| map[k] ||= 90.0 if v=='short' }
      map
    end
    def label_angle(model,panel)
      own=panel[:entity].get_attribute(DICT,'label_angle')
      own.nil? ? angle_map(model)[panel_ident(panel[:entity])].to_f : own.to_f
    end
    def label_key(model,panel,data=nil)
      _,du,dv,across=label_frame(panel)
      label_lines(model,panel,data).join("\n")+"\n#góc:#{format('%g',label_angle(model,panel))} #tem:#{LABEL_FORMAT} #kt:#{du.round}x#{dv.round}#{across ? 'n' : 'd'}"
    end
  end
end
