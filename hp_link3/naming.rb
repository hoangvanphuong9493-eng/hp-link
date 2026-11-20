# encoding: UTF-8
# Đặt tên nhóm: select a cabinet (or several), type a group name. Every part inside gets
# the group name, its part name and an ID numbered in order — written in the part name the
# way OneClick does ("[82]   Tấm nóc"), so Tìm theo ID and the tag show it. IDs are unique
# in the model and kept per OneClick sheet id, so a redrawn cabinet keeps them; a part
# added later gets the next free number on Cập nhật liên kết.
module HPLink3
  ID_SPACES='   '
  class << self
    def group_name_command
      model=Sketchup.active_model;prefix=model.active_path || []
      roots=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) && !label_node?(e) }
      raise ArgumentError, 'Chọn khối tủ (hoặc các tấm) cần đặt tên nhóm trước.' if roots.empty?
      current=roots.map { |r| r.get_attribute(DICT,'group_name') || r.name.to_s }.find { |n| !n.to_s.empty? } || ''
      answer=UI.inputbox(['Tên nhóm','ID bắt đầu (trống = tự động)'],[current,''],'HP LINK 3 — Đặt tên nhóm')
      return unless answer
      name=answer[0].to_s.strip;raise ArgumentError, 'Tên nhóm không được để trống.' if name.empty?
      start=answer[1].to_s.strip;start=start.empty? ? nil : Integer(start,10)
      raise ArgumentError, 'ID bắt đầu phải là số nguyên dương.' if start && start<1
      count=name_group(model,roots.map { |r| prefix+[r] },name,start:start)
      result("Đã đặt tên nhóm \"#{name}\" cho #{count} chi tiết, ID đánh số tự động. Chi tiết thêm sau sẽ nhận ID khi bấm Cập nhật liên kết.")
    end
    def numeric_id(e);(id=part_id(e)) && id.match?(/\A\d+\z/) ? id.to_i : nil;end
    def base_name(e)
      text=part_name(e).sub(/\A\s*\[[^\]]*\]\s*/,'').strip
      text.empty? ? 'Tấm' : text
    end
    # Where each numeric ID shows in the model: ID => occurrence keys (see id_key) of the
    # parts carrying it, outside the given root paths. A SketchUp copy or mirror shares the
    # original's definition, so the same board object shows under both: it is counted once
    # per place it shows, not once per object.
    def id_key(path);path.map(&:persistent_id).reverse;end
    # Every part carrying a numeric ID: [id, occurrence key, path]. One walk of the model;
    # Cập nhật builds it once for all named cabinets (it was one walk per cabinet).
    def id_occurrences(model)
      found=[];queue=model.entities.select { |e| instance?(e) }.map { |e| [e] }
      until queue.empty?
        path=queue.shift;e=path.last
        next if path.length>21 || e.get_attribute(DICT,'generated',false) || label_node?(e)
        # Only IDs given by Đặt tên nhóm count: OneClick's own numbers in part names ([82] …)
        # neither block nor start a group's range.
        id=numeric_id(e);found << [id,id_key(path),path] if id && e.get_attribute(DICT,'part_id')
        entities(e).each { |c| queue << path+[c] if instance?(c) }
      end
      found
    end
    def used_ids(model,root_paths=[])
      used=Hash.new { |h,k| h[k]=[] };inside=lambda { |path| root_paths.any? { |rp| path.length>=rp.length && rp.each_with_index.all? { |e,i| path[i].equal?(e) } } }
      (@id_index || id_occurrences(model)).each { |id,key,path| used[id] << key unless inside.call(path) }
      used
    end
    # Of two parts with the same ID, the one that was there first keeps it: the older board
    # (lower persistent id), and for the same board shown twice the older group around it.
    # A copy is always younger than its original, so the copy is the one renumbered.
    def keeps_id?(mine,theirs);theirs.all? { |k| (mine<=>k)==-1 };end
    # Order of numbering, as a workshop reads a cabinet: sides (left, right), top, bottom,
    # horizontal dividers bottom to top, vertical dividers left to right, back, toe kick,
    # doors left to right, drawer parts, then the rest. The kind comes from OneClick's
    # sheet_type / comp_type, else from the part name; within a kind: left → right,
    # bottom → top, front → back.
    PART_RANKS=[[/\AENDL\z|hồi trái|hoi trai/i,0],[/\AENDR\z|hồi phải|hoi phai/i,1],[/\ATOP\z|nóc|noc/i,2],[/\ABOTTOM\z|đáy|day/i,3],
      [/HOZ_DIV|chia ngang|đợt|dot|shelf/i,4],[/VER_DIV|chia đứng|chia dung|vách|vach/i,5],[/back|hậu|hau/i,6],[/TOE|len chân|len chan|chân|chan/i,7],
      [/door|cánh|canh/i,8],[/drawer|hộc|hoc|ngăn kéo/i,9]].freeze
    def part_rank(panel)
      e=panel[:entity];kind=[oneclick_attribute(e,'sheet_type'),oneclick_attribute(e,'comp_type')].compact.join(' ')
      [kind,base_name(e)].each do |text|
        next if text.to_s.empty?
        PART_RANKS.each { |re,rank| return rank if text.match?(re) }
      end
      10
    end
    def numbering_order(panels)
      panels.sort_by { |p| c=p[:center];[part_rank(p),c[0].round,c[2].round,c[1].round,p[:name].to_s] }
    end
    # Names the parts under the root paths and numbers them in order (numbering_order), from
    # the group's first ID: the one typed, else the one it already starts at, else its own
    # lowest existing ID, else the next free number. IDs used by other parts in the model are
    # skipped, so they stay unique. A part added later shifts the IDs after it, keeping the
    # order. Nothing is written when every name is already right. Returns the part count.
    def name_group(model,root_paths,name,start:nil,transparent:false)
      panel_memo_reset
      panels=numbering_order(scan_roots(model,root_paths,true)['panels'])
      return 0 if panels.empty?
      others=used_ids(model,root_paths)
      mine={};panels.each do |p|
        next unless p[:entity].get_attribute(DICT,'part_id')
        id=numeric_id(p[:entity]) or next;key=id_key(resolve(model,p[:path]))
        mine[id]=key if !mine[id] || (key<=>mine[id])==-1
      end
      # An ID is free for this group when no other part has it, or only parts that came
      # later (copies of this group) — they get their own numbers when they are named.
      used=others.reject { |id,keys| mine[id] && keeps_id?(mine[id],keys) }.transform_values { true }
      # Groups are numbered one after the other, in the order they are named: the first
      # 1–10, the next 11–20 … A group named before keeps its own range (id_start).
      start ||= root_paths.filter_map { |rp| rp.last.get_attribute(DICT,'id_start') }.min || used.keys.max.to_i+1
      id=start;plan=panels.map { |p| id+=1 while used[id];id+=1;[p,id-1] }
      todo=plan.reject do |p,n|
        e=p[:entity];e.name=="[#{n}]#{ID_SPACES}#{base_name(e)}" && e.get_attribute(DICT,'group_name')==name && e.get_attribute(DICT,'part_id')==n
      end
      roots=root_paths.map(&:last)
      return plan.length if todo.empty? && roots.all? { |r| r.get_attribute(DICT,'group_name')==name && r.get_attribute(DICT,'id_start')==start }
      @busy=true;started=false
      begin
        model.start_operation('HP LINK 3: đặt tên nhóm',true,false,transparent);started=true
        # A part inside a group shared with a copied cabinet (a door sub-frame) would rename
        # the copy's part too: the groups holding the parts get their own definition — only
        # the list of parts is copied, never a board's geometry.
        holders=todo.map { |p,_| p[:path][0..-2] }.uniq.select { |ids| (resolve(model,ids) rescue []).any? { |e| e.definition.instances.length>1 } }
        unless holders.empty?
          data=records(model);roles=JSON.parse(model.get_attribute(DICT,'roles','{}'))
          originals=(todo.map { |p,_| p[:path].join('/') }+root_paths.map { |rp| rp.map(&:persistent_id).join('/') }).uniq
          keys=originals.to_h { |k| [k,true] }
          isolate_sources!(model,data,holders.map { |ids| {'a'=>ids.dup,'b'=>ids.dup} },[roles,keys])
          now=originals.zip(keys.keys).to_h # same order, paths after the copy
          path_of=lambda { |old| resolve(model,now.fetch(old).split('/').map(&:to_i)) }
          todo=todo.map { |p,n| [p.merge(entity:path_of.call(p[:path].join('/')).last),n] }
          root_paths=root_paths.map { |rp| path_of.call(rp.map(&:persistent_id).join('/')) }
          save_records(model,data);model.set_attribute(DICT,'roles',JSON.generate(roles))
        end
        root_paths.each do |rp|
          root=rp.last;root.set_attribute(DICT,'group_name',name);root.set_attribute(DICT,'id_start',start)
          root.name=name if root.name.to_s!=name && !(read_panel(rp) rescue nil)
        end
        todo.each do |p,n|
          e=p[:entity];base=base_name(e)
          e.name="[#{n}]#{ID_SPACES}#{base}"
          e.set_attribute(DICT,'group_name',name);e.set_attribute(DICT,'part_name',base);e.set_attribute(DICT,'part_id',n)
        end
        model.set_attribute(DICT,'groups_on',true)
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      plan.length
    end
    def named_roots(model)
      found=[]
      visit=lambda do |path,depth|
        node=path.last
        return if depth>20 || node.get_attribute(DICT,'generated',false) || label_node?(node)
        return found << path if node.get_attribute(DICT,'group_name') && !node.get_attribute(DICT,'part_id')
        entities(node).each { |child| visit.call(path+[child],depth+1) if instance?(child) }
      end
      model.entities.each { |e| visit.call([e],0) if instance?(e) }
      found
    end
    # After Cập nhật: parts added to (or redrawn in) a named group get their group and their
    # place in the numbering. Returns true when a name changed.
    def refresh_group_names(model)
      return false unless model.get_attribute(DICT,'groups_on',false)
      roots=named_roots(model)
      # Nothing changed in any named cabinet since the last pass: nothing to number again.
      print=roots.map { |rp| [rp.map(&:persistent_id),scope_print(model,rp.map(&:persistent_id))] }.hash
      return false if @name_print==[model.object_id,print]
      renamed=false
      @id_index=id_occurrences(model)
      roots.each do |rp|
        names=scan_roots(model,[rp],true)['panels'].map { |p| p[:entity].name }
        name_group(model,[rp],rp.last.get_attribute(DICT,'group_name'),transparent:true)
        now=scan_roots(model,[rp],true)['panels'].map { |p| p[:entity].name }
        if now!=names then renamed=true;@id_index=id_occurrences(model) end # names written: count again
      end
      print_memo_reset if renamed
      @name_print=[model.object_id,renamed ? nil : print]
      renamed
    rescue StandardError => e
      Sketchup.status_text="HP LINK 3: không cập nhật được tên nhóm: #{e.message}";false
    ensure
      @id_index=nil
    end
  end
end
