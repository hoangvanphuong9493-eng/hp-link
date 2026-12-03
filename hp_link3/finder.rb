# encoding: UTF-8
# Tìm theo ID: type part IDs (the number OneClick writes in brackets in the part name,
# "[82]   Tấm nóc") or names, separated by commas: only those parts stay visible, everything
# else is hidden, and the view zooms to them. What HP LINK hid carries a mark, so "Hiện lại
# tất cả" (or closing the window without "Giữ trạng thái ẩn") shows exactly that again —
# objects the user had hidden stay hidden.
module HPLink3
  class << self
    def find_command
      if @find_dialog && @find_dialog.visible? then @find_dialog.bring_to_front;return;end
      @find_dialog=UI::HtmlDialog.new(dialog_title:'HP LINK 3 — Tìm theo ID',preferences_key:'HP_LINK3_FIND',scrollable:false,resizable:true,width:340,height:420,style:UI::HtmlDialog::STYLE_UTILITY)
      @find_dialog.set_file(File.join(__dir__,'ui','find.html'))
      @find_dialog.add_action_callback('hp3_find') do |_,json|
        begin
          options=checked_payload(json);found=find_parts(Sketchup.active_model,options)
          @find_keep=options['keep']==true
          @find_dialog.execute_script("window.HP3Found(#{JSON.generate(found)})")
        rescue StandardError => e
          @find_dialog.execute_script("window.HP3Found(#{JSON.generate({'error'=>e.message})})")
        end
      end
      @find_dialog.add_action_callback('hp3_find_restore') do |_,*|
        begin;n=restore_found(Sketchup.active_model);@find_dialog.execute_script("window.HP3Found(#{JSON.generate({'restored'=>n})})");rescue StandardError => e;UI.messagebox('HP LINK 3: '+e.message);end
      end
      @find_dialog.add_action_callback('hp3_find_keep') { |_,value| @find_keep=(value==true || value=='true') }
      @find_dialog.add_action_callback('hp3_find_pick') do |_,index|
        begin
          name=pick_found(Sketchup.active_model,index)
          @find_dialog.execute_script("window.HP3Picked(#{JSON.generate({'name'=>name})})")
        rescue StandardError => e
          @find_dialog.execute_script("window.HP3Picked(#{JSON.generate({'error'=>e.message})})")
        end
      end
      @find_dialog.set_on_closed { (restore_found(Sketchup.active_model) rescue nil) unless @find_keep }
      @find_dialog.show
      # The index is built while the user types, so the first search is quick too.
      UI.start_timer(0.2,false) { (find_index(Sketchup.active_model) rescue nil) }
    end
    def plain(text)
      text.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/,'').tr('đĐ','dD').downcase.strip
    end
    def part_name(e);e.name.to_s.empty? ? e.definition.name.to_s : e.name.to_s;end
    # ID of a part: the number in brackets at the head of its name (OneClick), else nil.
    def part_id(e);(m=part_name(e).match(/\[\s*([^\]]+?)\s*\]/)) ? m[1] : nil;end
    # Every part of the model once, for Tìm theo ID: [path, HP LINK ID (Đặt tên nhóm),
    # ID in brackets in the name (OneClick's own number), OneClick sheet id, name]. The walk
    # stops at a part (its children are HP LINK contours and tags) and skips HP LINK
    # groups. Kept until the model changes (any operation but Tìm's own hide / show).
    def find_index(model)
      memo=@find_index;key=[model.object_id,model.entities.object_id]
      return memo[1] if memo && memo[0]==key && memo[1].all? { |item| item[0].last.valid? }
      items=[];queue=model.entities.select { |e| instance?(e) }.map { |e| [e] }
      until queue.empty?
        path=queue.shift;node=path.last
        next if path.length>21 || node.get_attribute(DICT,'generated',false) || label_node?(node) || label_set?(node)
        own=node.get_attribute(DICT,'part_id');bracket=part_id(node)
        sheet=(oneclick_attribute(node,'sheet_id') rescue nil)
        items << [path,own.nil? ? nil : plain(own.to_s),bracket && plain(bracket),sheet && plain(sheet),part_name(node)]
        next if own || bracket # a part: nothing to find inside it
        entities(node).each { |c| queue << path+[c] if instance?(c) }
      end
      @find_index=[key,items];items
    end
    # Any change to the model (other than Tìm's own hide / show) makes the index old.
    def find_stale!(_model=nil);@find_index=nil unless @find_busy;end
    # Paths of the matching parts. An ID given by Đặt tên nhóm (the ID on the tag) wins: the
    # same number in brackets in a part name that HP LINK did not number (OneClick's own
    # numbering in another cabinet) is not taken while a part carries it as its HP LINK ID.
    def find_paths(model,ids,names)
      index=find_index(model);found=[]
      ids.each do |t|
        own=index.select { |item| item[1]==t }
        found.concat((own.empty? ? index.select { |item| item[1].nil? && (item[2]==t || item[3]==t) } : own).map(&:first))
      end
      unless names.empty?
        index.each do |item|
          next if found.any? { |f| f.length<item[0].length && item[0].first(f.length)==f }
          found << item[0] if names.any? { |n| (item[5] ||= plain(item[4])).include?(n) }
        end
      end
      found.uniq
    end
    def find_scope_key(path);path.map(&:persistent_id).join('/');end
    def find_parts(model,options)
      tokens=options['text'].to_s.split(/[,;]/).map { |t| plain(t.delete('[]')) }.reject(&:empty?)
      by_id=options['by_id']!=false;by_name=options['by_name']==true
      raise ArgumentError, 'Chọn Tìm theo ID hoặc Tìm theo tên.' unless by_id || by_name
      return {'restored'=>restore_found(model)} if tokens.empty?
      paths=find_paths(model,by_id ? tokens : [],by_name ? tokens : [])
      return {'count'=>0,'missing'=>tokens} if paths.empty?
      # What must be hidden for this search, then only the difference with what the last
      # search hid is changed: searching again in the same cabinet touches almost nothing.
      # Nothing is written on the objects themselves (no mark per object): the list is kept
      # in memory, and once in the model (pids) for a file reopened while things are hidden.
      found_keys=paths.map { |p| p.map(&:persistent_id).join('/') }
      before=find_hidden_now(model);ours=before.to_h { |e| [e,true] }
      keep={};paths.each { |p| p.each { |e| keep[e]=true } }
      want=[];wanted={}
      take=lambda { |e| if !wanted[e] && !keep[e] && e.respond_to?(:hidden?) && (ours[e] || !e.hidden?) then wanted[e]=true;want << e end }
      levels=[model.entities]+paths.flat_map { |p| (1...p.length).map { |n| p.first(n) } }.uniq.map { |level| entities(level.last) }
      levels.each do |collection|
        collection.each do |e|
          # A tag group holding the tags of found parts stays, with only those tags.
          if label_set?(e) && (tags=entities(e).to_a).any? { |t| found_keys.include?(t.get_attribute(DICT,'board').to_s) }
            tags.each { |t| take.call(t) unless found_keys.include?(t.get_attribute(DICT,'board').to_s) }
          else
            take.call(e)
          end
        end
      end
      show=before.reject { |e| wanted[e] || !e.valid? };hide=want.reject { |e| ours[e] && e.hidden? }
      @busy=true;@find_busy=true;started=false
      begin
        model.start_operation('HP LINK 3: tìm theo ID',true);started=true
        unhide_marked(model) if model.get_attribute(DICT,'find_scopes') # marks left by 3.36
        show.each { |e| e.hidden=false }
        hide.each { |e| e.hidden=true }
        model.set_attribute(DICT,'find_hidden_pids',JSON.generate(want.map(&:persistent_id)))
        model.commit_operation;started=false
        @find_hidden=[[model.object_id,model.entities.object_id],want]
        select_found(model,paths)
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false;@find_busy=false
      end
      hits=find_hits(model,paths)
      names=paths.map { |p| plain(part_name(p.last)) }
      @find_found=paths
      {'count'=>paths.length,'names'=>paths.first(20).map { |p| part_name(p.last) },
       'items'=>paths.first(200).each_with_index.map { |p,i| {'i'=>i,'name'=>part_name(p.last),'group'=>find_group_name(p)} },
       'missing'=>tokens.reject { |t| hits.include?(t) || (by_name && names.any? { |n| n.include?(t) }) }}
    end
    # IDs / sheet ids of the found parts, from the index.
    def find_hits(model,paths)
      want=paths.to_h { |p| [p.last,true] }
      find_index(model).select { |item| want[item[0].last] }.flat_map { |item| [item[1],item[2],item[3]] }.compact
    end
    # What Tìm hides now: the list in memory, else (file reopened) the pids it saved.
    def find_hidden_now(model)
      memo=@find_hidden
      return memo[1].select(&:valid?) if memo && memo[0]==[model.object_id,model.entities.object_id]
      pids=(JSON.parse(model.get_attribute(DICT,'find_hidden_pids','[]')) rescue [])
      return [] unless pids.is_a?(Array) && !pids.empty?
      found=if model.respond_to?(:find_entity_by_persistent_id)
              Array(model.find_entity_by_persistent_id(pids)).compact
            else
              index=pids.to_h { |id| [id,true] };list=[];queue=[model.entities]
              until queue.empty?
                queue.shift.each { |e| list << e if index[e.persistent_id];queue << entities(e) if instance?(e) && !e.get_attribute(DICT,'generated',false) }
              end
              list
            end
      found.select { |e| e.respond_to?(:hidden?) && e.hidden? }
    end
    # The cabinet a found part is in (its group name from Đặt tên nhóm, else the frame name).
    def find_group_name(path)
      own=path.last.get_attribute(DICT,'group_name');return own.to_s if own && !own.to_s.empty?
      frame=path[0..-2].reverse.find { |e| fuji_frame?(e) } || path[-2]
      frame ? part_name(frame) : ''
    end
    # The found parts themselves are selected (not the cabinet holding them): the view opens
    # the group they share and selects them there.
    def select_found(model,paths)
      return if paths.empty?
      parents=paths.map { |p| p[0..-2] }
      common=parents.inject { |a,b| n=0;n+=1 while n<a.length && n<b.length && a[n].equal?(b[n]);a.first(n) }
      begin
        model.active_path=(common.empty? ? nil : common) if model.respond_to?(:active_path=)
      rescue StandardError
        common=[]
        (model.active_path=nil) rescue nil
      end
      picked=paths.map { |p| p[common.length] }.uniq
      model.selection.clear;model.selection.add(picked)
      (model.active_view.zoom(model.selection) rescue nil) if model.respond_to?(:active_view)
    rescue StandardError
      nil
    end
    # One part of the last result, chosen in the list: open its group, select it, zoom.
    def pick_found(model,index)
      path=(@find_found || [])[index.to_i]
      raise ArgumentError, 'Kết quả đã cũ: bấm Thực hiện lại.' unless path && path.all?(&:valid?)
      select_found(model,[path])
      part_name(path.last)
    end
    # Shows what Tìm theo ID hid (only that). Returns how many objects came back. The
    # objects hidden by the last search are known; a model reopened since is searched only
    # in the places Tìm hid things (find_scopes), never inside every board.
    def unhide_marked(model)
      count=0
      show=lambda { |e| if e.valid? && e.get_attribute(DICT,'find_hidden',false) then e.hidden=false;e.delete_attribute(DICT,'find_hidden');count+=1 end }
      memo=nil
      scopes=(JSON.parse(model.get_attribute(DICT,'find_scopes','null')) rescue nil)
      if scopes.is_a?(Array)
        scopes.each do |key|
          collection=if key.to_s.empty? then model.entities
                     else (path=(resolve(model,key.split('/').map(&:to_i)) rescue nil)) && entities(path.last)
                     end
          next unless collection
          collection.each do |e|
            show.call(e) if e.respond_to?(:hidden?) && e.hidden?
            # Tags of the found parts sit in a tag group of that level.
            entities(e).each { |t| show.call(t) if t.respond_to?(:hidden?) && t.hidden? } if label_set?(e)
          end
        end
        model.delete_attribute(DICT,'find_scopes')
      elsif !memo
        # Files from before 3.36: groups, components and top-level geometry hidden by Tìm,
        # without opening the boards.
        model.entities.each { |e| show.call(e) if e.respond_to?(:hidden?) && e.hidden? }
        seen={};queue=model.entities.select { |e| instance?(e) }
        until queue.empty?
          e=queue.shift
          show.call(e) if e.hidden?
          next if seen[e.definition] || e.get_attribute(DICT,'part_id') || part_id(e)
          seen[e.definition]=true
          entities(e).each { |c| instance?(c) ? queue << c : (show.call(c) if label_set?(e) && c.respond_to?(:hidden?)) }
        end
      end
      count
    end
    def restore_found(model)
      hidden=find_hidden_now(model)
      @busy=true;@find_busy=true;started=false
      begin
        model.start_operation('HP LINK 3: hiện lại tất cả',true);started=true
        hidden.each { |e| e.hidden=false }
        count=hidden.length;@find_hidden=nil
        model.delete_attribute(DICT,'find_hidden_pids') if model.get_attribute(DICT,'find_hidden_pids')
        # Marks left by 3.36 and older (find_hidden on each object): only when nothing newer
        # is known, as those versions did.
        count+=unhide_marked(model) if count.zero? || model.get_attribute(DICT,'find_scopes')
        count.zero? ? model.abort_operation : model.commit_operation;started=false
        count
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false;@find_busy=false
      end
    end
  end
end
