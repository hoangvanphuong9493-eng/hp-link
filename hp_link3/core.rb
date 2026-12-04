# encoding: UTF-8
# Pure geometry in millimetres. Does not depend on SketchUp.
module HPLink3
  module Core
    module_function
    def add(a, b); a.zip(b).map { |x, y| x + y }; end
    def sub(a, b); a.zip(b).map { |x, y| x - y }; end
    def mul(a, k); a.map { |x| x * k }; end
    def dot(a, b); a.zip(b).sum { |x, y| x * y }; end
    def length(a); Math.sqrt(dot(a, a)); end
    def cross(a, b); [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]]; end
    def unit(a)
      l = length(a)
      raise ArgumentError, 'Trục không hợp lệ' if l < 1.0e-8
      mul(a, 1.0/l)
    end
    def number(source, vars = {})
      source = source.to_s.strip
      raise ArgumentError, 'Công thức trống/quá dài' if source.empty? || source.length > 256
      rest = source.dup
      tokens = []
      until rest.empty?
        rest = rest.lstrip
        break if rest.empty?
        token = rest[/\A(?:\d+(?:\.\d*)?|\.\d+|[a-z][a-z0-9_]*|[+*\-\/()])/i]
        raise ArgumentError, 'Ký tự công thức không hợp lệ' unless token
        tokens << token
        rest = rest[token.length..-1]
      end
      parser = Formula.new(tokens, vars)
      value = parser.expression
      raise ArgumentError, 'Công thức không hợp lệ' unless parser.done? && value.finite?
      value
    end
    class Formula
      def initialize(tokens, vars); @tokens = tokens; @vars = vars; @i = 0; @depth = 0; end
      def done?; @i == @tokens.length; end
      def peek; @tokens[@i]; end
      def take; t = peek; @i += 1; t; end
      def expression
        value = product
        while ['+', '-'].include?(peek)
          op = take; right = product; value = op == '+' ? value + right : value - right
        end
        value
      end
      def product
        value = atom
        while ['*', '/'].include?(peek)
          op = take; right = atom
          raise ArgumentError, 'Chia cho 0' if op == '/' && right.zero?
          value = op == '*' ? value * right : value / right
        end
        value
      end
      def atom
        @depth += 1
        raise ArgumentError, 'Công thức lồng quá sâu' if @depth > 32
        t = take
        value = if t == '(' 
                  v = expression; raise ArgumentError, 'Thiếu dấu )' unless take == ')'; v
                elsif t == '+' || t == '-'
                  (t == '-' ? -1 : 1) * atom
                elsif t && t.match?(/\A(?:\d+(?:\.\d*)?|\.\d+)\z/)
                  t.to_f
                elsif t && %w[w h pt pt_a pt_b].include?(t) && @vars.key?(t)
                  Float(@vars[t])
                else
                  raise ArgumentError, "Biến/công thức không hợp lệ: #{t}"
                end
        @depth -= 1
        value
      end
    end
    def positions(span, offset, range, max_gap = 400.0)
      table = range.to_s.split(',').map do |row|
        match = row.strip.match(/\A(\d+(?:\.\d+)?):(\d+)\z/)
        raise ArgumentError, 'Phạm vi số lượng không hợp lệ' unless match
        [Float(match[1]), Integer(match[2])]
      end
      raise ArgumentError, 'Phạm vi trống' if table.empty?
      table.each_with_index do |(limit, count), i|
        raise ArgumentError, 'Ngưỡng/số lượng không hợp lệ' unless limit > 0 && count.between?(1, 200)
        raise ArgumentError, 'Ngưỡng phải tăng' if i > 0 && (limit <= table[i-1][0] || count < table[i-1][1])
      end
      raise ArgumentError, 'Khoảng mép phải không âm' if offset < 0
      row = table.find { |limit, _| span <= limit }
      count = row ? row[1] : [table.last[1], ((span-2*offset)/max_gap).ceil + 1].max
      raise ArgumentError, 'Khoảng mép vượt vùng tiếp xúc' if count>1 && 2*offset>=span
      raise ArgumentError, 'Quá nhiều vị trí' if count > 200
      count == 1 ? [span/2.0] : Array.new(count) { |i| offset + i*(span-2*offset)/(count-1) }
    end
    # A rectangular panel is an orthonormal frame plus physical dimensions.
    def panel(center, axes, sizes)
      sizes=sizes.map { |s| Float(s) }
      axes = axes.map { |a| unit(a) }
      raise ArgumentError, 'Không hỗ trợ shear' unless axes.combination(2).all? { |a,b| dot(a,b).abs < 1.0e-5 }
      raise ArgumentError, 'Kích thước tấm không hợp lệ' unless sizes.all? { |s| s > 0 && s.finite? }
      thickness_axis = sizes.each_index.min_by { |i| sizes[i] }
      { center: center, axes: axes, sizes: sizes, ti: thickness_axis, normal: axes[thickness_axis], thickness: sizes[thickness_axis] }
    end
    def radius(panel, axis)
      panel[:axes].each_with_index.sum { |a,i| dot(a,axis).abs*panel[:sizes][i]/2.0 }
    end
    # Edge-to-face contact of A on B. A board cut away square (parts: its rectangles) is
    # checked on its real outline: when the bounding box puts the joint in a notch, the
    # contact is looked for between the rectangles instead.
    def contact(a, b, tolerance = 0.3)
      return box_contact(a,b,tolerance) unless a[:parts] || b[:parts]
      error=nil
      begin
        c=box_contact(a,b,tolerance)
        return c if real_contact?(c)
      rescue ArgumentError => e
        error=e
      end
      best=nil
      (a[:parts] || [a]).product(b[:parts] || [b]).each do |pa,pb|
        c=(box_contact(pa,pb,tolerance) rescue nil)
        best=c if c && real_contact?(c,a,b) && (!best || c[:span]>best[:span])
      end
      raise(error || ArgumentError.new('Hai tấm không tiếp xúc ở cạnh–mặt (chỗ khuyết của tấm)')) unless best
      # The whole boards stay known: a hole may sit on another rectangle of the same board
      # (validate_features), e.g. the cam 34.5 mm in from an end notched 17.5 mm deep.
      best.merge(whole:{a:a,b:b})
    end
    # The joint line lies on material of both boards: just inside A's edge and on B's face.
    def real_contact?(c,a=c[:a],b=c[:b])
      [0.02,0.5,0.98].all? do |t|
        p=add(c[:base],mul(c[:seam],c[:span]*t))
        in_parts?(a,add(p,mul(c[:into_a],1.0))) && in_parts?(b,p)
      end
    end
    def in_parts?(panel,point)
      return true unless panel[:parts]
      panel[:parts].any? do |part|
        part[:axes].each_index.all? { |i| i==part[:ti] || dot(sub(point,part[:center]),part[:axes][i]).abs<=part[:sizes][i]/2.0+0.5 }
      end
    end
    def box_contact(a, b, tolerance = 0.3)
      na, nb = a[:normal], b[:normal]
      raise ArgumentError, 'Chỉ hỗ trợ tiếp xúc cạnh–mặt vuông góc' unless dot(na,nb).abs < 1.0e-5
      ai = a[:axes].each_index.find { |i| i != a[:ti] && dot(a[:axes][i],nb).abs > 0.99999 }
      raise ArgumentError, 'Hai tấm không có trục tiếp xúc phù hợp' unless ai
      # Keep the datum tied to A's local axis, including mirrored instances.
      seam_index=a[:axes].each_index.find { |i| i!=a[:ti] && i!=ai }
      seam = a[:axes][seam_index]
      ca, cb = dot(a[:center],nb), dot(b[:center],nb)
      ar, br = a[:sizes][ai]/2.0, b[:thickness]/2.0
      overlap = [ca+ar,cb+br].min-[ca-ar,cb-br].max
      inside = [ca-ar,ca+ar].any? { |x| x>=cb-br-tolerance && x<=cb+br+tolerance }
      # B runs on past A at both of A's faces (a rail going on beside the divider): A ends in
      # B. Two boards merely overlapping at a corner keep the plain edge-to-face rule.
      ta = dot(a[:center],na); tb = dot(b[:center],na); rb = radius(b,na)
      through = tb-rb < ta-a[:thickness]/2.0-tolerance && tb+rb > ta+a[:thickness]/2.0+tolerance
      if overlap > tolerance && inside && through
        # A is drawn running into B (a divider notched round a rail, boards drawn overlapping):
        # the joint is on B's face turned to A's body, never on B's far (outer) face.
        plane = ca >= cb ? cb+br : cb-br
      else
        pair = [ca-ar,ca+ar].product([cb-br,cb+br]).min_by { |x,y| (x-y).abs }
        raise ArgumentError, 'Hai tấm không tiếp xúc ở cạnh–mặt' if (pair[0]-pair[1]).abs > tolerance
        plane = pair[1]
      end
      thick_center = dot(a[:center],na)
      if (thick_center-dot(b[:center],na)).abs + a[:thickness]/2.0 > radius(b,na) + tolerance
        raise ArgumentError, 'Tấm nhận không bao phủ chiều dày tấm cạnh'
      end
      start = [dot(a[:center],seam)-radius(a,seam),dot(b[:center],seam)-radius(b,seam)].max
      finish = [dot(a[:center],seam)+radius(a,seam),dot(b[:center],seam)+radius(b,seam)].min
      raise ArgumentError, 'Không có đoạn tiếp xúc' if finish-start <= tolerance
      base = add(add(mul(nb,plane),mul(na,thick_center)),mul(seam,start))
      { a: a, b: b, seam: seam, span: finish-start, base: base,
        into_a: mul(nb,ca >= plane ? 1 : -1), into_b: mul(nb,cb >= plane ? 1 : -1) }
    end
    def field(template, key, fallback = nil)
      f = template.fetch('fields').find { |entry| entry['key'] == key }
      f ? f['value'] : fallback
    end
    def circle(center, normal, diameter, depth, owner, name, tool = '', cut = 'drill')
      raise ArgumentError, "#{name}: đường kính/độ sâu không hợp lệ" unless diameter > 0 && depth > 0
      { 'kind'=>'circle', 'center'=>center, 'normal'=>unit(normal), 'diameter'=>diameter, 'depth'=>depth, 'owner'=>owner, 'name'=>name, 'tool'=>tool, 'cut_type'=>cut }
    end
    def capsule(center, u, v, full_length, width, depth, owner, name, tool = '')
      raise ArgumentError, 'Rãnh không hợp lệ' unless full_length >= width && width > 0 && depth > 0
      points=[];r=width/2.0;half=(full_length-width)/2.0
      [[half,-Math::PI/2],[-half,Math::PI/2]].each do |cx, angle|
        13.times do |i|
          t = angle + i*Math::PI/12
          points << add(center,add(mul(u,cx+r*Math.cos(t)),mul(v,r*Math.sin(t))))
        end
      end
      { 'kind'=>'profile', 'points'=>points, 'normal'=>unit(cross(u,v)), 'depth'=>depth, 'owner'=>owner, 'name'=>name, 'tool'=>tool, 'cut_type'=>'pocket' }
    end
    def vars(c, owner)
      { 'w'=>c[:span], 'h'=>c[:span], 'pt'=>c[owner][:thickness], 'pt_a'=>c[:a][:thickness], 'pt_b'=>c[:b][:thickness] }
    end
    def generate(c, template, face_sign = 1, catalog = [], placement = nil, trail = [])
      generate_raw(c,template,face_sign,catalog,placement,trail).map do |feature|
        next feature if feature['layer']
        role=if feature['stock_extension_mm'];'male'
             elsif template['family']=='Dogbone' && feature['kind']=='profile';'female'
             elsif template['family']=='Cam' && feature['name']=='CAM mặt';'cam'
             else 'pin';end
        defaults={'cam'=>"HP_CAM_D#{format('%g',feature['diameter'] || 0)}",'pin'=>"HP_CHOT_D#{format('%g',feature['diameter'] || 0)}",'male'=>'Fuji_dogbone_male','female'=>'Fuji_dogbone_female'}
        custom=(template['output_layers'] || {})[role].to_s.strip
        layer=custom.empty? ? defaults.fetch(role) : custom
        raise ArgumentError, 'Tên layer không hợp lệ (tối đa 120 ký tự)' if layer.length>120 || layer.match?(/[\x00-\x1f]/)
        feature.merge('layer'=>layer,'layer_role'=>role,'template_id'=>template['id'],'template_name'=>template['name'])
      end
    end
    def generate_raw(c, template, face_sign = 1, catalog = [], placement = nil, trail = [])
      family = template['family']; features=[]
      raise ArgumentError, 'Mặt liên kết không hợp lệ' unless [1,-1].include?(face_sign)
      if ['Dogbone','Tổ hợp','Tùy chỉnh'].include?(family)
        return generate_advanced(c,template,face_sign,catalog,placement,trail)
      end
      unless %w[Cam Khoan Chốt\ âm Lockdowel Tổ\ hợp].include?(family)
        raise ArgumentError, "#{family}: chưa có bộ sinh được nghiệm thu trong RC; có thể cấu hình mẫu và xuất sang OneClick"
      end
      value = lambda { |key, owner, default| number(field(template,key,default),vars(c,owner)) }
      offsets = placement_positions(c,template,placement)
      seam, na = c[:seam], mul(c[:a][:normal],face_sign)
      a_surface = lambda { |p,inset| add(add(p,mul(c[:into_a],inset)),mul(na,c[:a][:thickness]/2)) }
      make_hole = lambda do |key, center, normal, owner, label, side=false|
        dkey = side ? key+'.sideToolDiameter' : key+'.diameter'
        diameter = value.call(dkey,owner,0)
        next if diameter <= 0
        depth = value.call(side ? key+'.sideToolDepth' : key+'.cutDepth',owner,0)
        limit = normal.zip(c[owner][:normal]).sum { |x,y| x*y }.abs > 0.99999 ? c[owner][:thickness] : radius(c[owner],normal)*2
        raise ArgumentError, "#{label}: độ sâu vượt tấm" if depth > limit+1.0e-6
        passes=side ? 1 : number(field(template,key+'.cutPass',1),vars(c,owner))
        raise ArgumentError, "#{label}: số lượt cắt phải là số nguyên từ 1 đến 200" unless passes==passes.to_i && passes.between?(1,200)
        features << circle(center,normal,diameter,depth,owner.to_s,label,field(template,side ? key+'.sideToolName' : key+'.toolName',''),field(template,key+'.cutType','drill')).merge('cut_passes'=>passes.to_i,'item_key'=>field(template,key+'.itemKey',''))
      end
      if family == 'Tổ hợp'
        end_id=field(template,'end_template');middle_id=field(template,'middle_template')
        ends=catalog.find { |t| t['id']==end_id };middle=catalog.find { |t| t['id']==middle_id }
        raise ArgumentError, 'Thiếu mẫu đầu/giữa' unless ends && middle
        # Explicitly reject composites containing unsupported generators.
        [ends,middle].each { |t| raise ArgumentError, 'Tổ hợp này chứa mẫu chưa hỗ trợ tạo hình trong RC' unless %w[Cam Khoan].include?(t['family']) }
        raise ArgumentError, 'Tổ hợp CAM+DOGBONE chỉ được cấu hình và chuyển sang OneClick trong RC'
      end
      offsets.each_with_index do |s,index|
        feature_start=features.length
        p=add(c[:base],mul(seam,s))
        if family == 'Cam'
          make_hole.call('holeD',a_surface.call(p,value.call('distance_l',:a,34.5)),mul(na,-1),:a,'CAM mặt')
          %w[holeD1 holeD2 holeD3].each_with_index do |key,i|
            next if value.call(key+'.diameter',:b,0)<=0 && value.call(key+'.sideToolDiameter',:a,0)<=0
            along = i == 0 ? 0 : value.call('distance_l'+(i+1).to_s,:a,0)
            q=add(p,mul(seam,along))
            # H is measured from the cam face of A, as OneClick does (cam face 1482.5 -> bore 1491 for H 8.5).
            h=value.call('distance_h',:a,c[:a][:thickness]/2)
            raise ArgumentError, 'H nằm ngoài chiều dày tấm' unless h >= 0 && h <= c[:a][:thickness]
            q=add(q,mul(na,c[:a][:thickness]/2-h))
            make_hole.call(key,q,c[:into_b],:b,key+' mặt B')
            make_hole.call(key,q,c[:into_a],:a,key+' cạnh A',true)
          end
        elsif family == 'Khoan'
          make_hole.call('holeD',p,c[:into_b],:b,'Khoan B')
          make_hole.call('holeD1',p,c[:into_a],:a,'Khoan cạnh A')
          # D2 repeats along the seam using L1; offsets are explicit millimetres.
          delta=value.call('distance_l1',:a,32)
          make_hole.call('holeD2',add(p,mul(seam,delta)),c[:into_b],:b,'Khoan D2')
        elsif family == 'Chốt âm'
          d=value.call('diameter',:a,6)
          # Edge-pin bore depth is not present in the uploaded configuration.
          pin_depth=field(template,'pin_depth',nil)
          raise ArgumentError, 'Chốt âm thiếu độ sâu lỗ cạnh. Nhập pin_depth theo phụ kiện trước khi tạo.' unless pin_depth
          features << circle(p,c[:into_a],d,number(pin_depth,vars(c,:a)),'a','Lỗ chốt âm')
          [['holeD1','distance_l1'],['holeD2','distance_l2']].each do |key,lkey|
            width=value.call(key+'.diameter',:b,0); next if width <= 0
            slot_length=value.call(lkey,:b,0);depth=value.call(key+'.cutDepth',:b,0)
            raise ArgumentError, 'Hốc chốt âm sâu vượt tấm' if depth>c[:b][:thickness]
            features << capsule(p,seam,mul(c[:a][:normal],dot(cross(seam,c[:a][:normal]),c[:into_b])>=0 ? 1 : -1),slot_length,width,depth,'b',key,field(template,key+'.toolName',''))
          end
        elsif family == 'Lockdowel'
          raise ArgumentError, 'Lockdowel: cần xác minh datum L1/L2 với phụ kiện; RC chưa sinh rãnh ghép'
        end
        stamp_station(features,feature_start,index,offsets,placement,c[:span])
      end
      raise ArgumentError, 'Không có đặc trưng gia công hoạt động' if features.empty?
      validate_features(features,c)
      features
    end
    def inside_box?(panel,p)
      delta=sub(p,panel[:center])
      panel[:axes].each_with_index.all? { |axis,i| dot(delta,axis).abs <= panel[:sizes][i]/2+0.31 }
    end
    def feature_outline(f)
      return f['points'] if f['kind']=='profile'
      n=f['normal'];u=unit(cross(n,n[0].abs<0.8 ? [1.0,0,0] : [0,1.0,0]));v=cross(n,u)
      Array.new(32) { |i| t=i*2*Math::PI/32;add(f['center'],add(mul(u,Math.cos(t)*f['diameter']/2),mul(v,Math.sin(t)*f['diameter']/2))) }
    end
    def validate_features(features,c)
      features.each do |f|
        panel=c[f['owner'].to_sym];whole=(c[:whole] || {})[f['owner'].to_sym]
        validation_points(f).each do |p|
          next if inside_box?(panel,p)
          # Contact found on one rectangle of a notched board: inside the board's real
          # outline (any of its rectangles) is inside the board.
          next if whole && inside_box?(whole,p) && in_parts?(whole,p)
          raise ArgumentError, "#{f['name']}: vượt biên tấm"
        end
      end
      # Circle collision detection on the same surface; paired edge/face bores are intentional.
      features.combination(2).each do |a,b|
        next unless a['owner']==b['owner'] && a['kind']=='circle' && b['kind']=='circle' && dot(a['normal'],b['normal'])>0.99999
        delta=sub(a['center'],b['center'])
        next if dot(delta,a['normal']).abs>0.01
        raise ArgumentError, 'Hai lỗ gia công chồng nhau' if length(delta) < (a['diameter']+b['diameter'])/2-0.01
      end
      validate_profile_collisions(features)
    end
  end
end
require_relative 'generators'
