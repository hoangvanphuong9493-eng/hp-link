# encoding: UTF-8
require 'json'
module HPLink3
  module Audit
    module_function
    def export
      model=Sketchup.active_model;selected=model.selection.to_a
      raise ArgumentError, 'Chọn một cụm tủ hoặc vài tấm cần khảo sát.' if selected.empty?
      out={'schema'=>'hp-link-audit/1','sketchup_version'=>Sketchup.version,'scope'=>'selection','complete'=>true,'items'=>[],'limits'=>{'max_instances'=>5000,'max_depth'=>20},'warnings'=>[]}
      queue=selected.map { |e| [e,(model.active_path || []),0] }
      until queue.empty?
        entity,path,depth=queue.shift
        next unless HPLink3.instance?(entity)
        if out['items'].length>=5000 || depth>20
          out['complete']=false;out['warnings'] << 'Đạt giới hạn khảo sát; báo cáo chưa bao phủ toàn bộ vùng chọn';break
        end
        next if entity.get_attribute(HPLink3::DICT,'generated',false)
        path=path+[entity];child=HPLink3.entities(entity);world=path.inject(Geom::Transformation.new) { |t,node| t*node.transformation }
        faces=child.grep(Sketchup::Face);edges=child.grep(Sketchup::Edge)
        entry={'instance_path'=>path.map(&:persistent_id),'name'=>entity.name.to_s,'definition_name'=>entity.definition.name.to_s,'tag'=>entity.layer.name.to_s,'world_transform'=>world.to_a,'face_count'=>faces.length,'edge_count'=>edges.length,'dictionary_keys'=>{},'circles'=>[]}
        [entity,entity.definition].each_with_index do |holder,i|
          next unless holder.attribute_dictionaries
          holder.attribute_dictionaries.each do |dict|
            # Record schema names only; never export auth/session values or arbitrary attribute contents.
            next if dict.name.match?(/auth|session|token|license|secret/i)
            entry['dictionary_keys'][(i==0 ? 'instance:' : 'definition:')+dict.name]=dict.keys.map(&:to_s)
          end
        end
        edges.map(&:curve).compact.uniq.grep(Sketchup::ArcCurve).each do |curve|
          center=curve.center.transform(world)
          x=curve.xaxis.transform(world);y=curve.yaxis.transform(world)
          closed=curve.respond_to?(:circular?) ? curve.circular? : ((curve.end_angle-curve.start_angle).abs-2*Math::PI).abs<1.0e-5
          entry['circles'] << {'center_mm'=>HPLink3.mm_point(center),'local_radius_mm'=>curve.radius.to_f*25.4,'world_x_radius_mm'=>curve.radius.to_f*25.4*x.length,'world_y_radius_mm'=>curve.radius.to_f*25.4*y.length,'closed'=>closed}
        end
        begin
          panel=HPLink3.read_panel(path);entry['panel_envelope_mm']={'center'=>panel[:center],'axes'=>panel[:axes],'sizes'=>panel[:sizes],'thickness'=>panel[:thickness]}
        rescue StandardError => e
          entry['panel_rejection']=e.message
        end
        out['items'] << entry
        child.each { |e| queue << [e,path,depth+1] if HPLink3.instance?(e) }
      end
      out['warnings'].uniq!
      file=UI.savepanel('Lưu báo cáo khảo sát HP LINK',nil,'HP_LINK_model_audit.json');return unless file
      File.write(file,JSON.pretty_generate(out))
      HPLink3.result("Khảo sát #{out['items'].length} instance. Đầy đủ vùng chọn: #{out['complete']}. Chỉ đọc model; chưa xác định quyền sở hữu lỗ hay adapter OneClick.")
    end
  end
end
module HPLink3
  module Audit
    SECRET=/auth|session|token|license|secret|password/i
    module_function
    def value(v)
      case v
      when String then v.length>4000 ? v[0,4000]+'…' : v
      when Numeric,TrueClass,FalseClass,NilClass then v.is_a?(Float) ? v.round(6) : v
      when Array then v.first(200).map { |x| value(x) }
      when Hash then v.first(200).to_h { |k,x| [k.to_s,value(x)] }
      else v.respond_to?(:to_a) ? value(v.to_a) : v.to_s[0,200]
      end
    end
    def dicts(entity)
      return {} unless entity.respond_to?(:attribute_dictionaries) && entity.attribute_dictionaries
      # SketchUp's AttributeDictionary#each_pair needs a block; read keys explicitly.
      out={}
      entity.attribute_dictionaries.each do |dict|
        next if dict.name.match?(SECRET)
        row={}
        dict.keys.each do |k|
          next if k.to_s.match?(SECRET) || (dict.name=='fuji_dict' && k.to_s=='model')
          row[k.to_s]=value(dict[k])
        end
        out[dict.name]=row
      end
      out
    end
    def mm(point);point.to_a.map { |c| (c.to_f*25.4).round(4) };end
    def material(m);m ? {'name'=>m.name,'color'=>m.color.to_a} : nil;end
    def geometry(collection,budget)
      out={'faces'=>[],'edges'=>[],'other'=>[]}
      collection.each do |e|
        break if budget[0]<=0
        budget[0]-=1
        case e
        when Sketchup::Face
          out['faces'] << {'pid'=>e.persistent_id,'layer'=>e.layer.name,'material'=>material(e.material),'back_material'=>material(e.back_material),
            'normal'=>e.normal.to_a.map { |c| c.round(6) },'outer'=>e.outer_loop.vertices.map { |v| mm(v.position) },'loops'=>e.loops.length,'attributes'=>dicts(e)}
        when Sketchup::Edge
          row={'pid'=>e.persistent_id,'layer'=>e.layer.name,'material'=>material(e.material),'start'=>mm(e.start.position),'end'=>mm(e.end.position),
            'soft'=>e.soft?,'smooth'=>e.smooth?,'hidden'=>e.hidden?,'attributes'=>dicts(e)}
          if (curve=e.curve)
            row['curve']={'id'=>curve.object_id,'type'=>curve.class.name,'edges'=>curve.edges.length}
            row['curve'].merge!('center'=>mm(curve.center),'radius_mm'=>(curve.radius.to_f*25.4).round(4),'normal'=>curve.normal.to_a.map { |c| c.round(6) },
              'start_angle'=>curve.start_angle.round(6),'end_angle'=>curve.end_angle.round(6)) if curve.is_a?(Sketchup::ArcCurve)
          end
          out['edges'] << row
        when Sketchup::Group,Sketchup::ComponentInstance
          next
        else
          row={'type'=>e.class.name,'layer'=>(e.layer.name rescue nil),'attributes'=>dicts(e)}
          row['position']=mm(e.position) if e.respond_to?(:position)
          row['text']=e.text.to_s[0,200] if e.respond_to?(:text)
          out['other'] << row
        end
      end
      out
    end
    # Full dump of how OneClick stores its joints, so HP LINK can write the same records.
    # Select a cabinet linked by OneClick (cam, dowel, dogbone, groove, edge banding, hinge).
    def export_oneclick
      model=Sketchup.active_model;selected=model.selection.select { |e| HPLink3.instance?(e) }
      raise ArgumentError, 'Chọn một tủ đã tạo liên kết bằng OneClick (có cam, mộng, rãnh hậu, dán cạnh, bản lề).' if selected.empty?
      out={'schema'=>'hp-link-oneclick-audit/1','sketchup_version'=>Sketchup.version,'hp_link'=>HPLink3::VERSION,'units'=>'mm, local to the parent instance',
           'layers'=>model.layers.to_a.map { |l| {'name'=>l.name,'color'=>(l.color.to_a rescue nil),'visible'=>l.visible?} },
           'materials'=>model.materials.to_a.map { |m| material(m) },'nodes'=>[],'complete'=>true,
           'hp_relations'=>(HPLink3.records(model) rescue []).map { |r| {'id'=>r['id'],'operation'=>r['operation'],'template'=>(r['template'] || {})['name'],
             'status'=>r['status'],'error'=>r['error'],'suppressed_reason'=>r['suppressed_reason'],'anchor_error'=>r['anchor_error'],'anchored'=>!!r['anchors'],
             'a'=>r['a'],'b'=>r['b'],'outputs'=>(r['outputs'] || []).length,'mode'=>r.dig('workflow','mode'),'rule_key'=>r.dig('workflow','rule_key')} }}
      budget=[200_000];queue=selected.map { |e| [e,(model.active_path || []),false] }
      until queue.empty?
        entity,parents,inside_fitting=queue.shift
        if out['nodes'].length>=20_000 || parents.length>25 || budget[0]<=0
          out['complete']=false;break
        end
        path=parents+[entity];child=HPLink3.entities(entity)
        own=dicts(entity);definition=dicts(entity.definition)
        fitting=inside_fitting || own.dig('fuji_dict','type') || definition.dig('fuji_dict','type') || entity.layer.name.match?(/fuji|oneclick|abf/i)
        panel=own.dig('fuji_dict','sheet_id') || definition.dig('fuji_dict','sheet_id')
        node={'path'=>path.map(&:persistent_id),'type'=>entity.class.name,'name'=>entity.name.to_s,'definition'=>entity.definition.name.to_s,
              'layer'=>entity.layer.name,'material'=>material(entity.material),'transform'=>entity.transformation.to_a.map { |c| c.round(6) },
              'origin_mm'=>mm(entity.transformation.origin),'attributes'=>own,'definition_attributes'=>definition,'role'=>fitting ? 'fitting' : panel ? 'panel' : 'container'}
        if fitting
          node['geometry']=geometry(child,budget)
        elsif panel
          # Panels: keep only faces/edges that carry attributes (banding, edging_index, origin…).
          geo=geometry(child,budget)
          node['geometry']={'faces'=>geo['faces'].reject { |f| f['attributes'].empty? },'edges'=>geo['edges'].reject { |e| e['attributes'].empty? },
            'face_count'=>geo['faces'].length,'edge_count'=>geo['edges'].length,'bounds_mm'=>[mm(entity.definition.bounds.min),mm(entity.definition.bounds.max)]}
        end
        out['nodes'] << node
        child.each { |e| queue << [e,path,fitting] if HPLink3.instance?(e) }
      end
      file=UI.savepanel('Lưu khảo sát OneClick',nil,'HP_LINK_oneclick_audit.json');return unless file
      File.write(file,JSON.pretty_generate(out))
      fittings=out['nodes'].count { |n| n['role']=='fitting' }
      HPLink3.result("Đã khảo sát #{out['nodes'].length} đối tượng (#{fittings} liên kết OneClick). Gửi file #{File.basename(file)} để HP LINK làm theo đúng định dạng.")
    end
  end
end
