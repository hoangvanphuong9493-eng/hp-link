# encoding: UTF-8
# File size: slim HP LINK's own data and purge what SketchUp keeps but nothing uses.
require 'digest'
module HPLink3
  TEMPLATE_DROP=%w[raw note source].freeze
  class << self
    # Old records kept the whole feature list as signature; a digest of the same text compares equal.
    def compact_signature(text);text.is_a?(String) && text.length>64 ? Digest::SHA256.hexdigest(text) : text;end
    # A relation keeps what generation reads from its template: each field's key and value
    # (the labels, kinds and choices are for the settings screen, kept in the config).
    def slim_template(t)
      return t unless t.is_a?(Hash)
      slim=t.reject { |k,_| TEMPLATE_DROP.include?(k) }
      slim['fields']=slim['fields'].map { |f| f.is_a?(Hash) ? f.slice('key','value') : f } if slim['fields'].is_a?(Array)
      slim
    end
    def slim_record!(record)
      record['template']=slim_template(record['template']) if record['template']
      record['catalog']=record['catalog'].map { |t| slim_template(t) } if record['catalog'].is_a?(Array)
      record['signature']=compact_signature(record['signature']) if record['signature']
      record
    end
    def geometry_count(model);model.entities.length+model.definitions.sum { |d| d.image? ? 0 : d.entities.length };end
    def reduce_file_size
      model=Sketchup.active_model
      prompts=['Dọn phần thừa của HP LINK (không đụng vật liệu / component OneClick)','Rút gọn dữ liệu HP LINK','Xóa quan hệ mồ côi (cả hai tấm đã bị xóa)']
      answer=UI.inputbox(prompts,%w[Có Có Có],%w[Có|Không Có|Không Có|Không],'HP LINK — Giảm dung lượng file');return unless answer
      purge,slim,orphans=answer.map { |a| a=='Có' }
      # Cabinets that only moved or were grouped into a room are found again before judging orphans.
      update(model,true) if orphans
      before={entities:geometry_count(model),definitions:model.definitions.length,materials:model.materials.length}
      slimmed=0;dropped=0
      @busy=true;started=false
      begin
        model.start_operation('HP LINK: giảm dung lượng file',true);started=true
        if orphans
          data=records(model)
          keep=data.reject { |r| %w[a b].none? { |o| (read_panel(resolve(model,r[o])) rescue nil) } && !(recover_record!(model,JSON.parse(JSON.generate(r)),{assignments:{}}) rescue false) }
          dropped=data.length-keep.length
          if dropped>0
            # Their contours and painted band faces go too, wherever they are now.
            gone=(data-keep).map { |r| r['id'] }
            walk=lambda do |ents|
              ents.to_a.each do |e|
                if instance?(e)
                  if e.get_attribute(DICT,'generated',false) && gone.include?(e.get_attribute(DICT,'relation_id')) then e.erase!
                  else walk.call(entities(e)) end
                elsif e.is_a?(Sketchup::Face) && gone.include?(e.get_attribute(DICT,'band_relation'))
                  previous=e.get_attribute(DICT,'band_prev_material')
                  e.material=previous.to_s.empty? ? nil : model.materials[previous]
                  ONECLICK_EDGE_KEYS.each { |k| e.delete_attribute('fuji_dict',k) } if e.get_attribute(DICT,'band_wrote_oneclick')
                  %w[band_relation band_prev_material band_wrote_oneclick].each { |k| e.delete_attribute(DICT,k) }
                end
              end
            end
            walk.call(model.entities)
            save_records(model,keep)
          end
        end
        if slim
          old=model.get_attribute(DICT,'records','[]').bytesize
          save_records(model,records(model))
          slimmed=old-model.get_attribute(DICT,'records','[]').bytesize
        end
        # Band faces left painted by relations that no longer exist.
        swept=sweep_band_faces(model)
        if purge
          # Only HP LINK's own leftovers: unused definitions of old contour groups. Materials,
          # styles and other components may be OneClick's library (used by its property
          # panel even when nothing in the model uses them yet) and are never purged.
          leftovers=model.definitions.select do |d|
            !d.image? && d.instances.empty? && d.entities.any? { |e| e.get_attribute(DICT,'relation_id') }
          end
          leftovers.each { |d| (model.definitions.remove(d) rescue nil) }
          # Tag characters / words: copies from other files merged, unused ones dropped.
          merge_label_definitions(model)
          model.definitions.select { |d| d.name.start_with?('HP_LINK3_') && d.instances.empty? }.each { |d| (model.definitions.remove(d) rescue nil) }
        end
        model.commit_operation;started=false
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      after={entities:geometry_count(model),definitions:model.definitions.length,materials:model.materials.length}
      text="Đã giảm: #{before[:entities]-after[:entities]} đối tượng hình học, #{before[:definitions]-after[:definitions]} component, "\
           "#{before[:materials]-after[:materials]} vật liệu, #{dropped} quan hệ mồ côi, #{swept} mặt dán cạnh sót"\
           "#{slim ? ", #{(slimmed/1024.0).round} KB dữ liệu HP LINK" : ''}. Lưu file (Ctrl+S) để thấy dung lượng mới."
      # Big texture images weigh the file most and cannot be shrunk safely from a plugin.
      big=model.materials.to_a.filter_map do |mat|
        tex=mat.respond_to?(:texture) && mat.texture;next unless tex && tex.respond_to?(:image_width)
        w=tex.image_width.to_i;h=tex.image_height.to_i;"#{mat.display_name rescue mat.name} (#{w}×#{h})" if w*h>1600*1600
      end
      text+="\nẢnh vật liệu lớn (nặng file nhất): #{big.join(', ')} — thay bằng ảnh nhỏ hơn (khoảng 1024 px) trong Materials → Edit → Texture." unless big.empty?
      result(text)
    end
  end
end
