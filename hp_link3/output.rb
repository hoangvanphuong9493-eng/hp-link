# encoding: UTF-8
require 'digest'
# Non-destructive, panel-owned contours. Board geometry is never cut; banded side faces
# are only painted (and optionally tagged) and restored when the relation goes away.
module HPLink3
  OUTPUT_FORMAT='panel-layer-contours/8'.freeze
  class << self
    def owned_output?(entity,record)
      instance?(entity) && entity.get_attribute(DICT,'generated',false) && entity.get_attribute(DICT,'relation_id')==record['id']
    end
    def legacy_output(model,record)
      id=record['output_pid'];return nil unless id
      model.entities.find { |e| e.persistent_id==id && owned_output?(e,record) }
    end
    def find_output(model,record);legacy_output(model,record);end
    def output_groups(model,record)
      return [legacy_output(model,record)].compact unless record['outputs']
      record['outputs'].filter_map do |ref|
        begin
          group=resolve(model,ref.fetch('path')).last
          group if owned_output?(group,record)
        rescue ArgumentError
          nil
        end
      end
    end
    def panel_outputs(model,record)
      %w[a b].uniq { |owner| record[owner] }.flat_map do |owner|
        begin
          entities(resolve(model,record.fetch(owner)).last).select { |e| owned_output?(e,record) }
        rescue ArgumentError
          []
        end
      end
    end
    def check_output_access!(model,record)
      old=(panel_outputs(model,record)+output_groups(model,record)+[legacy_output(model,record)]).compact.uniq
      raise ArgumentError, 'Thoát chỉnh sửa group liên kết HP LINK trước khi cập nhật.' if (model.active_path || []).any? { |e| old.include?(e) }
      old
    end
    def output_fingerprint(group)
      return nil unless group && group.valid?
      # A 32-character digest: storing every edge of every contour made the relation data
      # ~12 KB per joint (MBs per project), read and written on every Cập nhật.
      fingerprint_digest(JSON.generate([group.transformation.to_a,group.layer.name,group.get_attribute(DICT,'feature'),
        entities(group).grep(Sketchup::Edge).map { |edge| [edge.layer.name,edge.start.position.to_a,edge.end.position.to_a] }]))
    end
    def fingerprint_digest(text)
      require 'digest';text.nil? ? nil : Digest::MD5.hexdigest(text)
    end
    # Fingerprints saved by older versions hold the whole text: compared through its digest,
    # so nothing is redrawn when the file is opened in this version.
    def stored_fingerprint(record)
      (record['output_fingerprint'] || []).map { |pid,fp| [pid,fp.is_a?(String) && !fp.match?(/\A\h{32}\z/) ? fingerprint_digest(fp) : fp] }
    end
    def record_output_fingerprint(model,record)
      output_groups(model,record).map { |group| [group.persistent_id,output_fingerprint(group)] }
    end
    def output_changed?(model,record)
      return true unless record['output_format']==OUTPUT_FORMAT
      output_groups(model,record).length!=record.fetch('outputs',[]).length ||
        panel_outputs(model,record).length!=record.fetch('outputs',[]).length ||
        record_output_fingerprint(model,record)!=stored_fingerprint(record) ||
        (record.fetch('operation',Operations.kind(record['template']))=='edge_banding' && record['status']=='ok' &&
         band_face_count(model,record)!=record['band_faces'].to_i)
    end
    def assert_no_output_duplicates!(model,record)
      if record['outputs']
        %w[a b].each do |owner|
          expected=record['outputs'].select { |ref| ref['owner']==owner }.map { |ref| ref['path'].last }
          actual=entities(resolve(model,record[owner]).last).select { |e| owned_output?(e,record) }
          extras=actual.reject { |g| expected.include?(g.persistent_id) }
          if !extras.empty? && actual.any? { |g| expected.include?(g.persistent_id) }
            raise ArgumentError, 'Có bản sao biên dạng trùng quan hệ HP LINK; xóa bản sao trước khi cập nhật.'
          end
        end
      else
        count=model.entities.count { |e| owned_output?(e,record) }
        raise ArgumentError, 'Có bản sao đầu ra RC cũ trùng ID; xóa bản sao trước khi cập nhật.' if count>1
      end
    end
    # make_unique can change descendant persistent IDs. Temporary instance tokens let
    # us remap exact occurrence paths without matching by names or entity ordering.
    def unique_occurrence!(model,prefix,slots)
      node=resolve(model,prefix).last
      raise ArgumentError, 'Thoát chế độ sửa cụm/tấm trước khi tách bản sao dùng chung.' if (model.active_path || []).include?(node)
      key='path_remap_'+SecureRandom.uuid;stamped=[];cloned=[];replacements={}
      relevant=slots.select { |path| path.length>prefix.length && path.first(prefix.length)==prefix }.map(&:dup)
      begin
        relevant.each do |path|
          resolve(model,path)[prefix.length..-1].each do |entity|
            next if stamped.include?(entity)
            entity.set_attribute(DICT,key,entity.persistent_id);stamped << entity
          end
        end
        node.make_unique
        relevant.each do |old|
          path=prefix.dup;collection=entities(node)
          old[prefix.length..-1].each do |old_id|
            entity=collection.find { |e| instance?(e) && e.get_attribute(DICT,key)==old_id }
            raise ArgumentError, 'Không ánh xạ được đường dẫn sau Make Unique; đã hủy lượt tạo.' unless entity
            cloned << entity;path << entity.persistent_id;collection=entities(entity)
          end
          replacements[old]=path
        end
        slots.each { |path| path.replace(replacements.fetch(path,path)) }
      ensure
        (stamped+cloned).uniq.each { |e| e.delete_attribute(DICT,key) if e.valid? }
      end
    end
    def isolate_sources!(model,data,pending=[],role_maps=[])
      all=data+pending
      role_paths=role_maps.flat_map(&:keys).uniq.each_with_object({}) do |key,h|
        h[key]=key.split('/').map { |id| Integer(id) } if key.match?(/\A\d+(\/\d+)*\z/)
      end
      # Keep all array objects: distinct records may carry equal paths.
      # The cabinet a rule-set relation belongs to moves with its boards: left on the old ids,
      # the next Cập nhật found that cabinet in a copy of the room and moved the links there.
      slots=all.flat_map { |r| [r['a'],r['b'],(r['workflow'] || {})['cabinet']]+(r['outputs'] || []).map { |ref| ref['path'] } }.compact+role_paths.values
      slots.select! do |path|
        begin;resolve(model,path);true;rescue ArgumentError;false;end
      end
      pending.flat_map { |r| [r.fetch('a'),r.fetch('b')] }.each do |path|
        begin;resolve(model,path);rescue ArgumentError;next;end
        path.length.times do |i|
          prefix=path.first(i+1);node=resolve(model,prefix).last
          raise ArgumentError, 'Tấm hoặc cụm chứa tấm đang bị khóa.' if node.locked?
          unique_occurrence!(model,prefix,slots) if node.definition.instances.length>1
        end
      end
      role_maps.each do |roles|
        values=roles.to_a;roles.clear
        values.each { |key,value| roles[(role_paths[key] || key).is_a?(Array) ? role_paths[key].join('/') : key]=value }
      end
    end
    def purge_copied_outputs!(model,data,pending)
      pending.flat_map { |r| [r['a'],r['b']] }.uniq.each do |path|
        entities(resolve(model,path).last).select { |e| instance?(e) && e.get_attribute(DICT,'generated',false) }.each do |group|
          id=group.get_attribute(DICT,'relation_id')
          belongs=data.any? { |r| r['id']==id && [r['a'],r['b']].include?(path) }
          group.erase! unless belongs
        end
      end
    end
    def contour_frame(feature)
      n=Core.unit(feature.fetch('normal'))
      if feature['kind']=='circle'
        origin=feature.fetch('center');u=Core.unit(Core.cross(n,n[0].abs<0.8 ? [1,0,0] : [0,1,0]))
      else
        points=feature.fetch('points');origin=points.first;u=Core.unit(Core.sub(points[1],origin))
      end
      v=Core.cross(n,u)
      Geom::Transformation.axes(su_point(origin),Geom::Vector3d.new(u),Geom::Vector3d.new(v),Geom::Vector3d.new(n))
    end
    def render_output(model,record,features)
      old=check_output_access!(model,record);refs=[];cache={};native=native_output?(record)
      sided=features.select { |f| oneclick_type(f)=='chot_side' }.map { |f| f['station'] }
      add=lambda do |group,path,feature|
        group.set_attribute(DICT,'feature',JSON.generate(feature))
        refs << {'owner'=>feature['owner'],'path'=>path+[group.persistent_id]}
      end
      features.each do |feature|
        # OneClick edge banding is the painted side face with its fuji_dict keys
        # (paint_banding); an extra outline group per edge only weighs the file down.
        next if native && feature['cut_type']=='edge_banding'
        type=native ? oneclick_type(feature) : nil
        group,panel,path=new_output_group(model,record,feature,cache)
        if type
          build_native(model,group,panel,feature,type)
          oneclick_record!(model,group,record,feature,cache,type)
          add.call(group,path,feature)
          # OneClick pairs every chot_cam with a chot_side on board A, even without a side bore.
          if type=='chot_cam' && !sided.include?(feature['station'])
            sided << feature['station']
            marker=feature.merge('owner'=>feature['owner']=='b' ? 'a' : 'b','name'=>'Chốt cạnh (đánh dấu)','marker'=>true)
            g,p,mpath=new_output_group(model,record,marker,cache)
            build_native(model,g,p,marker,'chot_side');oneclick_record!(model,g,record,marker,cache,'chot_side')
            add.call(g,mpath,marker)
          end
          letter=hinge_letter(record,feature)
          if type=='hinge35' && HINGE_MARKS.key?(letter)
            mark=feature.merge('name'=>"Dấu bản lề #{letter}",'mark'=>true,'hinge_type'=>letter)
            g,p,mpath=new_output_group(model,record,mark,cache)
            hinge_mark(model,g,p,mark);oneclick_record!(model,g,record,mark,cache,'tool_path')
            add.call(g,mpath,mark)
          end
          next
        end
        frame=contour_frame(feature)
        # Cancel every ancestor scale/mirror before creating true ArcCurves in a
        # rigid feature frame. The circle remains round in model millimetres.
        group.transformation=panel.fetch(:world).inverse*frame
        layer=output_layer(model,feature.fetch('layer'))
        group.layer=layer
        if feature['kind']=='circle'
          edges=group.entities.add_circle(Geom::Point3d.new(0,0,0),Geom::Vector3d.new(0,0,1),feature.fetch('diameter')/2.0/25.4,feature.fetch('segments',96))
        elsif feature['kind']=='holes'
          edges=feature.fetch('points').flat_map { |p| group.entities.add_circle(su_point(p).transform(frame.inverse),Geom::Vector3d.new(0,0,1),feature.fetch('diameter')/2.0/25.4,24) }
        elsif feature['stock_extension_mm']
          edges=male_tab(group,feature,frame)
        else
          points=feature.fetch('points').map { |p| su_point(p).transform(frame.inverse) }
          edges=group.entities.add_curve(points+[points.first])
          fill_profile(model,group,feature,points,frame,panel) if %w[groove female].include?(feature['layer_role'])
        end
        raise 'Không tạo được biên dạng liên kết' if edges.nil? || edges.empty?
        edges.each { |edge| edge.layer=layer;edge.set_attribute(DICT,'relation_id',record['id']) }
        if feature['cut_type']=='edge_banding' && (color=band_material(model,feature['color']))
          group.material=color;edges.each { |edge| edge.material=color }
        end
        add.call(group,path,feature)
      end
      old.each { |group| group.erase! if group.valid? }
      paint_banding(model,record,features)
      record.delete('output_pid');record['outputs']=refs;record['output_format']=OUTPUT_FORMAT
      record['output_fingerprint']=record_output_fingerprint(model,record)
    end
    # Tag colours as in the OneClick models (Layer_*/material.xml), plus HP's own tags.
    LAYER_COLORS={'Fuji Groove'=>[0,153,135],'Fuji_dogbone_male'=>[204,84,0],'Fuji_dogbone_female'=>[153,153,204],
      'OneClick_edge_banding'=>[119,119,153],'Fuji_miscellaneous'=>[204,102,0],'Fuji_label'=>[255,135,170],'HP_CAM'=>[37,99,235],'HP_CHOT'=>[22,163,74],'HP_BANLE'=>[190,24,93]}.freeze
    def output_layer(model,name)
      layer=model.layers[name]
      return layer if layer
      layer=model.layers.add(name)
      rgb=LAYER_COLORS[name] || LAYER_COLORS.find { |key,_| name.start_with?(key) }&.last
      layer.color=Sketchup::Color.new(*rgb) if rgb && layer.respond_to?(:color=)
      layer
    end
    def role_color(model,feature)
      band_material(model,feature['color']) || begin
        rgb=LAYER_COLORS[feature['layer'].to_s];name="HP #{feature['layer']}"
        rgb && (model.materials[name] || model.materials.add(name).tap { |m| m.color=Sketchup::Color.new(*rgb) })
      end
    end
    # Male dogbone tab as a real solid sticking out of the board edge (OneClick shows a box).
    def male_tab(group,feature,frame)
      points=feature.fetch('points').map { |p| su_point(p).transform(frame.inverse) }
      face=group.entities.add_face(points)
      raise 'Không tạo được mộng dương' unless face
      depth=feature.fetch('depth')/25.4
      face.pushpull(face.normal.z>0 ? depth : -depth)
      color=role_color(group.model,feature)
      group.material=color if color
      group.entities.grep(Sketchup::Edge)
    end
    # Groove / female pocket: coloured face lifted 0.1 mm off the board so it never flickers.
    def fill_profile(model,group,feature,points,frame,panel)
      face=group.entities.add_face(points);return unless face
      color=role_color(model,feature)
      if color
        face.material=color;face.back_material=color
      end
      group.transformation=panel.fetch(:world).inverse*frame*Geom::Transformation.translation(Geom::Vector3d.new(0,0,-0.1/25.4))
    end
    # ---- OneClick native output (matches HP_LINK_oneclick_audit of a OneClick cabinet) ----
    NATIVE_LAYERS={'oc_cam'=>'Fuji_miscellaneous','chot_cam'=>'Fuji_miscellaneous','chot_side'=>'Fuji_miscellaneous','hinge35'=>'Fuji_miscellaneous',
      'hinge31'=>'Fuji_miscellaneous','tool_path'=>'Fuji_miscellaneous','dogbone_female'=>'Fuji_dogbone_female','dogbone_male'=>'Fuji_dogbone_male','chanel'=>'Fuji Groove'}.freeze
    # Hinge marks engraved in the cup, in cup-frame millimetres (A and B as read from OneClick).
    HINGE_MARKS={
      'A'=>[[[-6.69,-7.433],[-3.568,-0.446]],[[0.0,7.433],[3.568,-0.446]],[[-3.568,-0.446],[0.0,7.433]],[[3.568,-0.446],[6.69,-7.433]],[[-3.568,-0.446],[3.568,-0.446]]],
      'B'=>[[[6.247,-7.809],[6.247,0.0]],[[6.247,7.809],[-2.499,7.809]],[[-2.499,7.809],[-6.247,4.217]],[[-6.247,4.217],[-2.499,0.0]],[[6.247,0.0],[6.247,7.809]],
            [[-2.499,0.0],[6.247,0.0]],[[6.247,0.0],[-2.811,0.0]],[[-2.811,0.0],[-6.559,-3.904]],[[-6.559,-3.904],[-2.811,-7.809]],[[-2.811,-7.809],[6.247,-7.809]]],
      # C drawn in the same mirrored cup frame as OneClick's B (open towards -x), same 15.6 mm height.
      'C'=>[[[-5.822,5.014],[-1.967,7.534]],[[-1.967,7.534],[2.599,7.33]],[[2.599,7.33],[6.226,4.474]],[[6.226,4.474],[7.6,0.0]],[[7.6,0.0],[6.226,-4.474]],[[6.226,-4.474],[2.599,-7.33]],[[2.599,-7.33],[-1.967,-7.534]],[[-1.967,-7.534],[-5.822,-5.014]]]
    }.freeze
    # Mark follows the template the user chose (BẢN LỀ A / B / C); geometry only as fallback.
    def hinge_letter(record,feature)
      name=feature_template(record,feature)['name'].to_s.strip.upcase
      letter=name[/\s([ABC])\z/,1]
      letter || feature['hinge_type']
    end
    def native_output?(record)
      (record['production_settings'] || {}).fetch('output_oneclick_format',1).to_f>0
    end
    def mm_vector(v);Geom::Vector3d.new(v.map(&:to_f));end
    def local_point(xy,z=0);Geom::Point3d.new(xy[0]/25.4,xy[1]/25.4,z/25.4);end
    def perpendicular(z)
      Core.unit(Core.cross(z,z[0].abs<0.8 ? [1.0,0,0] : [0,1.0,0]))
    end
    def set_frame(group,panel,origin,x,y,z)
      group.transformation=panel.fetch(:world).inverse*Geom::Transformation.axes(su_point(origin),mm_vector(x),mm_vector(y),mm_vector(z))
    end
    def native_circle(group,radius_mm)
      group.entities.add_circle(Geom::Point3d.new(0,0,0),Geom::Vector3d.new(0,0,1),radius_mm/25.4,24)
    end
    # Origin and axes (model mm) of a OneClick fitting group, as read from OneClick models.
    def native_frame(type,feature)
      case type
      when 'hinge31'
        # Frame of the cup it belongs to (OneClick: one object per cup, both holes in it).
        z=Core.mul(Core.unit(feature.fetch('normal')),-1);y=Core.unit(feature.fetch('hinge_axis'))
        [feature.fetch('center'),Core.cross(y,z),y,z]
      when 'oc_cam','chot_cam','hinge35','chot_side'
        normal=Core.unit(feature.fetch('normal'))
        # Z is the outward normal of the drilled face; the chot_side marker sits on A's
        # edge where the bolt leaves it (same point as chot_cam, facing B).
        z=type=='chot_side' && feature['marker'] ? normal : Core.mul(normal,-1)
        y=type=='hinge35' && feature['hinge_axis'] ? Core.unit(feature['hinge_axis']) : perpendicular(z)
        [feature.fetch('center'),Core.cross(y,z),y,z]
      when 'dogbone_female'
        nominal=feature.fetch('verification_points')
        center=Core.mul(nominal.inject([0,0,0]) { |s,p| Core.add(s,p) },1.0/nominal.length)
        y=Core.unit(Core.sub(nominal[1],nominal[0]));z=Core.mul(Core.unit(feature.fetch('normal')),-1)
        [center,Core.cross(y,z),y,z]
      when 'dogbone_male'
        pts=feature.fetch('points')
        z=Core.unit(feature.fetch('normal'));y=Core.mul(Core.unit(Core.sub(pts[2],pts[1])),-1)
        [Core.mul(Core.add(pts[0],pts[1]),0.5),Core.cross(y,z),y,z]
      end
    end
    def build_native(model,group,panel,feature,type)
      group.layer=output_layer(model,NATIVE_LAYERS.fetch(type))
      case type
      when 'oc_cam','chot_cam','hinge35','chot_side'
        set_frame(group,panel,*native_frame(type,feature))
        if feature['marker']
          # OneClick keeps the group alive with a near-zero edge; a cpoint shows as a cross.
          group.entities.add_line(Geom::Point3d.new(0,0,0),Geom::Point3d.new(0,0,0.002))
        else
          native_circle(group,feature.fetch('diameter')/2.0)
        end
        if type=='hinge35'
          direction=group.entities.add_group
          line=direction.entities.add_line(Geom::Point3d.new(0,-0.5/25.4,0),Geom::Point3d.new(0,0.5/25.4,0))
          line.set_attribute('fuji_dict','direction_line',true)
        end
      when 'hinge31'
        frame=native_frame(type,feature);set_frame(group,panel,*frame)
        origin,x,y=frame
        feature.fetch('points').each do |p|
          d=Core.sub(p,origin);local=Geom::Point3d.new(Core.dot(d,x)/25.4,Core.dot(d,y)/25.4,0)
          group.entities.add_circle(local,Geom::Vector3d.new(0,0,1),feature.fetch('diameter')/2.0/25.4,24)
        end
      when 'dogbone_female'
        set_frame(group,panel,*native_frame(type,feature))
        w=feature.fetch('nominal_width')/2.0;l=feature.fetch('nominal_length')/2.0;m=w-feature.fetch('tool_diameter',5).to_f/2
        [[[-w,-l],[-m,-l],%w[dogbone_edge]],[[w,-l],[w,l],%w[dogbone_edge dogbone_edge2]],[[w,l],[m,l],%w[dogbone_edge]],
         [[-w,l],[-w,-l],%w[dogbone_edge dogbone_edge1]],[[-m,-l],[m,-l],%w[dogbone_edge]],[[-m,l],[-w,l],%w[dogbone_edge]],
         [[-m,-l],[-m,l],%w[dogbone_mark dogbone_mark1]],[[m,-l],[w,-l],%w[dogbone_edge]],[[m,l],[-m,l],%w[dogbone_edge]],
         [[m,-l],[m,l],%w[dogbone_mark dogbone_mark2]]].each do |a,b,keys|
          edge=group.entities.add_line(local_point(a),local_point(b))
          keys.each { |key| edge.set_attribute('fuji_dict',key,true) } if edge
        end
      when 'dogbone_male'
        pts=feature.fetch('points')
        tab=Core.length(Core.sub(pts[1],pts[0]));height=Core.length(Core.sub(pts[2],pts[1]));thick=feature.fetch('depth')
        set_frame(group,panel,*native_frame(type,feature))
        face=group.entities.add_face([[-tab/2,0],[tab/2,0],[tab/2,-height],[-tab/2,-height]].map { |p| local_point(p) })
        raise 'Không tạo được mộng dương' unless face
        face.pushpull(face.normal.z>0 ? thick/25.4 : -thick/25.4)
        group.entities.grep(Sketchup::Edge).each do |edge|
          a=edge.start.position;b=edge.end.position
          flat=(a.z-b.z).abs<1.0e-6;base=a.y.abs<1.0e-6 && b.y.abs<1.0e-6
          edge.set_attribute('fuji_dict','dogbone_male_edge',true) if flat && !base
        end
      when 'chanel'
        group.transformation=Geom::Transformation.new
        inverse=panel.fetch(:world).inverse
        face=group.entities.add_face(feature.fetch('points').map { |p| su_point(p).transform(inverse) })
        raise 'Không tạo được rãnh' unless face
        outward=mm_vector(Core.mul(feature.fetch('normal'),-1)).transform(inverse)
        face.reverse! if face.normal.dot(outward)<0
        color=band_material(model,feature['color']);group.material=color if color
      end
      group
    end
    def hinge_mark(model,group,panel,feature)
      group.layer=output_layer(model,'Fuji_miscellaneous')
      center=feature.fetch('center');z=Core.mul(Core.unit(feature.fetch('normal')),-1)
      y=Core.unit(feature.fetch('hinge_axis'));x=Core.cross(y,z);inverse=panel.fetch(:world).inverse
      point=lambda { |p| su_point(Core.add(center,Core.add(Core.mul(x,p[0]),Core.mul(y,p[1])))).transform(inverse) }
      HINGE_MARKS.fetch(feature['hinge_type']).each { |a,b| group.entities.add_line(point.call(a),point.call(b)) }
      group
    end
    def new_output_group(model,record,feature,cache)
      owner=feature.fetch('owner');path=record.fetch(owner)
      panel=cache[owner] ||= read_panel(resolve(model,path))
      group=entities(panel.fetch(:entity)).add_group
      group.name='HP LINK — '+feature.fetch('name')
      group.set_attribute(DICT,'generated',true);group.set_attribute(DICT,'relation_id',record['id'])
      group.set_attribute(DICT,'owner',owner);group.set_attribute(DICT,'output_format',OUTPUT_FORMAT)
      [group,panel,path]
    end
    ONECLICK_TYPES={'CAM mặt'=>'oc_cam','Dogbone âm'=>'dogbone_female','Biên mộng dương'=>'dogbone_male'}.freeze
    # Optional: the fuji_dict keys OneClick puts on its own fittings (decoded from OneClick
    # models). Geometry inside the group is HP's, so check the nesting before cutting.
    # Template that produced the feature: a composite (camdogbone) writes the config of
    # its cam / dogbone child, as OneClick does (name D12 / Dogbone 60, real depths).
    def feature_template(record,feature)
      id=feature['template_id']
      (id && ([record['template']]+(record['catalog'] || [])).compact.find { |t| t['id']==id }) || record['template'] || {}
    end
    def oneclick_record!(model,group,record,feature,cache,type=oneclick_type(feature))
      template=feature_template(record,feature);return unless type
      panels=%w[a b].map { |o| cache[o] ||= read_panel(resolve(model,record.fetch(o))) }
      sheets=panels.map { |p| p[:entity].get_attribute('fuji_dict','sheet_id') || p[:entity].definition.get_attribute('fuji_dict','sheet_id') }
      # Same id for the parts of one position (cam + bolt + side, female + male), like OneClick.
      seed="#{record['id']}/#{feature['station'] || feature['name']}#{type=='tool_path' ? '/mark' : ''}"
      id='id'+Digest::MD5.hexdigest(seed).to_i(16).to_s(36)[0,16]
      d='fuji_dict'
      group.set_attribute(d,'type',type);group.set_attribute(d,'minifixID',id)
      group.set_attribute(d,'config_data',JSON.generate(oneclick_config(template,type,feature)))
      if type=='chanel'
        depth=feature['depth'];group.set_attribute(d,'automatic_groove',true)
        group.set_attribute(d,'groove_depth',format('%g',depth));group.set_attribute(d,'groove_name',"#{template['name']}-#{format('%.1f',depth)}")
        group.set_attribute(d,'extra_grooves',Core.field(template,'extra_grooves',0).to_f.round)
        group.set_attribute(d,'groove_type_id',nil)
        return
      end
      group.set_attribute(d,'pairs',sheets.map(&:to_s).join('~')) if sheets.all?
      group.set_attribute(d,'persit_pairs',panels.map { |p| p[:entity].persistent_id }.join('~'))
      case type
      when 'oc_cam','chot_cam' then group.set_attribute(d,'minifix_modal',true)
      when 'hinge35' then group.set_attribute(d,'minifix_modal',true);group.set_attribute(d,'hinge_type',nil)
      when 'hinge31' then group.set_attribute(d,'cut_depth',Core.field(template,'holeD1.cutDepth','').to_s);group.set_attribute(d,'minifix_modal',true)
      when 'tool_path'
        {'automatic_hinge_mark'=>true,'automatic_operation_order'=>'after_hinge35','closed'=>false,'hinge_mark_ready'=>true,
         'hinge_mark_type'=>feature['hinge_type']}.each { |k,v| group.set_attribute(d,k,v) }
      when 'chot_side' then group.set_attribute(d,'side_modal',true);group.set_attribute(d,'chot_type','chot_cam')
      when 'dogbone_female' then group.set_attribute(d,'dogbone_modal','female')
      when 'dogbone_male' then group.set_attribute(d,'dogbone_modal','male')
      end
    end
    def oneclick_type(feature)
      return 'chanel' if feature['layer_role']=='groove'
      return 'hinge35' if feature['layer_role']=='hinge'
      return 'hinge31' if feature['layer_role']=='hinge_pilot'
      return ONECLICK_TYPES[feature['name']] if ONECLICK_TYPES[feature['name']]
      return 'chot_cam' if feature['name'].to_s.end_with?('mặt B')
      return 'chot_side' if feature['name'].to_s.end_with?('cạnh A')
      nil
    end
    def oneclick_config(t,type,feature)
      f=lambda { |k,default=''| Core.field(t,k,default) }
      case type
      when 'oc_cam' then {'name'=>t['name'],'diameter'=>feature['diameter'],'cut_depth'=>f.call('holeD.cutDepth').to_s,'cut_pass'=>f.call('holeD.cutPass','1').to_s,'itemKey'=>f.call('holeD.itemKey').to_s,'distance_h'=>f.call('distance_h').to_s,'tool_name'=>f.call('holeD.toolName').to_s}
      when 'chot_cam' then {'name'=>t['name'],'diameter'=>feature['diameter'],'cut_depth'=>f.call('holeD1.cutDepth').to_s,'cut_pass'=>f.call('holeD1.cutPass','1').to_s,'distance_h'=>f.call('distance_h').to_s,'tool_name'=>f.call('holeD1.toolName').to_s,'tool_profile_id'=>nil,'alignX_id'=>nil,'alignY_id'=>nil}
      when 'chot_side'
        side=feature['marker'] ? 0 : feature['diameter']
        {'name'=>t['name'],'diameter'=>side,'distance_h'=>f.call('distance_h').to_s,'rdepth'=>feature['marker'] ? 0 : feature['depth'],'tool_name'=>f.call('holeD1.sideToolName').to_s}
      when 'hinge35' then {'name'=>t['name'],'diameter'=>feature['diameter'],'tool_diameter'=>f.call('holeD.toolDiameter',5),'cut_depth'=>f.call('holeD.cutDepth').to_s,'cut_pass'=>f.call('holeD.cutPass','1').to_s,'tool_name'=>f.call('holeD.toolName').to_s,'cut_type'=>f.call('holeD.cutType','inside').to_s}
      when 'hinge31' then {'name'=>t['name'],'diameter'=>feature['diameter'],'tool_diameter'=>feature['tool_diameter'],'cut_depth'=>f.call('holeD1.cutDepth').to_s,'cut_pass'=>f.call('holeD1.cutPass','1').to_s,'tool_name'=>f.call('holeD1.toolName').to_s,'itemKey'=>nil,'cut_type'=>f.call('holeD1.cutType','drill').to_s}
      when 'tool_path'
        tool=f.call('markToolName').to_s
        {'name'=>"Hinge mark #{feature['hinge_type']}",'cutDepth'=>feature['depth'].to_f+f.call('markCutDepth','1').to_f,'cutPass'=>1,'cutType'=>'on_vector','toolName'=>tool.empty? ? '0' : tool,
         'toolDiameter'=>f.call('markToolDiameter',3).to_f,'operationOrder'=>'after_hinge35','hingeMarkType'=>feature['hinge_type']}
      when 'chanel' then {'name'=>"#{t['name']}-#{format('%.1f',feature['depth'])}",'color'=>f.call('color').to_s,'default'=>false,'extra_grooves'=>f.call('extra_grooves',0).to_f,'extra_grooves_width'=>f.call('extra_grooves_width',0).to_f,'pocket2offset'=>f.call('pocket2offset',0).to_f,'groove_depth'=>format('%g',feature['depth']),'groove_passes'=>f.call('tool.cutPass','1').to_s,'groove_type'=>f.call('tool.cutType','pocket').to_s,'tool_diameter'=>feature['tool_diameter'],'tool_name'=>f.call('tool.toolName').to_s,'is_nuten'=>true}
      else
        ranges=f.call('distance_range','200:1,600:2,1000:3').to_s.split(',').map { |r| a,b=r.split(':');{'distance'=>a.to_f,'quantity'=>b.to_i} }
        {'name'=>t['name'],'distance_l'=>f.call('distance_l').to_s,'distance_l1'=>f.call('distance_l1').to_s,'distance_l2'=>f.call('distance_l2').to_s,'distance_l3'=>f.call('distance_l3','0').to_s,'distance_l4'=>f.call('distance_l4','0').to_s,
         'distance_range'=>ranges,'extra_grooves'=>f.call('extra_grooves').to_s,'female_depth'=>f.call('female_depth').to_s,
         'd1_depth'=>f.call('holeD1.cutDepth','0').to_s,'d1_passes'=>f.call('holeD1.cutPass','0').to_s,'diameter_1'=>f.call('holeD1.diameter',0),'d1_item_key'=>f.call('holeD1.itemKey').to_s,'d1_tool_name'=>f.call('holeD1.toolName').to_s,
         'd2_depth'=>f.call('holeD2.cutDepth','0').to_s,'d2_passes'=>f.call('holeD2.cutPass','0').to_s,'diameter_2'=>f.call('holeD2.diameter',0),'d2_item_key'=>f.call('holeD2.itemKey').to_s,'d2_tool_name'=>f.call('holeD2.toolName').to_s,
         'opposite'=>f.call('opposite',false)==true,'tolerance'=>f.call('tolerance','0').to_s,
         'cut_depth'=>f.call('tool.cutDepth').to_s,'cut_passes'=>f.call('tool.cutPass','1').to_s,'cutting_type'=>f.call('tool.cutType','pocket').to_s,'diameter'=>f.call('tool.toolDiameter',5),'tool_name'=>f.call('tool.toolName').to_s,'fitting_default'=>false}
      end
    end
    def erase_outputs(model,record)
      check_output_access!(model,record).each { |group| group.erase! if group.valid? }
      unpaint_banding(model,record)
      (@band_sweep ||= []) << record['id'] if record.fetch('operation',Operations.kind(record['template']))=='edge_banding'
    end
    # Faces still painted for a banding relation that is gone — its board moved, was copied,
    # exploded or grouped since, so it was not found by its path: put back as they were.
    # ids: those relations; nil: every face whose relation no longer exists.
    def sweep_band_faces(model,ids=nil)
      live=ids ? nil : records(model).map { |r| r['id'] }.to_h { |i| [i,true] };wanted=ids && ids.to_h { |i| [i,true] }
      count=0
      ([model.entities]+model.definitions.to_a.reject(&:image?).map(&:entities)).each do |ents|
        ents.grep(Sketchup::Face).each do |face|
          id=face.get_attribute(DICT,'band_relation');next unless id
          next if wanted ? !wanted[id] : live[id]
          previous=face.get_attribute(DICT,'band_prev_material')
          face.material=previous.to_s.empty? ? nil : model.materials[previous]
          ONECLICK_EDGE_KEYS.each { |k| face.delete_attribute('fuji_dict',k) } if face.get_attribute(DICT,'band_wrote_oneclick')
          %w[band_relation band_prev_material band_wrote_oneclick].each { |k| face.delete_attribute(DICT,k) }
          count+=1
        end
      end
      count
    end
    # Edge banding is shown the way OneClick shows it: the panel's own side face is painted
    # with a material named after the band colour (e.g. "#70FFFF"). Optionally the same
    # fuji_dict keys OneClick writes on that face are added (setting write_oneclick_edge).
    ONECLICK_EDGE_KEYS=%w[automatic_edge_banding edge_banding edge_color edge_type_name edge_type_thick].freeze
    def band_material(model,color)
      color=color.to_s.strip
      return nil unless color.match?(/\A#\h{6}\z/)
      model.materials[color] || model.materials.add(color).tap { |m| m.color=Sketchup::Color.new(color) }
    end
    def band_faces(record_panel,feature)
      key=feature['edge_key'] || (feature['edge_axis'] && feature['edge_sign'] && "#{feature['edge_axis']}:#{feature['edge_sign']}")
      return [] unless key && record_panel[:faces] && record_panel[:local_box]
      group=edge_face_groups(record_panel).find { |g| g[:key]==key }
      group ? group[:faces].select(&:valid?) : []
    end
    # Painted side faces of a banding relation: a redrawn board (OneClick) has none yet.
    def band_face_count(model,record,panel=nil)
      panel ||= (read_panel(resolve(model,record.fetch('a'))) rescue nil);return 0 unless panel
      panel[:faces].count { |face| face.valid? && face.get_attribute(DICT,'band_relation')==record['id'] }
    end
    def band_owner_live?(model,id,panel)
      owner=records_view(model).find { |r| r['id']==id }
      owner && owner['a']==panel[:path]
    end
    def unpaint_banding(model,record)
      return unless record.fetch('operation',Operations.kind(record['template']))=='edge_banding'
      panel=(read_panel(resolve(model,record.fetch('a'))) rescue nil);return unless panel
      panel[:faces].each do |face|
        next unless face.valid? && face.get_attribute(DICT,'band_relation')==record['id']
        previous=face.get_attribute(DICT,'band_prev_material')
        face.material=previous.to_s.empty? ? nil : model.materials[previous]
        if face.get_attribute(DICT,'band_wrote_oneclick')
          ONECLICK_EDGE_KEYS.each { |key| face.delete_attribute('fuji_dict',key) }
        end
        %w[band_relation band_prev_material band_wrote_oneclick].each { |key| face.delete_attribute(DICT,key) }
      end
    end
    def paint_banding(model,record,features)
      return unless record.fetch('operation',Operations.kind(record['template']))=='edge_banding'
      unpaint_banding(model,record)
      panel=(read_panel(resolve(model,record.fetch('a'))) rescue nil);return unless panel
      template=record['template'] || {};material=band_material(model,Core.field(template,'color',''))
      write=(record['production_settings'] || {}).fetch('oneclick_edge_attributes',1).to_f>0
      features.select { |f| f['cut_type']=='edge_banding' }.uniq { |f| f['edge_key'] || [f['edge_axis'],f['edge_sign']] }.each do |feature|
        band_faces(panel,feature).each do |face|
          owner=face.get_attribute(DICT,'band_relation')
          # A face copied with its board still names the original relation: free it.
          owner=nil if owner && owner!=record['id'] && !band_owner_live?(model,owner,panel)
          next if owner && owner!=record['id']
          unless owner
            # A face reclaimed from a copied relation keeps the material it had before banding.
            face.set_attribute(DICT,'band_prev_material',face.material ? face.material.name : '') unless face.get_attribute(DICT,'band_relation')
            face.set_attribute(DICT,'band_relation',record['id'])
          end
          face.material=material if material
          next unless write
          # A face OneClick already banded keeps OneClick's own keys untouched.
          next if face.get_attribute('fuji_dict','edge_banding') && !face.get_attribute(DICT,'band_wrote_oneclick')
          face.set_attribute('fuji_dict','automatic_edge_banding',true)
          face.set_attribute('fuji_dict','edge_banding','true')
          face.set_attribute('fuji_dict','edge_color',Core.field(template,'color','').to_s)
          face.set_attribute('fuji_dict','edge_type_name',template['name'].to_s)
          face.set_attribute('fuji_dict','edge_type_thick',Core.number(Core.field(template,'edge_banding_thick',1)).round)
          face.set_attribute(DICT,'band_wrote_oneclick',true)
        end
      end
      record['band_faces']=band_face_count(model,record,panel)
    end
  end
end
