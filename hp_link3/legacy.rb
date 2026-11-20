# encoding: UTF-8
# HP LINK 3 has its own store (DICT 'HP_LINK3', preferences 'HP_LINK3', its own config
# file and dialog storage), so nothing is shared with an HP LINK 1.x / 2.x still installed.
# A file made with an older version is moved over once, on the first HP LINK 3 command:
# every attribute of the old store goes to the new one (the old store is removed, so the
# data never exists twice) and repeated relations are dropped.
module HPLink3
  class << self
    def legacy_data?(model);!model.attribute_dictionary(LEGACY_DICT).nil?;end
    def migrate_legacy!(model)
      return nil if @busy || !legacy_data?(model)
      @busy=true;started=false;moved=0
      begin
        model.start_operation('HP LINK 3: chuyển dữ liệu HP LINK cũ',true);started=true
        move=lambda do |entity|
          old=entity.attribute_dictionary(LEGACY_DICT);next unless old
          old.each_pair { |key,value| entity.set_attribute(DICT,key,value) if entity.get_attribute(DICT,key).nil? }
          entity.attribute_dictionaries.delete(LEGACY_DICT);moved+=1
        end
        current=model.get_attribute(DICT,'records')
        old_records=model.get_attribute(LEGACY_DICT,'records')
        model.set_attribute(DICT,'records',old_records) if old_records && (current.nil? || current=='[]')
        move.call(model)
        model.entities.each(&move)
        model.definitions.each { |definition| move.call(definition);definition.entities.each(&move) }
        dropped=drop_duplicate_records!(model)
        model.commit_operation;started=false
        (@relation_presence ||= {})[model.object_id]=!records(model).empty?
        Sketchup.status_text="HP LINK 3: đã chuyển dữ liệu HP LINK cũ (#{moved} đối tượng, bỏ #{dropped} quan hệ trùng)."
        {moved:moved,dropped:dropped}
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
    end
    # One relation per id and per pair / operation (as commit_plans keeps them). The copy
    # dropped loses its contours and painted faces unless the kept relation uses them.
    def drop_duplicate_records!(model)
      data=records(model);kept=[];dropped=[];by_key={};ids={}
      rank=lambda { |r| [r['status']=='ok' ? 0 : r['status']=='suppressed' ? 1 : 2] }
      data.each_with_index.sort_by { |r,i| [rank.call(r),i] }.each do |record,_|
        key=(relation_key(record) rescue nil)
        if ids[record['id']] || (key && by_key[key])
          dropped << record
        else
          ids[record['id']]=true;by_key[key]=true if key;kept << record
        end
      end
      return 0 if dropped.empty?
      used=kept.flat_map { |r| (r['outputs'] || []).map { |ref| ref['path'] } }
      dropped.each do |record|
        next if kept.any? { |r| r['id']==record['id'] }
        (record['outputs'] || []).each do |ref|
          next if used.include?(ref['path'])
          group=(resolve(model,ref['path']).last rescue nil);group.erase! if group && group.valid?
        end
        (unpaint_banding(model,record) rescue nil)
      end
      save_records(model,data.select { |r| kept.any? { |k| k.equal?(r) } })
      dropped.length
    end
    # An HP LINK 1.x / 2.x loaded in the same SketchUp watches the same models: two plugins
    # reacting to every edit is what makes the whole machine stutter.
    def old_plugin
      return nil unless defined?(::HPLink) && ::HPLink.is_a?(Module)
      ::HPLink.const_defined?(:VERSION) ? ::HPLink::VERSION.to_s : '?'
    end
    def warn_old_plugin
      return if @old_warned || !(version=old_plugin)
      @old_warned=true
      answer=UI.messagebox("Máy đang chạy cùng lúc bản HP LINK cũ (#{version}) và HP LINK 3.\n\n"\
        "Hai bản cùng theo dõi model sẽ làm SketchUp chậm / khựng. Hãy gỡ bản cũ: Extensions → Extension Manager → "\
        "'HP LINK — liên kết gỗ' → Uninstall, rồi khởi động lại SketchUp.\n\nTắt ngay bản cũ (ngừng theo dõi model, giữ tắt cả lần mở sau)?",MB_YESNO)
      return unless answer==IDYES
      (::HPLink.detach_all rescue nil)
      (::HPLink.instance_variable_set(:@safe_mode,true) rescue nil)
      (Sketchup.write_default('HP_LINK','safe_mode',true) rescue nil)
    end
  end
end
