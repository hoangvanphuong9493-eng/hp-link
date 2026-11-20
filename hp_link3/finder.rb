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
      @find_dialog=UI::HtmlDialog.new(dialog_title:'HP LINK 3 — Tìm theo ID',preferences_key:'HP_LINK3_FIND',scrollable:false,resizable:true,width:330,height:300,style:UI::HtmlDialog::STYLE_UTILITY)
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
      @find_dialog.set_on_closed { (restore_found(Sketchup.active_model) rescue nil) unless @find_keep }
      @find_dialog.show
    end
    def plain(text)
      text.to_s.unicode_normalize(:nfd).gsub(/\p{Mn}/,'').tr('đĐ','dD').downcase.strip
    end
    def part_name(e);e.name.to_s.empty? ? e.definition.name.to_s : e.name.to_s;end
    # ID of a part: the number in brackets at the head of its name (OneClick), else nil.
    def part_id(e);(m=part_name(e).match(/\[\s*([^\]]+?)\s*\]/)) ? m[1] : nil;end
    def part_matches?(e,ids,names)
      id=part_id(e)
      return true if id && ids.include?(plain(id))
      sheet=(oneclick_attribute(e,'sheet_id') rescue nil);return true if sheet && ids.include?(plain(sheet))
      text=plain(part_name(e))
      names.any? { |n| text.include?(n) }
    end
    # Paths of the matching parts (the outermost match on each branch).
    def find_paths(model,ids,names)
      found=[];queue=model.entities.select { |e| instance?(e) }.map { |e| [[e],0] }
      until queue.empty?
        path,depth=queue.shift;node=path.last
        next if depth>20 || node.get_attribute(DICT,'generated',false) || label_node?(node)
        if part_matches?(node,ids,names) then found << path
        else entities(node).each { |c| queue << [path+[c],depth+1] if instance?(c) }
        end
      end
      found
    end
    def find_parts(model,options)
      tokens=options['text'].to_s.split(/[,;]/).map { |t| plain(t.delete('[]')) }.reject(&:empty?)
      by_id=options['by_id']!=false;by_name=options['by_name']==true
      raise ArgumentError, 'Chọn Tìm theo ID hoặc Tìm theo tên.' unless by_id || by_name
      return {'restored'=>restore_found(model)} if tokens.empty?
      paths=find_paths(model,by_id ? tokens : [],by_name ? tokens : [])
      return {'count'=>0,'missing'=>tokens} if paths.empty?
      @busy=true;started=false
      begin
        model.start_operation('HP LINK 3: tìm theo ID',true);started=true
        unhide_marked(model)
        keep={};paths.each { |p| p.each { |e| keep[e]=true } }
        hide=lambda do |collection|
          collection.each do |e|
            next unless e.respond_to?(:hidden?) && !keep[e] && !e.hidden?
            e.hidden=true;e.set_attribute(DICT,'find_hidden',true)
          end
        end
        hide.call(model.entities)
        # Along each found path, the other objects of every level it passes through.
        paths.flat_map { |p| p[0..-2] }.uniq.each { |node| hide.call(entities(node)) }
        # Tags (HP LINK 3 — Tem) next to the found parts stay, with only their own tags.
        found_keys=paths.map { |p| p.map(&:persistent_id).join('/') }
        ([model.entities]+paths.flat_map { |p| p[0..-2] }.uniq.map { |n| entities(n) }).each do |collection|
          collection.select { |e| label_set?(e) }.each do |set|
            next unless set.entities.any? { |t| found_keys.include?(t.get_attribute(DICT,'board').to_s) }
            if set.get_attribute(DICT,'find_hidden',false) then set.hidden=false;set.delete_attribute(DICT,'find_hidden') end
            set.entities.each do |t|
              next if found_keys.include?(t.get_attribute(DICT,'board').to_s) || t.hidden?
              t.hidden=true;t.set_attribute(DICT,'find_hidden',true)
            end
          end
        end
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      model.selection.clear;model.selection.add(paths.map(&:first).uniq) rescue nil
      (model.active_view.zoom(paths.map(&:first).uniq) rescue nil) if model.respond_to?(:active_view)
      hits=paths.map { |p| part_id(p.last) }.compact.map { |id| plain(id) }
      names=paths.map { |p| plain(part_name(p.last)) }
      {'count'=>paths.length,'names'=>paths.first(20).map { |p| part_name(p.last) },
       'missing'=>tokens.reject { |t| hits.include?(t) || (by_name && names.any? { |n| n.include?(t) }) }}
    end
    # Shows what Tìm theo ID hid (only that). Returns how many objects came back.
    def unhide_marked(model)
      count=0;seen={};queue=model.entities.to_a
      until queue.empty?
        e=queue.shift
        if e.respond_to?(:get_attribute) && e.get_attribute(DICT,'find_hidden',false)
          e.hidden=false;e.delete_attribute(DICT,'find_hidden');count+=1
        end
        next unless instance?(e) && !seen[e.definition]
        seen[e.definition]=true;queue.concat(entities(e).to_a)
      end
      count
    end
    def restore_found(model)
      @busy=true;started=false
      begin
        model.start_operation('HP LINK 3: hiện lại tất cả',true);started=true
        count=unhide_marked(model)
        count.zero? ? model.abort_operation : model.commit_operation;started=false
        count
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
    end
  end
end
