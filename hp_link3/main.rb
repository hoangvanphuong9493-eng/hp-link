# encoding: UTF-8
require 'json'
require 'securerandom'
require 'digest'
require_relative 'core'
require_relative 'workflow'
require_relative 'audit'
module HPLink3
  DICT = 'HP_LINK3'.freeze
  # Store of HP LINK 1.x / 2.x in older files; moved into DICT once (legacy.rb).
  LEGACY_DICT = 'HP_LINK_RC1'.freeze
  PREFS = 'HP_LINK3'.freeze
  # Whole projects (many cabinets) live in one model.
  MAX_RELATIONS=20_000
  MAX_PANELS=1500
  VERSION = '3.36.0'.freeze
  # A board has at least 5 faces: a triangle (stair gusset, corner piece) has 2 + 3.
  MIN_BOARD_FACES = 5
  # Smallest side of a part (mm): a 25 mm slat is a part (it was 30, so lam were left out).
  MIN_PART_SIDE = 10
  class Watcher < Sketchup::ModelObserver
    def onTransactionStart(model); HPLink3.transaction_state(model,true); end
    def onTransactionCommit(model); HPLink3.transaction_state(model,false);HPLink3.find_stale!(model);HPLink3.schedule(model); end
    def onTransactionAbort(model); HPLink3.transaction_state(model,false);HPLink3.schedule(model); end
    def onTransactionEmpty(model); HPLink3.transaction_state(model,false);HPLink3.schedule(model); end
    def onTransactionUndo(model); HPLink3.find_stale!(model);HPLink3.undo_changed(model); end
    def onTransactionRedo(model); HPLink3.find_stale!(model);HPLink3.undo_changed(model); end
  end
  class EntityWatcher < Sketchup::EntitiesObserver
    def initialize(model);@model=model;end
    def onElementAdded(entities,entity);HPLink3.touched(@model,nil,true);end
    def onElementRemoved(entities,entity_id);HPLink3.touched(@model,nil,true);end
    def onElementModified(entities,entity);HPLink3.touched(@model,entities,false,entity);end
  end
  class AppWatcher < Sketchup::AppObserver
    def expectsStartupModelNotifications; true; end
    def onNewModel(model); HPLink3.attach(model); end
    def onOpenModel(model); HPLink3.attach(model); end
    def onActivateModel(model); HPLink3.attach(model); end
  end
  class << self
    def instance?(e); e.is_a?(Sketchup::Group) || e.is_a?(Sketchup::ComponentInstance); end
    def entities(e); e.is_a?(Sketchup::Group) ? e.entities : e.definition.entities; end
    # Read-only view for hover / highlight code: parsed once per stored text instead of on
    # every mouse move (a project's relation data is several MB of JSON).
    def records_view(model)
      raw=model.get_attribute(DICT,'records','[]');key=[model.object_id,raw.length,raw.hash]
      return @records_view[1] if @records_view && @records_view[0]==key
      data=records(model,raw);@records_view=[key,data];data
    end
    # Remembers a hover result until the relations or the hovered thing change.
    def hover_memo(key)
      records_view(Sketchup.active_model);full=[@records_view[0],key]
      return @hover_memo[1] if @hover_memo && @hover_memo[0]==full
      value=yield;@hover_memo=[full,value];value
    end
    def records(model,raw=nil)
      data=JSON.parse(raw || model.get_attribute(DICT,'records','[]'))
      raise ArgumentError, 'Dữ liệu quan hệ HP LINK trong model không hợp lệ' unless data.is_a?(Array) && data.length<=MAX_RELATIONS
      # A catalog that is only the template itself is not stored (see compact_record!).
      data.each { |r| r['catalog']=[r['template']] if r.is_a?(Hash) && !r.key?('catalog') && r['template'].is_a?(Hash) }
      data
    end
    # Smaller relation data: fingerprints as digests, no second copy of a lone template.
    def compact_record!(record)
      record['output_fingerprint']=stored_fingerprint(record) if record['output_fingerprint']
      record.delete('catalog') if record['catalog']==[record['template']]
      record
    end
    # Relation data written by an older version is much bigger than it needs to be: saved
    # once, compact, by the first Cập nhật (checked once per model and session).
    def compact_needed?(model,data)
      seen=(@compact_checked ||= {});return false if seen[model.object_id];seen[model.object_id]=true
      raw=model.get_attribute(DICT,'records','[]').to_s
      raw.bytesize>4096 && JSON.generate(data.map { |r| compact_record!(r.dup) }).bytesize<0.8*raw.bytesize
    end
    # Files made before 3.11 may hold band faces of deleted relations: cleaned once.
    def sweep_bands_once(model)
      return if model.get_attribute(DICT,'band_swept',0).to_i>=1
      @busy=true;model.start_operation('HP LINK 3: dọn mặt dán cạnh sót',true,false,true)
      begin
        sweep_band_faces(model);model.set_attribute(DICT,'band_swept',1);model.commit_operation
      rescue StandardError
        model.abort_operation
      ensure
        @busy=false
      end
    end
    def save_records(model,data)
      # Templates are stored without OneClick's raw copy / notes: generation reads fields only.
      data.each { |record| slim_record!(record) } if respond_to?(:slim_record!)
      stored=data.map { |record| compact_record!(record.dup) }
      model.set_attribute(DICT,'records',JSON.generate(stored))
      (@relation_presence||={})[model.object_id]=!data.empty?
      # Band faces of the banding relations removed in this step, wherever the board went.
      sweep_band_faces(model,@band_sweep.uniq) if @band_sweep && !@band_sweep.empty?
      @band_sweep=nil
    end
    def mm_point(p); p.to_a.map { |v| v.to_f*25.4 }; end
    def su_point(p); Geom::Point3d.new(p.map { |v| v/25.4 }); end
    def resolve(model, ids)
      collection=model.entities;path=[]
      ids.each do |id|
        entity=collection.find { |e| e.respond_to?(:persistent_id) && e.persistent_id==id }
        raise ArgumentError, 'Tấm/đường dẫn đã bị OneClick thay thế. Chọn lại cặp tấm để tạo quan hệ mới.' unless entity && instance?(entity)
        path << entity;collection=entities(entity)
      end
      path
    end
    # Boards read during one command are remembered (a big model reads each board once, not
    # once per relation, tag and name): keyed by the path and where the board is, so a moved
    # board is read again. Cleared at the start of every command (panel_memo_reset).
    def panel_memo_reset;@panel_memo={};@top_memo={};end
    # Cabinet prints live for one update (the drawing step changes paths: reset after it).
    def print_memo_reset;@print_memo={};end
    # Fingerprint of everything inside a cabinet that a joint or a tag depends on: every
    # group / component (id, where it is, how many entities, name, hidden, material, tag
    # turn) and the paint of its faces. Same print as at the last update: nothing to redo.
    def scope_print(model,ids)
      (@print_memo ||= {})[ids] ||= begin
        require 'digest'
        path=(resolve(model,ids) rescue nil)
        if path.nil? || path.empty?
          nil
        else
          rows=[];visit=lambda do |node,depth|
            # HP LINK's own groups (holes, cups, grooves, tags): only whether they are there.
            # Reading their faces and paint was most of the cost on a big model.
            if node.get_attribute(DICT,'generated',false) || label_node?(node)
              rows << node.persistent_id;next
            end
            m=node.material;faces=entities(node).grep(Sketchup::Face)
            box=faces.length>=MIN_BOARD_FACES ? node.definition.bounds : nil # a board's own size (groups are walked)
            rows << [node.persistent_id,node.transformation.to_a.map { |v| v.round(6) },entities(node).length,node.name.to_s,node.hidden?,m && m.name,
              (box && box.valid? ? [box.min.to_a,box.max.to_a].flatten.map { |v| v.round(5) } : nil),
              node.get_attribute(DICT,'label_angle'),faces.map { |f| [f.material && f.material.name,(f.back_material && f.back_material.name rescue nil)] }.uniq]
            next if depth>20
            entities(node).each { |c| visit.call(c,depth+1) if instance?(c) }
          end
          path[0..-2].each { |n| rows << [n.persistent_id,n.transformation.to_a.map { |v| v.round(6) },n.material && n.material.name] }
          visit.call(path.last,0)
          Digest::MD5.hexdigest(JSON.generate(rows))
        end
      end
    end
    # The cabinet a relation belongs to for that print: its outermost OneClick frame, else
    # the top-level object holding its boards.
    def print_scope(model,record)
      ((@print_memo ||= {})[[:scope,record['a'],record['b']]] ||= begin
        ids=common_scope(record);ids=record['a'].first(1) if ids.empty?
        path=(resolve(model,record['a']) rescue nil)
        frame=path && path.index { |e| fuji_frame?(e) }
        frame ? record['a'].first(frame+1) : ids
      end)
    end
    PRINT_FIELDS=%w[a b template catalog operation face_sign face_locked placement workflow station_moves auto_moves station_inset excluded_stations flipped_stations hinge_side datum seam_sign].freeze
    def record_print(model,record,policy)
      scope=scope_print(model,print_scope(model,record));return nil unless scope
      [scope,policy.hash,record.values_at(*PRINT_FIELDS).hash] # kept in memory for this session only
    end
    def read_panel(path)
      memo=(@panel_memo ||= {})
      key=[path.map(&:object_id),path.map { |n| n.transformation.to_a },entities(path.last).length]
      return memo[key].dup if memo.key?(key)
      panel=read_panel!(path)
      memo.clear if memo.length>20_000
      memo[key]=panel
      panel.dup
    end
    def read_panel!(path)
      e=path.last
      faces=entities(e).grep(Sketchup::Face)
      raise ArgumentError, "#{e.name}: cần chọn tấm có mặt trực tiếp, không phải cả cụm tủ" if faces.length<MIN_BOARD_FACES
      box=Geom::BoundingBox.new
      faces.each { |face| face.vertices.each { |v| box.add(v.position) } }
      local_center=Geom::Point3d.new((box.min.x+box.max.x)/2,(box.min.y+box.max.y)/2,(box.min.z+box.max.z)/2)
      local_sizes=[box.width,box.height,box.depth].map(&:to_f)
      raise ArgumentError, 'Tấm có kích thước bằng 0' if local_sizes.any? { |v| v<=0 }
      world=path.inject(Geom::Transformation.new) { |t,node| t*node.transformation }
      vectors=[[1,0,0],[0,1,0],[0,0,1]].map { |axis| Geom::Vector3d.new(axis).transform(world).to_a }
      scales=vectors.map { |v| Core.length(v) }
      raise ArgumentError, 'Transform suy biến' if scales.any? { |s| s<1.0e-8 }
      panel=Core.panel(mm_point(local_center.transform(world)),vectors,local_sizes.each_with_index.map { |s,i| s*25.4*scales[i] })
      raise ArgumentError, 'Đối tượng không giống tấm gỗ (dày ngoài 3–60 mm)' unless panel[:thickness].between?(3,60)
      # Confirm the two flat faces of the board and, around it, a real side at each end of
      # the outline: a flat side face, or a rounded / chamfered side reaching that end (a
      # board with a round end or curved outline is still a board).
      thin=local_sizes.each_index.min_by { |i| local_sizes[i] }
      3.times do |axis|
        limits=[box.min.to_a[axis],box.max.to_a[axis]]
        limits.each do |limit|
          found=faces.any? do |face|
            normal=face.normal.to_a
            next false unless face.vertices.all? { |v| (v.position.to_a[axis]-limit).abs<0.01/25.4 } || (axis!=thin && normal[thin].abs<1.0e-3 && normal[axis].abs>1.0e-3 &&
              face.vertices.any? { |v| (v.position.to_a[axis]-limit).abs<0.01/25.4 })
            normal[axis].abs>0.99999 || axis!=thin
          end
          raise ArgumentError, 'RC chỉ nhận tấm có sáu mặt biên vuông góc theo trục local' unless found
        end
      end
      panel=panel.merge(path:path.map(&:persistent_id),entity:e,world:world,faces:faces,local_box:box,name:e.name.to_s,
        oc_sheet_type:oneclick_attribute(e,'sheet_type'),oc_comp_type:oneclick_attribute(e,'comp_type'))
      rects=notch_rects(faces,box,thin)
      if rects
        base=panel.reject { |k,_| k==:parts }
        panel[:parts]=rects.map do |lo,hi|
          center=Geom::Point3d.new((0..2).map { |i| (lo[i]+hi[i])/2.0 })
          base.merge(center:mm_point(center.transform(world)),sizes:(0..2).map { |i| (hi[i]-lo[i])*25.4*scales[i] },part:true)
        end
      end
      panel
    end
    # A board cut away square (a side notched at the back top for a corner box, at the front
    # for a rail): its large face as rectangles in local coordinates ([min, max] boxes), cut
    # along each in-plane axis. Contacts the bounding box puts in a notch are looked for on
    # these. nil for a plain rectangle or an outline with slanted / curved edges.
    def notch_rects(faces,box,thin)
      plane=box.max.to_a[thin];axes=[0,1,2]-[thin];tol=0.01/25.4
      big=faces.select { |f| f.normal.to_a[thin].abs>0.999 && f.vertices.all? { |v| (v.position.to_a[thin]-plane).abs<tol } }
      return nil if big.empty?
      edges=big.flat_map do |f|
        f.loops.flat_map { |l| pts=l.vertices.map { |v| v.position.to_a.values_at(*axes) };pts.each_index.map { |i| [pts[i],pts[(i+1)%pts.length]] } }
      end
      return nil unless edges.all? { |p,q| (p[0]-q[0]).abs<tol || (p[1]-q[1]).abs<tol }
      return nil if big.length==1 && edges.length<=4
      rects=[]
      [0,1].each do |u|
        v=1-u;cuts=edges.flat_map { |p,q| [p[u],q[u]] }.sort.chunk_while { |a,b| b-a<tol }.map(&:first)
        slabs=cuts.each_cons(2).filter_map do |a,b|
          next if b-a<tol
          mid=(a+b)/2.0
          hits=edges.select { |p,q| (p[v]-q[v]).abs<tol && [p[u],q[u]].min<mid && [p[u],q[u]].max>mid }.map { |p,_| p[v] }.sort
          spans=hits.each_slice(2).select { |pair| pair.length==2 && pair[1]-pair[0]>tol }
          # Touching spans (a face split in two) are one.
          spans=spans.each_with_object([]) { |sp,m| m.empty? || sp[0]-m[-1][1]>tol ? m << sp.dup : m[-1][1]=[m[-1][1],sp[1]].max }
          [a,b,spans]
        end
        merged=slabs.each_with_object([]) { |sl,m| m.empty? || m[-1][2]!=sl[2] || (sl[0]-m[-1][1]).abs>tol ? m << sl.dup : m[-1][1]=sl[1] }
        merged.each do |a,b,spans|
          spans.each do |c0,c1|
            lo=box.min.to_a.dup;hi=box.max.to_a.dup
            lo[axes[u]]=a;hi[axes[u]]=b;lo[axes[v]]=c0;hi[axes[v]]=c1;rects << [lo,hi]
          end
        end
      end
      rects=rects.uniq { |lo,hi| (lo+hi).map { |x| (x/tol).round } }
      rects.length.between?(2,40) ? rects : nil
    rescue StandardError
      nil
    end
    # Side faces of a board (spanning its thickness), grouped as the edges to band:
    # "i:±1" the flat face(s) on the outline along local axis i; "f:<deg>" a run of
    # connected faces elsewhere — a rounded corner or curved edge (faces joined by soft /
    # smooth edges or meeting at under 30°), a chamfer, the inside faces of a notch.
    # <deg> is the run's outward direction in the board plane, so the key stays the same
    # when the board is resized or redrawn.
    def edge_face_groups(panel)
      panel[:edge_groups] ||= begin
        box=panel[:local_box];ti=panel[:ti];tol=0.01/25.4;major=[0,1,2]-[ti]
        full=box.max.to_a[ti]-box.min.to_a[ti]
        sides=panel[:faces].select do |face|
          next false unless face.valid? && face.normal.to_a[ti].abs<1.0e-3
          zs=face.vertices.map { |v| v.position.to_a[ti] }
          zs.max-zs.min>=0.9*full-tol
        end
        key=lambda { |p| p.to_a.map { |x| (x*2540).round } }
        links=Hash.new { |h,k| h[k]=[] };soft={}
        sides.each do |face|
          pts=face.outer_loop.vertices.map(&:position)
          pts.each_index { |k| links[[key.call(pts[k]),key.call(pts[(k+1)%pts.length])].sort] << face }
          face.edges.each do |edge|
            next unless edge.respond_to?(:soft?) && (edge.soft? || edge.smooth?)
            soft[edge.vertices.map { |v| key.call(v.position) }.sort]=true
          end
        end
        neighbours=Hash.new { |h,k| h[k]=[] }
        links.each do |edge,list|
          list.uniq.combination(2).each do |f,g|
            joined=soft[edge] || Core.dot(f.normal.to_a,g.normal.to_a)>0.866
            neighbours[f] << [g,joined];neighbours[g] << [f,joined]
          end
        end
        axis={}
        sides.each do |face|
          n=face.normal.to_a;i=major.find { |k| n[k].abs>0.99999 };next unless i
          limit=(n[i]>0 ? box.max : box.min).to_a[i]
          axis[face]=[i,n[i]>0 ? 1 : -1] if face.vertices.all? { |v| (v.position.to_a[i]-limit).abs<tol }
        end
        groups=axis.group_by { |_,v| v }.map { |(i,sign),list| {key:"#{i}:#{sign}",axis:i,sign:sign,faces:list.map(&:first)} }
        seen={};free=[]
        sides.each do |start|
          next if axis.key?(start) || seen[start]
          run=[];todo=[start];seen[start]=true
          until todo.empty?
            f=todo.pop;run << f
            neighbours[f].each { |g,j| next if !j || seen[g] || axis.key?(g);seen[g]=true;todo << g }
          end
          free << run
        end
        world=panel[:world]
        free.map do |run|
          n=[0.0,0.0,0.0];run.each { |f| fn=f.normal.to_a;w=face_width(f,ti);n=n.each_index.map { |k| n[k]+fn[k]*w } }
          deg=(Math.atan2(n[major[1]],n[major[0]])*180/Math::PI).round%360
          first=run.first.normal.to_a
          straight=major.any? { |k| first[k].abs>0.99999 } && run.all? { |f| Core.dot(f.normal.to_a,first)>0.99999 }
          centre=run.flat_map { |f| f.vertices.map { |v| v.position.to_a } }.transpose.map { |c| (c.sum/c.length*25.4).round(1) }
          {deg:deg,faces:run,straight:straight,centre:centre}
        end.group_by { |g| g[:deg] }.each do |deg,list|
          list.sort_by { |g| g[:centre] }.each_with_index { |g,k| groups << {key:k.zero? ? "f:#{deg}" : "f:#{deg}.#{k}",straight:g[:straight],faces:g[:faces]} }
        end
        groups.each do |g|
          g[:world]=g[:faces].map do |f|
            {points:f.outer_loop.vertices.map { |v| mm_point(v.position.transform(world)) },normal:Core.unit(f.normal.transform(world).to_a)}
          end
          g[:length]=g[:world].sum do |f|
            flat=f[:points].map { |q| Core.sub(q,Core.mul(panel[:normal],Core.dot(q,panel[:normal]))) }
            flat.combination(2).map { |q,r| Core.length(Core.sub(q,r)) }.max.to_f
          end
        end
        groups
      end
    end
    def face_width(face,ti)
      pts=face.vertices.map { |v| a=v.position.to_a;a[ti]=0;a }
      pts.combination(2).map { |q,r| Math.sqrt(q.zip(r).sum { |x,y| (x-y)**2 }) }.max.to_f
    end
    # The same runs without SketchUp objects, for Operations.edge_banding.
    def band_runs(panel)
      return nil unless panel[:faces] && panel[:local_box]
      edge_face_groups(panel).map { |g| {key:g[:key],axis:g[:axis],sign:g[:sign],straight:g[:straight],length:g[:length],faces:g[:world]} }
    end
    def source_face_contains?(panel, point)
      local=su_point(point).transform(panel[:world].inverse)
      panel[:faces].any? do |face|
        state=face.classify_point(local)
        [Sketchup::Face::PointInside,Sketchup::Face::PointOnEdge,Sketchup::Face::PointOnVertex].include?(state)
      end
    end
    # Part of the contact where A's real edge face lies on the joint plane (relative to
    # c[:base] along c[:seam]); nil when no such face is found.
    def edge_interval(panel,c)
      into=c[:into_a];plane=Core.dot(c[:base],into);values=[]
      panel[:faces].each do |face|
        normal=face.normal.transform(panel[:world]).to_a
        next unless Core.length(normal)>0 && Core.dot(Core.unit(normal),into).abs>0.999
        points=face.vertices.map { |v| mm_point(v.position.transform(panel[:world])) }
        next unless points.all? { |p| (Core.dot(p,into)-plane).abs<0.5 }
        points.each { |p| values << Core.dot(Core.sub(p,c[:base]),c[:seam]) }
      end
      return nil if values.empty?
      [[values.min,0].max,[values.max,c[:span]].min]
    end
    # Edge banding looks at the whole cabinet: doors, back and drawers sit in their own
    # sub-groups but still cover the edges they touch (as OneClick decides).
    def peer_scope(record)
      return common_scope(record) unless record.fetch('operation',Operations.kind(record['template']))=='edge_banding'
      scope=record.dig('workflow','scope');return scope if scope.is_a?(Array) && !scope.empty? && record['a'].first(scope.length)==scope
      record['a'].length>1 ? record['a'].first(1) : common_scope(record)
    end
    def plan(model, record, cache = {}, prepared = nil)
      a=cache[record.fetch('a')] ||= read_panel(resolve(model,record.fetch('a')))
      b=cache[record.fetch('b')] ||= read_panel(resolve(model,record.fetch('b')))
      policy=Operations.policy(record['production_settings'] || {})
      peers=cache[:selection_panels]
      unless peers
        if a[:entity]
          scans=cache[:peer_scans] ||= {};scope=peer_scope(record)
          peers=begin
            scope_scan(model,scope,scans)[:panels].map { |item| item[:panel] }
          rescue ArgumentError
            begin
              raise ArgumentError if scope==common_scope(record)
              scope_scan(model,common_scope(record),scans)[:panels].map { |item| item[:panel] }
            rescue ArgumentError
              [a,b] # too many boards to scan around them: the two boards decide alone
            end
          end
        else
          peers=[a,b] # Geometry-only callers have no native entity tree.
        end
      end
      banding=record.fetch('operation',Operations.kind(record['template']))=='edge_banding'
      # A drawer side carrying HP Dogbone mortises: its bottom edge is left bare (the dogbone
      # drawer is assembled on it). Only when the banding covers the whole board.
      if banding && !record.dig('workflow','edges') && !record.dig('workflow','glue_all_edges') && (bottom=dogbone_side_bottom(a))
        record=record.merge('workflow'=>(record['workflow'] || {}).merge('edges'=>all_edge_keys(a)-[bottom]))
      end
      generated=Operations.loose_hinges(!!record['hinge_side']) { Operations.generate(record,a,b,policy,peers,a[:faces] ? lambda { |c| edge_interval(a,c) } : nil,banding ? band_runs(a) : nil) }
      contact=generated[:contact];features=generated[:features]
      features.each do |feature|
        next if feature['from_face'] # the band is the board's own side face
        panel=feature['owner']=='a' ? a : b
        Core.validation_points(feature).each do |point|
          raise ArgumentError, "#{feature['name']}: không nằm trên mặt thật của tấm" unless source_face_contains?(panel,point)
        end
      end
      signature=Digest::SHA256.hexdigest JSON.generate([a[:center],a[:axes],a[:sizes],b[:center],b[:axes],b[:sizes],features,generated[:suppressed]])
      {features:features,signature:signature,contact:contact,suppressed:generated[:suppressed],move_axis:generated[:move_axis]}
    end
    def hinge_record?(record);record.fetch('operation',Operations.kind(record['template']))=='hinge';end
    def hinge_templates(config)
      ((config || {})['templates'] || []).select { |t| Operations.kind(t)=='hinge' && !Workflow.normalized(t['name']).include?('kinh') }
    end
    def retype_hinge!(model,record,config,cache={})
      Operations.loose_hinges(!!record['hinge_side']) { retype_hinge_strict!(model,record,config,cache) }
    end
    def retype_hinge_strict!(model,record,config,cache={})
      # Rule-set and hand-made hinges alike follow the door: phủ hồi A, giữa hồi B, lọt hồi C,
      # staying in the family of the chosen template (BẢN LỀ … / BẢN LỀ KÍNH …).
      door=cache[record['a']] ||= read_panel(resolve(model,record['a']))
      support=cache[record['b']] ||= read_panel(resolve(model,record['b']))
      # A type chosen by hand against the measured one (BẢN LỀ A on a door HP LINK reads as C)
      # stays: the user knows the hinge that is fitted.
      return false if record['hinge_type_locked']
      c=Operations.hinge_contact(door,support);return false unless c
      # Another door hung on the other face of the same divider: both are B.
      index=cache[:hinges_by_support] ||= records_view(model).select { |r| hinge_record?(r) }.group_by { |r| r['b'] }
      others=(index[record['b']] || []).reject { |r| r['a']==record['a'] }.filter_map { |r| cache[r['a']] ||= (read_panel(resolve(model,r['a'])) rescue nil) }
      type=Workflow.shared_support_type(c,others,Operations.outer_side?(support))
      current=record['template'] || {};name=current['name'].to_s.strip.upcase
      return false if name.end_with?(' '+type) || !name.match?(/\s[ABC]\z/)
      family=name.sub(/\s+[ABC]\z/,'')
      wanted=((config || {})['templates'] || []).find { |t| Operations.kind(t)=='hinge' && t['name'].to_s.strip.upcase==family+' '+type }
      return false unless wanted
      record['template']=wanted;record['catalog']=Workflow.catalog_closure(wanted,config['templates']);record['settings_dirty']=true
      true
    rescue ArgumentError
      false
    end
    # Rule-set hinge after the cabinet changed (a side moved, a divider added): the door is
    # paired again by the same rule as the rule set — real overlay / inset before a door that
    # only stands beside a divider, on the side the hinge already uses (or the side chosen
    # with Đổi bên bản lề). Returns true when the support changed.
    def reselect_hinge!(model,record,cache={})
      Operations.loose_hinges(!!record['hinge_side']) { reselect_hinge_strict!(model,record,cache) }
    end
    def reselect_hinge_strict!(model,record,cache={})
      return false unless record.dig('workflow','mode')=='auto' || record['hinge_side']
      door=cache[record['a']] ||= read_panel(resolve(model,record['a']))
      current=(cache[record['b']] ||= read_panel(resolve(model,record['b'])) rescue nil)
      now=current && Operations.hinge_contact(door,current)
      # Still hung where the user chose: nothing to choose again (the support may be outside
      # the cabinet, where the search below does not look).
      return false if now && record['hinge_side'] && now[:side]==record['hinge_side']
      # A flap door hung on its top edge (the top / a rail above it) stays there.
      return false if now && current[:normal][2].abs>0.98
      prefer=record['hinge_side'] || (now && now[:side])
      scope=record['a'].length>1 ? record['a'].first(1) : []
      found=scope_scan(model,scope,cache[:peer_scans] ||= {})[:panels].filter_map do |item|
        support=item[:panel]
        next if support[:path]==door[:path] || support[:normal][2].abs>0.1
        c=Operations.hinge_contact(door,support);c && [support,c]
      end
      return false if found.empty?
      # The side chosen with Đổi bên bản lề comes first, even a door that only stands beside
      # a divider (C): otherwise the next Cập nhật put the hinge back on the other side.
      support,=found.min_by { |sp,cc| r=Workflow.hinge_rank(cc,prefer);rank=record['hinge_side'] ? [r[1],r[0]] : [r[0],r[1]];rank+[r[3],sp[:path]==record['b'] ? 0 : 1,r[4]] }
      return false if support[:path]==record['b']
      record['b']=support[:path];cache[support[:path]]=support;true
    rescue ArgumentError
      false
    end
    # Two-face machining on one board (all relations, manual ones and older files too):
    # second-face joints move two_face_offset apart, overlapping through-depth slots move
    # out of the way. plans: [record, plan, error, recovered] rows of update; changed rows
    # are re-planned in place. Returns warnings for what could not be cleared.
    def stagger_records!(model,plans,cache,policy)
      offset=policy['two_face_offset'].to_f;return [] if offset<=0
      items=plans.each_with_index.filter_map do |(record,prepared,error,_),index|
        next if error || !prepared || prepared[:suppressed] || prepared[:features].empty?
        next unless record.fetch('operation',Operations.kind(record['template']))=='connector'
        a=cache[record['a']];b=cache[record['b']];next unless a && b
        regen=lambda do |changes|
          saved=changes.keys.to_h { |k| [k,record[k]] }
          begin
            changes.each { |k,v| record[k]=v };plan(model,record,cache)
          ensure
            saved.each { |k,v| v.nil? ? record.delete(k) : record[k]=v }
          end
        end
        {record:record,a:a,b:b,features:prepared[:features],regen:regen,index:index,before:[record['station_inset'],JSON.generate(record['auto_moves'])]}
      end
      Workflow.stagger_two_faces!(items,offset)
      warnings=Workflow.clear_through!(items,offset)
      items.each do |item|
        next if [item[:record]['station_inset'],JSON.generate(item[:record]['auto_moves'])]==item[:before]
        row=plans[item[:index]];row[1]=(plan(model,row[0],cache) rescue row[1])
      end
      warnings.map { |x,y| "#{x[:a][:name]} / #{y[:a][:name]}: gia công hai mặt chồng nhau, kiểm tra (Di chuyển liên kết)." }.uniq
    end
    # Door of a hinge relation: the stored path, or (after OneClick rebuilt the cabinet and
    # every board got a new id) the board found by its saved OneClick identity (sheet_id).
    def hinge_door_path(model,record)
      return record['a'] if (read_panel(resolve(model,record.fetch('a'))) rescue nil)
      anchors=record['anchors'];return nil unless anchors && anchors['version']==ANCHOR_VERSION
      scan=scope_scan(model,recover_scope(model,anchors.fetch('scope')),{})
      match_source(anchors.dig('sources','a'),scan)[:path]
    rescue ArgumentError
      nil
    end
    # Finds the side / divider the door now hangs on. Keeps the template the user chose.
    def rebind_hinge!(model,record)
      path=hinge_door_path(model,record);return false unless path
      door=(read_panel(resolve(model,path)) rescue nil);return false unless door
      anchors=record['anchors']
      scope=(anchors && (recover_scope(model,anchors['scope']) rescue nil)) || path.first(1)
      found=scope_scan(model,scope,{})[:panels].filter_map do |item|
        support=item[:panel]
        next if support[:path]==door[:path] || support[:normal][2].abs>0.1
        c=Operations.hinge_contact(door,support);c && [support,c]
      end
      return false if found.empty?
      support,=found.min_by { |sp,c| [sp[:path]==record['b'] ? 0 : 1,%w[A B C].index(c[:type]),Core.dot(sp[:center],c[:lateral].map(&:abs))] }
      return false if support[:path]==record['b'] && path==record['a'] # nothing new to pair with
      record['a']=path;record['b']=support[:path];true
    end
    def selection_record(model,payload)
      targets=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) }
      raise ArgumentError, 'Chọn đúng hai tấm Group/Component trực tiếp trong cùng vùng chỉnh sửa. Tấm A là tấm cạnh, tấm B là tấm nhận.' unless targets.length==2
      prefix=model.active_path || []
      record={'id'=>SecureRandom.uuid,'a'=>(prefix+[targets[0]]).map(&:persistent_id),'b'=>(prefix+[targets[1]]).map(&:persistent_id),'template'=>payload.fetch('template'),'catalog'=>payload.fetch('catalog',[]),'face_sign'=>payload.fetch('face_sign',1),'status'=>'new'}
      raise ArgumentError, 'Mặt phải là +1 hoặc -1' unless [1,-1].include?(record['face_sign'])
      record
    end
    def apply(payload, dry=false)
      manual_execute(payload,dry)
    end
    # only: optional filter (record -> true) for an automatic update after an edit; the other
    # relations are kept as they are. A full update (Cập nhật) checks every relation.
    def update(model=Sketchup.active_model,quiet=false,data_override=nil,only=nil)
      return if @busy
      panel_memo_reset;print_memo_reset
      data=data_override || records(model)
      if data.empty? && !quiet
        # Names and tags are kept up to date even in a file without joints.
        refresh_group_names(model);refresh_labels(model)
        return result('Model chưa có quan hệ HP LINK. Đã cập nhật tên nhóm và tem (nếu có).')
      end
      @busy=true;started=false;errors=[];changed=0
      (@pending_changes ||= {}).delete(model.object_id) unless only
      (@change_noted ||= {}).delete(model.object_id)
      begin
        panel_cache={};recovery_context={assignments:{}}
        config=stored_config;current_policy=config ? Operations.policy(Workflow.settings(config)) : nil
        # Rule-set cabinets are linked again from their current geometry (refresh.rb).
        refresh=refresh_cabinets!(model,data,config,only)
        data=refresh[:data];retired=refresh[:retired];refreshed=refresh[:touched]
        if only && !refreshed.empty?
          base_only=only;only=lambda { |r| refreshed.include?(r['id']) || base_only.call(r) }
        end
        # Boards still where their relation says (only whether the path still exists: reading
        # every board of every relation here was most of a Cập nhật on a big project).
        data.each do |record|
          next if only && !only.call(record)
          %w[a b].each do |owner|
            begin;resolve(model,record[owner]);key=record[owner].join('/');recovery_context[:assignments][key]=key;rescue ArgumentError;end
          end
        end
        # RC15–RC17 moved the whole row (station_shift); now the second face steps inwards.
        data.each { |record| record.delete('station_shift') }
        prints=((@plan_prints ||= {})[model.object_id] ||= {});checked={}
        plans=data.filter_map do |record|
          next if only && !only.call(record)
          # Cabinet unchanged since this relation was last worked out: nothing to redo.
          if %w[ok suppressed].include?(record['status']) && !record['settings_dirty'] && (fp=record_print(model,record,current_policy)) && prints[record['id']]==fp
            checked[record['id']]=true;next
          end
          checked[record['id']]=true
          # Background runs leave relations that already failed and still point at boards
          # that no longer exist (a deleted cabinet): retrying them every edit is the lag.
          next if quiet && record['status']=='error' && !(read_panel(resolve(model,record['a'])) rescue nil)
          backup=JSON.parse(JSON.generate(record))
          begin
            begin
              recovered=recover_record!(model,record,recovery_context)
            rescue ArgumentError
              raise unless hinge_record?(record) && rebind_hinge!(model,record)
              recovered=true
            end
            assert_no_output_duplicates!(model,record) unless recovered
            record['production_settings']=current_policy if current_policy
            new_plan=plan(model,record,panel_cache)
            # A door that no longer sits on its old support (cabinet resized / redrawn)
            # is re-paired with the side or divider it now covers.
            if new_plan[:suppressed] && hinge_record?(record) && rebind_hinge!(model,record)
              new_plan=plan(model,record,panel_cache);recovered=true
            end
            # Rule-set hinges follow the door: overlay A, half overlay B, inset C.
            new_plan=plan(model,record,panel_cache) if hinge_record?(record) && reselect_hinge!(model,record,panel_cache)
            new_plan=plan(model,record,panel_cache) if hinge_record?(record) && retype_hinge!(model,record,config,panel_cache)
            if recovered
              remaps=recovery_context[:remaps] ||= {}
              %w[a b].each { |owner| remaps[backup[owner].join('/')]=record[owner].join('/') }
            end
            [record,new_plan,nil,recovered]
          rescue StandardError => e
            record.replace(backup);[record,nil,e.message,false]
          end
        end
        notes=stagger_records!(model,plans,panel_cache,current_policy || Operations.policy({}))
        mutation=compact_needed?(model,data) || !retired.empty? || !refreshed.empty? || plans.any? { |r,p,error,recovered| error ? r['status']!='error' || r['error']!=error : recovered || r['signature']!=p[:signature] || r['status']!=(p[:suppressed] ? 'suppressed' : 'ok') || r['suppressed_reason']!=p[:suppressed] || anchor_pending?(r,!quiet) || r['settings_dirty'] || output_changed?(model,r) }
        if mutation
          before_anchor=anchor_snapshot(data)
          model.start_operation('HP LINK: cập nhật liên kết',true);started=true
          migrating=plans.select { |r,p,error,recovered| !error && (recovered || r['signature']!=p[:signature] || r['status']!=(p[:suppressed] ? 'suppressed' : 'ok') || anchor_pending?(r,!quiet) || r['settings_dirty'] || output_changed?(model,r)) }.map(&:first)
          roles=JSON.parse(model.get_attribute(DICT,'roles','{}'))
          (recovery_context[:remaps]||{}).each { |old,current| roles[current]=roles.delete(old) if old!=current && roles.key?(old) }
          retired.each { |r| (erase_outputs(model,r) rescue nil) }
          unless refresh[:removed_moves].empty?
            removed=removed_keys(model)
            refresh[:removed_moves].each { |old,new| removed[new]=((removed[new] || [])+(removed.delete(old) || [])).uniq }
            model.set_attribute(DICT,'auto_removed',JSON.generate(removed))
          end
          # A locked cabinet (or a board that cannot be redrawn) only fails its own relations;
          # the rest of the model is still updated.
          blocked={}
          migrating.each do |r|
            locked=%w[a b].any? { |o| (resolve(model,r[o]).any?(&:locked?) rescue false) }
            blocked[r['id']]='Tủ / tấm đang bị khóa: mở khóa rồi bấm Cập nhật.' if locked
          end
          migrating=migrating.reject { |r| blocked[r['id']] }
          isolate_sources!(model,data,migrating,[roles])
          purge_copied_outputs!(model,data,migrating)
          model.set_attribute(DICT,'roles',JSON.generate(roles))
          plans.each do |record,new_plan,error,recovered|
            error ||= blocked[record['id']]
            if error
              record['status']='error';record['error']=error;errors << error
              # Leave previous contours for reference; explicit status blocks export readiness.
            elsif recovered || record['signature']!=new_plan[:signature] || record['status']!=(new_plan[:suppressed] ? 'suppressed' : 'ok') || anchor_pending?(record,!quiet) || record['settings_dirty'] || output_changed?(model,record)
              begin
                render_output(model,record,new_plan[:features])
              rescue StandardError => e
                record['status']='error';record['error']="Không vẽ được liên kết: #{e.message}";errors << record['error'];next
              end
              record['signature']=new_plan[:signature];record['status']=new_plan[:suppressed] ? 'suppressed' : 'ok';record['suppressed_reason']=new_plan[:suppressed];record.delete('error');record.delete('settings_dirty');changed+=1
            else
              record['suppressed_reason']=new_plan[:suppressed] # why it is held stays shown
            end
          end
          capture_changed_anchors!(model,data,before_anchor,migrating.map { |r| r['id'] }+retired.map { |r| r['id'] }+refreshed.to_a)
          save_records(model,data);model.commit_operation;started=false
        else
          errors=plans.filter_map { |_,_,err| err } # Ruby 2.7+ in SketchUp 2023.
        end
      rescue StandardError
        model.abort_operation if started;raise
      ensure
        @busy=false
      end
      @undo_pending=false
      # Remember the cabinets as they are now (paths may have changed while drawing).
      panel_memo_reset;print_memo_reset
      kept=(@plan_prints ||= {})[model.object_id] ||= {}
      data.each do |r|
        next unless checked && checked[r['id']]
        fp=%w[ok suppressed].include?(r['status']) && !r['settings_dirty'] ? (record_print(model,r,current_policy) rescue nil) : nil
        fp ? kept[r['id']]=fp : kept.delete(r['id'])
      end
      # Names first (a part added gets its ID), then the tags: material, group or ID changes
      # show even when no joint changed.
      refresh_group_names(model)
      refresh_labels(model)
      sweep_bands_once(model)
      message="Cập nhật #{changed} quan hệ; #{errors.length} lỗi; #{data.count { |r| r['status']=='suppressed' }} tạm ngưng theo cài đặt. Đầu ra OneClick chưa xác minh."
      relation_status
      Sketchup.status_text='HP LINK: '+message
      notes=(defined?(notes) && notes) || []
      message+=" Cảnh báo: #{notes.first}" unless notes.empty?
      orphans=data.count { |r| r['status']=='error' && !(read_panel(resolve(model,r['a'])) rescue nil) && !(read_panel(resolve(model,r['b'])) rescue nil) }
      message+=" #{orphans} quan hệ mồ côi (tấm đã bị xóa / tủ cũ): dùng Giảm dung lượng file → Xóa quan hệ mồ côi cho nhẹ máy." if orphans>0 && !quiet
      result(message+(errors.empty? ? '' : "\n"+errors.first(5).join("\n"))) unless quiet
      errors
    end
    # Cập nhật: with objects selected, only the relations of the boards inside them (and the
    # rule set of their cabinets); nothing selected — the whole model.
    # Bottom edge key of a drawer side holding HP Dogbone mortises (its "Ngam_layer" groups).
    def dogbone_side_bottom(panel)
      e=panel[:entity];return nil unless e && panel[:faces]
      return nil unless entities(e).any? { |c| instance?(c) && c.name.to_s=='Ngam_layer' }
      side=%w[ENDL_DRAWER ENDR_DRAWER].include?(panel[:oc_sheet_type].to_s) || Workflow.normalized(e.name).match?(/thanh (trai|phai)|\bthanh\b.*hoc/)
      return nil unless side
      edge_face_groups(panel).map { |g| g[:key] }.find do |key|
        i,sg=key.split(':');next false unless i.match?(/\A\d\z/)
        axis=Core.mul(panel[:axes][i.to_i],sg.to_i);axis[2]< -0.9
      end
    rescue StandardError
      nil
    end
    # For other plugins that rebuild boards (HP Dogbone rebuilds the faces of a board it gives
    # tenons to): the relations of the boards under `items` are worked out again quietly, so
    # banding comes back on the new faces and the rules see the new joints.
    def after_external_edit(model=Sketchup.active_model,items=[])
      prefix=(model.active_path || []).map(&:persistent_id)
      picked=Array(items).select { |e| e.respond_to?(:valid?) && e.valid? && instance?(e) }.map { |e| prefix+[e.persistent_id] }
      return if picked.empty? || @busy
      inside=lambda { |path| path.is_a?(Array) && picked.any? { |sel| path.first(sel.length)==sel } }
      update(model,true,nil,lambda { |r| inside.call(r['a']) || inside.call(r['b']) })
    rescue StandardError => e
      Sketchup.status_text="HP LINK: không cập nhật được sau khi sửa tấm: #{e.message}"
    end
    def update_command(model=Sketchup.active_model)
      prefix=(model.active_path || []).map(&:persistent_id)
      picked=model.selection.select { |e| instance?(e) && !e.get_attribute(DICT,'generated',false) && !label_node?(e) }.map { |e| prefix+[e.persistent_id] }
      return update(model) if picked.empty?
      inside=lambda { |path| path.is_a?(Array) && picked.any? { |sel| path.first(sel.length)==sel } }
      update(model,false,nil,lambda { |r| inside.call(r['a']) || inside.call(r['b']) })
    end
    def export_features
      model=Sketchup.active_model;update(model,true)
      data=records(model);raise ArgumentError, 'Có quan hệ lỗi; chọn lại/cập nhật trước khi xuất dữ liệu tham chiếu.' if data.any? { |r| !%w[ok suppressed].include?(r['status']) }
      raise ArgumentError, 'Chưa có liên kết HP LINK để xuất' if data.empty?
      file=UI.savepanel('Xuất dữ liệu gia công trung lập — KHÔNG phải G-code',nil,'HP_LINK_features.json');return unless file
      features=data.reject { |r| r['status']=='suppressed' }.flat_map do |record|
        groups=output_groups(model,record)
        raise ArgumentError, 'Thiếu biên dạng đầu ra' if groups.empty?
        groups.map { |e| JSON.parse(e.get_attribute(DICT,'feature')) }
      end
      File.write(file,JSON.pretty_generate({'schema'=>'hp-link-panel-contours/1','version'=>VERSION,'units'=>'mm','oneclick_compatible'=>false,'relations'=>data.map { |r| r.reject { |k,_| %w[signature output_fingerprint catalog].include?(k) } },'features'=>features}))
      result('Đã xuất JSON tham chiếu; OneClick chưa được xác minh đọc định dạng này.')
    end
    # Chế độ an toàn: HP LINK removes every observer it added, so nothing of it runs while
    # other extensions (OneClick) edit the model. Links are still updated with Cập nhật.
    def safe_mode?
      @safe_mode=(Sketchup.read_default(PREFS,'safe_mode',false)==true rescue false) if @safe_mode.nil?
      @safe_mode
    end
    def toggle_safe_mode
      @safe_mode=!safe_mode?;(Sketchup.write_default(PREFS,'safe_mode',@safe_mode) rescue nil)
      model=Sketchup.active_model
      if @safe_mode then detach_all
      else attach(model) end
      result(@safe_mode ? 'Đã bật chế độ an toàn: HP LINK không theo dõi model nữa (không chạy gì khi OneClick sửa tủ). Bấm Cập nhật khi cần.' : 'Đã tắt chế độ an toàn: HP LINK theo dõi model trở lại.')
    end
    def detach_all
      (@watchers || {}).each_value { |w| (Sketchup.active_model.remove_observer(w) rescue nil) }
      (@selection_watchers || {}).each_value { |w| (Sketchup.active_model.selection.remove_observer(w) rescue nil) }
      (@entity_watchers || {}).each_value { |collection,w| (collection.remove_observer(w) rescue nil) if w }
      @watchers={};@selection_watchers={};@entity_watchers={}
      (@timers || {}).each_value { |t| UI.stop_timer(t) };@timers={}
    end
    # Removes HP LINK's marks (source_uuid) from OneClick frames / boards written by older
    # versions; relations keep finding them by OneClick's own ids.
    def clear_oneclick_marks
      model=Sketchup.active_model;count=0;queue=model.entities.select { |e| instance?(e) }
      @busy=true;started=false
      model.start_operation('HP LINK: gỡ dấu khỏi đối tượng OneClick',true);started=true
      until queue.empty?
        e=queue.shift;next if e.get_attribute(DICT,'generated',false)
        if e.get_attribute(DICT,'source_uuid') && e.attribute_dictionary('fuji_dict')
          e.delete_attribute(DICT,'source_uuid')
          dict=e.attribute_dictionary(DICT);e.attribute_dictionaries.delete(DICT) if dict && dict.length==0
          count+=1
        end
        entities(e).each { |c| queue << c if instance?(c) }
      end
      model.commit_operation;started=false
      result("Đã gỡ dấu HP LINK khỏi #{count} đối tượng OneClick. Liên kết vẫn được nhận lại theo mã của OneClick.")
    rescue StandardError
      model.abort_operation if started;raise
    ensure
      @busy=false
    end
    def attach(model)
      return if safe_mode?
      @watchers ||= {};return if @watchers[model.object_id]
      watcher=Watcher.new;model.add_observer(watcher);@watchers[model.object_id]=watcher
      selection_watcher=SelectionWatcher.new;model.selection.add_observer(selection_watcher)
      @selection_watchers ||= {};@selection_watchers[model.object_id]=selection_watcher
      watch_entities(model,model.entities)
      (@relation_presence||={})[model.object_id]=!records(model).empty?
      schedule(model)
    rescue StandardError,ScriptError => e
      Sketchup.status_text="HP LINK: #{e.message}"
    end
    def transaction_state(model,open)
      (@open_transactions||={})[model.object_id]=open
      @undo_pending=false if open && !@busy
    end
    def undo_changed(model)
      transaction_state(model,false);@undo_pending=true
      timer=(@timers||={}).delete(model.object_id);UI.stop_timer(timer) if timer
      Sketchup.status_text='HP LINK: Undo/Redo đã đổi model; bấm Cập nhật để kiểm tra.'
    end
    # "Tự cập nhật liên kết sau mỗi thao tác" (auto_update setting). Off by default: HP LINK
    # does not touch the model while OneClick resizes / redraws a cabinet, and editing stays
    # smooth; the user presses Cập nhật when done.
    def auto_update?
      if @auto_update.nil?
        @auto_update=begin
          Operations.policy(Workflow.settings(stored_config || {}))['auto_update'].to_f>0
        rescue StandardError,ScriptError
          false
        end
      end
      @auto_update
    end
    def reset_auto_update;@auto_update=nil;end
    # Entity events only collect which boards changed; the work happens once, later.
    def touched(model,collection,structural,entity=nil)
      return if @busy
      # Without auto update an edit only needs one "bấm Cập nhật" hint, not work per entity
      # (OneClick redraws send thousands of events).
      return schedule(model) unless auto_update?
      id=model.object_id;state=(@pending_changes ||= {})[id] ||= {pids:{},structural:false}
      if structural then state[:structural]=true
      elsif entity
        owner=instance?(entity) ? entity : (collection.respond_to?(:parent) ? collection.parent : nil)
        if instance?(owner) then state[:pids][owner.persistent_id]=true
        elsif owner.is_a?(Sketchup::ComponentDefinition) then owner.instances.each { |i| state[:pids][i.persistent_id]=true }
        end
      end
      schedule(model)
    end
    def schedule(model)
      return if @busy || @undo_pending
      @relation_presence ||= {}
      @relation_presence[model.object_id]=!records(model).empty? unless @relation_presence.key?(model.object_id)
      return unless @relation_presence[model.object_id]
      unless auto_update?
        return if (@change_noted ||= {})[model.object_id]
        @change_noted[model.object_id]=true
        Sketchup.status_text='HP LINK 3: model đã thay đổi — bấm Cập nhật để cập nhật liên kết.'
        return
      end
      @timers ||= {};id=model.object_id
      UI.stop_timer(@timers[id]) if @timers[id]
      # Wait until the model is idle (OneClick redraws in several steps).
      @timers[id]=UI.start_timer(1.5,false) do
        @timers.delete(id)
        next unless model==Sketchup.active_model
        if (@open_transactions||{})[id]
          schedule(model);next
        end
        changes=(@pending_changes ||= {}).delete(id) || {pids:{},structural:true}
        pids=changes[:pids]
        only=changes[:structural] ? nil : lambda { |r| (r['a']+r['b']).any? { |pid| pids[pid] } }
        begin;update(model,true,nil,only);rescue StandardError => e;Sketchup.status_text='HP LINK: '+e.message;end
      end
    end
    def result(text)
      @dialog.execute_script("window.HPLinkNativeResult(#{JSON.generate(text)})") if @dialog && @dialog.visible?
      text
    end
    def safe_call
      panel_memo_reset
      warn_old_plugin
      migrate_legacy!(Sketchup.active_model)
      yield
    rescue StandardError => e
      if @dialog && @dialog.visible?;result('Lỗi: '+e.message);else UI.messagebox('HP LINK: '+e.message);end
    end
    # The window keeps the size and place the user gave it (preferences_key remembers them):
    # every page lays itself out for the width it has, so switching pages no longer makes
    # the window jump between 520 and 1250 px.
    def resize_page(_page);end
    def show(page='auto')
      attach(Sketchup.active_model)
      @desired_page=page
      if @dialog && @dialog.visible?
        resize_page(page);@dialog.execute_script("window.HPLinkNavigate(#{JSON.generate(page)})");@dialog.bring_to_front;selection_changed;return
      end
      @dialog=UI::HtmlDialog.new(dialog_title:'HP LINK 3 — liên kết gỗ',preferences_key:'HP_LINK3_DIALOG',scrollable:true,resizable:true,width:560,height:800,min_width:440,min_height:420,style:UI::HtmlDialog::STYLE_DIALOG)
      @dialog.set_file(File.join(__dir__,'ui','index.html'))
      @dialog.add_action_callback('hp_link_ready') do |_,*|
        safe_call do
          @dialog.execute_script("window.HPLinkBoot(#{JSON.generate({'config'=>stored_config,'page'=>@desired_page,'selection'=>selection_info})})")
          relation_status
        end
      end
      @dialog.add_action_callback('hp_link_config') { |_,json| safe_call { store_config(checked_payload(json)) } }
      @dialog.add_action_callback('hp_link_page') { |_,mode| resize_page(mode.to_s) }
      @dialog.add_action_callback('hp_link_selection') { |_,*| selection_changed }
      @dialog.add_action_callback('hp_link_auto') { |_,json,dry| safe_call { auto_execute(checked_payload(json),dry==true || dry=='true') } }
      @dialog.add_action_callback('hp_link_pick') do |_,json|
        safe_call do
          payload=checked_payload(json)
          raise ArgumentError, 'Mẫu chưa hỗ trợ tạo liên kết' unless Operations.supported?(payload.fetch('template'),payload.fetch('catalog',[]))
          @pair_tool=PairTool.new(payload);Sketchup.active_model.select_tool(@pair_tool)
          result('Bấm lần lượt tấm A và tấm B trong model. Esc để thoát công cụ.')
        end
      end
      @dialog.add_action_callback('hp_link_apply') do |_,json,dry|
        safe_call do
          raise ArgumentError, 'Cấu hình quá lớn' if json.to_s.bytesize>1_048_576
          apply(JSON.parse(json),dry==true || dry=='true')
        end
      end
      @dialog.add_action_callback('hp_link_relations') { |_,*| safe_call { relation_status } }
      @dialog.add_action_callback('hp_link_refresh_settings') { |_,json| safe_call { config=check_config(checked_payload(json));Operations.policy(Workflow.settings(config));store_config(config);update } }
      @dialog.add_action_callback('hp_link_refresh_template') { |_,json| safe_call { refresh_template(checked_payload(json)) } }
      @dialog.add_action_callback('hp_link_repair') { |_,json| safe_call { repair_relation(checked_payload(json)) } }
      @dialog.add_action_callback('hp_link_update') { |_,*| safe_call { update_command } }
      @dialog.add_action_callback('hp_link_delete_relation') { |_,json| safe_call { delete_relation(checked_payload(json)) } }
      @dialog.add_action_callback('hp_link_delete_station') { |_,*| safe_call { delete_station_command } }
      @dialog.add_action_callback('hp_link_remove') { |_,*| safe_call { remove_command } }
      @dialog.add_action_callback('hp_link_move') { |_,*| safe_call { move_station_command } }
      @dialog.add_action_callback('hp_link_tool_options') do |_,json|
        safe_call do
          @pair_tool.update_options(checked_payload(json).slice('glue_all_edges','face_sign','placement','replace_existing')) if @pair_tool
        end
      end
      @dialog.add_action_callback('hp_link_flip') { |_,whole| safe_call { flip_face_command(whole==true || whole=='true') } }
      @dialog.add_action_callback('hp_link_audit_oneclick') { |_,*| safe_call { Audit.export_oneclick } }
      @dialog.add_action_callback('hp_link_export') { |_,*| safe_call { export_features } }
      @dialog.add_action_callback('hp_link_audit') { |_,*| safe_call { Audit.export } }
      @dialog.add_action_callback('hp_link_save_file') do |_,name,text|
        safe_call do
          raise ArgumentError, 'File cấu hình quá lớn' if text.to_s.bytesize>1_048_576
          basename=File.basename(name.to_s)
          raise ArgumentError, 'Chỉ lưu cấu hình JSON hoặc DATA' unless basename.match?(/\.(json|data)\z/i)
          file=UI.savepanel('Lưu cấu hình HP LINK',nil,basename)
          if file
            File.write(file,text.to_s)
            result('Đã lưu '+File.basename(file))
          end
        end
      end
      @dialog.show
    end
  end
  require_relative 'output'
  require_relative 'recovery'
  require_relative 'execution'
  require_relative 'deletion'
  require_relative 'picking'
  require_relative 'housekeeping'
  require_relative 'moving'
  require_relative 'refresh'
  require_relative 'labels'
  require_relative 'legacy'
  require_relative 'foreign'
  require_relative 'finder'
  require_relative 'naming'
  unless file_loaded?(__FILE__)
    menu=UI.menu('Extensions').add_submenu('HP LINK 3')
    menu.add_item('Liên kết tự động') { safe_call { show('auto') } }
    menu.add_item('Liên kết thủ công') { safe_call { show('manual') } }
    menu.add_item('Cài đặt liên kết giữa 2 tấm') { safe_call { show('library') } }
    menu.add_item('Cài đặt liên kết khác') { safe_call { show('other') } }
    menu.add_item('Khôi phục liên kết sau resize') { safe_call { show('recovery') } }
    menu.add_item('Cập nhật liên kết') { safe_call { update_command } }
    menu.add_item('Xóa vị trí liên kết (bấm trên model)') { safe_call { delete_station_command } }
    menu.add_item('Xóa tất cả liên kết trong đối tượng') { safe_call { remove_command } }
    menu.add_item('Đảo mặt cam — một vị trí') { safe_call { flip_face_command(false) } }
    menu.add_item('Đảo mặt cam — cả liên kết') { safe_call { flip_face_command(true) } }
    menu.add_item('Di chuyển liên kết') { safe_call { move_station_command } }
    menu.add_item('Khảo sát OneClick (mẫu chuẩn) → JSON') { safe_call { Audit.export_oneclick } }
    menu.add_item('Giảm dung lượng file') { safe_call { reduce_file_size } }
    menu.add_item('Tìm theo ID') { safe_call { find_command } }
    menu.add_item('Đặt tên nhóm') { safe_call { group_name_command } }
    menu.add_item('Gắn nhãn tấm') { safe_call { label_command } }
    menu.add_item('Ẩn / hiện tem') { safe_call { toggle_labels_command } }
    menu.add_item('Xóa tem (đang chọn, hoặc cả file)') { safe_call { remove_labels_command } }
    menu.add_item('Xoay tem (bấm vào tấm)') { safe_call { grain_command } }
    menu.add_item('Gỡ dấu HP LINK khỏi tủ OneClick') { safe_call { clear_oneclick_marks } }
    item=menu.add_item('Chế độ an toàn (không theo dõi model)') { safe_call { toggle_safe_mode } }
    menu.set_validation_proc(item) { safe_mode? ? MF_CHECKED : MF_UNCHECKED }
    menu.add_item('Khảo sát vùng chọn') { safe_call { Audit.export } }
    @toolbar=UI::Toolbar.new('HP LINK 3');@commands=[]
    # Grouped by colour: links (blue), editing links (violet / red), names (green), tags
    # (orange), tools (grey); a separator between the groups.
    [
      ['Liên kết tự động','automatic','Chọn cụm tủ → chọn bộ quy luật → thực hiện',lambda { show('auto') }],
      ['Liên kết thủ công','manual','Chọn mẫu → chọn hai tấm hoặc bấm lần lượt trên model',lambda { show('manual') }],
      ['Cập nhật liên kết','update','Tính lại liên kết theo kích thước hiện tại (đang chọn đối tượng: chỉ đối tượng đó)',lambda { update_command }],
      :separator,
      ['Đảo mặt cam / đổi bên bản lề','flip_face','Bấm vào cam (của HP LINK hoặc plugin khác như OneClick) để đảo sang mặt kia (giữ Ctrl: cả liên kết); bấm vào mặt tấm có cam để chuyển các cam sang mặt đối diện; bấm vào bản lề hoặc cánh để đổi bản lề sang bên kia cánh. Esc để thoát.',lambda { flip_face_command(false) }],
      ['Di chuyển liên kết','move_station','Bấm vào vị trí liên kết (của HP LINK hoặc plugin khác như OneClick), bấm về phía muốn dời rồi nhập khoảng cách (mm). Giữ Ctrl khi chọn: dời cả liên kết. Esc để thoát.',lambda { move_station_command }],
      ['Xóa vị trí liên kết','delete_station','Bấm icon rồi bấm vào cam/chốt/mộng/rãnh cần xóa (của HP LINK hoặc plugin khác như OneClick), kể cả trong group lồng nhau. Esc để thoát.',lambda { delete_station_command }],
      ['Xóa tất cả liên kết trong đối tượng','delete_all','Xóa mọi liên kết HP LINK (và nếu muốn, cả liên kết của plugin khác) trong cụm/tấm đang chọn, hoặc bấm vào cụm trên model (Ctrl: chỉ tấm dưới chuột).',lambda { remove_command }],
      :separator,
      ['Đặt tên nhóm','group_name','Chọn khối tủ → nhập tên nhóm: mọi chi tiết bên trong có tên nhóm, tên chi tiết và ID đánh số tự động theo thứ tự ([82]   Tấm nóc). Chi tiết thêm sau nhận ID khi bấm Cập nhật liên kết.',lambda { group_name_command }],
      ['Tìm theo ID','find','Gõ ID chi tiết (số trong ngoặc vuông ở tên, vd 82) hoặc tên, cách nhau bằng dấu phẩy: chỉ hiện các chi tiết đó. Hiện lại tất cả để bỏ.',lambda { find_command }],
      :separator,
      ['Gắn nhãn tấm','label','Chọn tủ hoặc tấm → gắn tem trên mặt tấm: nhóm, tên chi tiết, vật liệu và mũi tên hướng vân. Nhẹ (mỗi ký tự là 1 component dùng chung, tag HP_NHAN), tự cập nhật khi bấm Cập nhật liên kết.',lambda { label_command }],
      ['Xoay tem','grain','Gõ góc (mặc định 90°; gõ 0 = trở về tự động theo cạnh dài) rồi Enter, bấm vào tấm hoặc tem của tấm: mũi tên hướng vân xoay theo góc đó, chữ luôn nằm ngang dễ đọc. Giữ theo mã tấm OneClick khi dựng lại tủ. Esc để thoát.',lambda { grain_command }],
      ['Ẩn / hiện tem','label_hide','Bật / tắt hiển thị toàn bộ tem HP LINK (tag HP_NHAN). Không xóa gì.',lambda { toggle_labels_command }],
      ['Xóa tem','label_delete','Xóa tem HP LINK của tủ / tấm đang chọn; không chọn gì thì xóa tem cả file. Có thể Ctrl+Z.',lambda { remove_labels_command }],
      :separator,
      ['Cài đặt HP LINK','settings','Cài đặt mẫu liên kết và bộ quy luật',lambda { show('library') }],
      ['Khảo sát OneClick (mẫu chuẩn)','audit','Chọn một tủ đã liên kết bằng OneClick → xuất JSON đầy đủ thuộc tính và hình học các liên kết để HP LINK làm theo.',lambda { Audit.export_oneclick }],
      ['Giảm dung lượng file','slim','Dọn phần thừa của HP LINK (không đụng vật liệu / component của OneClick), rút gọn dữ liệu HP LINK, xóa quan hệ mồ côi. Lưu file sau đó để thấy dung lượng mới.',lambda { reduce_file_size }]
    ].each do |title,icon,tip,action|
      if title==:separator then @toolbar.add_separator;next end
      command=UI::Command.new(title) { safe_call { action.call } }
      command.tooltip=title;command.status_bar_text=tip
      command.small_icon=File.join(__dir__,'icons',icon+'_24.png')
      command.large_icon=File.join(__dir__,'icons',icon+'_32.png')
      @commands << command;@toolbar.add_item(command)
    end
    @toolbar.restore
    unless (Sketchup.read_default(PREFS,'toolbar_seen',false) rescue true)
      @toolbar.show
      Sketchup.write_default(PREFS,'toolbar_seen',true)
    end
    UI.add_context_menu_handler do |context|
      if Sketchup.active_model.selection.any? { |e| instance?(e) }
        submenu=context.add_submenu('HP LINK 3')
        submenu.add_item('Liên kết tự động theo bộ quy luật') { safe_call { show('auto') } }
        submenu.add_item('Liên kết thủ công từ mẫu') { safe_call { show('manual') } }
        submenu.add_item('Xóa vị trí liên kết đang chọn') { safe_call { delete_picked_station } }
        submenu.add_item('Xóa tất cả liên kết trong đối tượng') { safe_call { remove_command } }
        submenu.add_item('Đảo mặt cam — một vị trí') { safe_call { flip_face_command(false) } }
        submenu.add_item('Đảo mặt cam — cả liên kết') { safe_call { flip_face_command(true) } }
        submenu.add_item('Di chuyển liên kết') { safe_call { move_station_command } }
        submenu.add_item('Đặt tên nhóm') { safe_call { group_name_command } }
        submenu.add_item('Tìm theo ID') { safe_call { find_command } }
        submenu.add_item('Gắn nhãn tấm') { safe_call { label_command } }
        submenu.add_item('Ẩn / hiện tem') { safe_call { toggle_labels_command } }
        submenu.add_item('Xóa tem của đối tượng chọn') { safe_call { remove_labels_command } }
        submenu.add_item('Xoay tem (bấm vào tấm)') { safe_call { grain_command } }
      end
    end
    @app_watcher=AppWatcher.new;Sketchup.add_observer(@app_watcher)
    # An older HP LINK loaded alongside: say so once SketchUp has finished starting.
    UI.start_timer(3,false) { begin;warn_old_plugin;rescue StandardError;end } if old_plugin
    # Never let watching the open model break loading the extension.
    begin;attach(Sketchup.active_model);rescue StandardError,ScriptError => e;puts "HP LINK: #{e.message}";end
    file_loaded(__FILE__)
  end
end
