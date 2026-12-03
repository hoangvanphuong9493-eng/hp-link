# encoding: UTF-8
module HPLink3
  module Core
    module_function
    def supported?(template,catalog=[],trail=[])
      return false unless template.is_a?(Hash)
      return true if %w[Cam Khoan Dogbone].include?(template['family'])
      return template['oneclick_type']=='chot_dot' if template['family']=='Tùy chỉnh'
      return false unless template['family']=='Tổ hợp'
      return false if trail.include?(template['id']) || trail.length>=8
      %w[end_connector.config_id middle_connector.config_id].all? do |key|
        child=catalog.find { |t| t['id']==field(template,key) }
        child && supported?(child,catalog,trail+[template['id']])
      end
    end
    def stamp_station(features,start,index,offsets,placement,span)
      placement ||= {};prefix=placement.fetch('station_prefix','row')
      suffix=placement['mode']=='single' ? 'single' : offsets.length==1 ? 'center' : index==0 ? 'first' : index==offsets.length-1 ? 'last' : "middle:#{index}"
      features[start..-1].each { |f| f['station']=prefix+':'+suffix;f['station_ratio']=offsets[index]/span }
    end
    def placement_positions(c,template,placement=nil)
      placement ||= {}
      if placement['positions']
        result=placement['positions'].map { |v| Float(v) }
      elsif placement['mode']=='single'
        result=[placement.key?('ratio') ? Float(placement['ratio'])*c[:span] : number(placement.fetch('distance'),vars(c,:a))]
      else
        key=template['family']=='Cam' ? 'distance_l1' : 'distance_l'
        source=placement.key?('edge_distance') ? placement['edge_distance'] : field(template,key,50)
        offset=number(source,vars(c,:a))
        # OneClick measures a dogbone's L to the near end of the slot, not to its centre.
        offset+=number(field(template,'distance_l1',60),vars(c,:a))/2.0 if template['family']=='Dogbone'
        if placement['count']
          # Manual "Tạo một dãy vị trí" with an explicit count overrides the template range.
          count=Integer(placement['count'])
          raise ArgumentError, 'Số vị trí phải từ 1 đến 50' unless count.between?(1,50)
          raise ArgumentError, 'Khoảng cách tới mép vượt đoạn tiếp xúc' if count>1 && 2*offset>=c[:span]
          result=count==1 ? [c[:span]/2.0] : Array.new(count) { |i| offset+i*(c[:span]-2*offset)/(count-1) }
        else
          result=positions(c[:span],offset,field(template,'distance_range','200:1,600:2,1200:3'))
        end
      end
      raise ArgumentError, 'Vị trí nằm ngoài đoạn tiếp xúc' if result.empty? || result.length>200 || result.any? { |v| !v.finite? || v<0 || v>c[:span] }
      result
    end
    def validation_points(feature)
      feature['verification_points'] || feature_outline(feature)
    end
    def rectangle(center,u,v,length,width)
      [[-1,-1],[1,-1],[1,1],[-1,1]].map { |x,y| add(center,add(mul(u,x*length/2),mul(v,y*width/2))) }
    end
    def relief_outline(center,u,v,length,width,radius)
      raise ArgumentError, 'Dao quá lớn cho rãnh dogbone' unless radius>0 && [length,width].min>2*Math.sqrt(2)*radius
      corners=[[-length/2,-width/2],[length/2,-width/2],[length/2,width/2],[-length/2,width/2]]
      points=[];d=radius/Math.sqrt(2)
      corners.each_with_index do |corner,i|
        previous=corners[(i-1)%4];following=corners[(i+1)%4]
        e1=unit([corner[0]-previous[0],corner[1]-previous[1],0])
        e2=unit([following[0]-corner[0],following[1]-corner[1],0])
        cc=[corner[0]-e1[0]*d+e2[0]*d,corner[1]-e1[1]*d+e2[1]*d]
        first=[corner[0]-e1[0]*2*d,corner[1]-e1[1]*2*d]
        start=Math.atan2(first[1]-cc[1],first[0]-cc[0])
        9.times do |j|
          angle=start+j*Math::PI/8
          x=cc[0]+radius*Math.cos(angle);y=cc[1]+radius*Math.sin(angle)
          points << add(center,add(mul(u,x),mul(v,y)))
        end
      end
      points
    end
    # Extent of features along the joint (mm from the joint start): hole and slot outlines.
    def seam_extent(features,c)
      values=features.flat_map do |f|
        at=dot(sub(f['center'] || f['points'].first,c[:base]),c[:seam])
        # Nominal outline (slot without the corner relief the cutter overruns).
        f['kind']=='circle' ? [at-f['diameter']/2.0,at+f['diameter']/2.0] : (f['verification_points'] || f['points']).map { |q| dot(sub(q,c[:base]),c[:seam]) }
      end
      [values.min,values.max]
    end
    def apart?(x,y);x[1]<=y[0]+1.0e-6 || y[1]<=x[0]+1.0e-6;end
    # Mẫu tổ hợp on one joint: an end joint at "Cách hai đầu" from each end and the middle
    # joint at the centre. A short joint keeps what fits instead of failing: the middle joint
    # only when it stays clear of both end joints, one end joint at the centre when the two
    # would touch (a 50–170 mm strip still gets its cam).
    def pattern_row(c,ends,middle,edge,face_sign,catalog,trail)
      span=c[:span];raise ArgumentError, 'Đoạn tiếp xúc quá ngắn' unless span>0
      if edge>0 && span>2*edge
        first=generate(c,ends,face_sign,catalog,{'positions'=>[edge],'station_prefix'=>'ends'},trail)
        last=generate(c,ends,face_sign,catalog,{'positions'=>[span-edge],'station_prefix'=>'ends'},trail)
        if apart?(seam_extent(first,c),seam_extent(last,c))
          row=generate(c,ends,face_sign,catalog,{'positions'=>[edge,span-edge],'station_prefix'=>'ends'},trail)
          centre=generate(c,middle,face_sign,catalog,{'positions'=>[span/2],'station_prefix'=>'middle'},trail)
          box=seam_extent(centre,c)
          return row+centre if apart?(box,seam_extent(first,c)) && apart?(box,seam_extent(last,c))
          return row
        end
      end
      generate(c,ends,face_sign,catalog,{'positions'=>[span/2],'station_prefix'=>'ends'},trail)
    end
    def generate_advanced(c,t,face_sign,catalog,placement,trail)
      raise ArgumentError, 'Mẫu tổ hợp bị lặp tham chiếu' if trail.include?(t['id']) || trail.length>=8
      trail=trail+[t['id']]
      val=lambda { |key,owner,default| number(field(t,key,default),vars(c,owner)) }
      if t['family']=='Tổ hợp'
        ends=catalog.find { |x| x['id']==field(t,'end_connector.config_id',field(t,'end_template')) }
        middle=catalog.find { |x| x['id']==field(t,'middle_connector.config_id',field(t,'middle_template')) }
        raise ArgumentError, 'Thiếu mẫu liên kết đầu hoặc giữa' unless ends && middle
        raise ArgumentError, 'Liên kết ở góc chưa được hỗ trợ trong HP LINK' if field(t,'hole_at_corner',false)
        edge=number((placement||{})['edge_distance'] || field(t,'edge_distance',50),vars(c,:a))
        if (placement||{})['mode']=='single'
          at=placement_positions(c,t,placement)
          result=generate(c,middle,face_sign,catalog,{'positions'=>at,'station_prefix'=>'single'},trail)
        else
          result=pattern_row(c,ends,middle,edge,face_sign,catalog,trail)
        end
        validate_features(result,c);return result
      end
      raise ArgumentError, 'Mẫu chưa có bộ tạo hình học' unless supported?(t,catalog)
      offsets=placement_positions(c,t,placement);features=[]
      seam=c[:seam];na=mul(c[:a][:normal],face_sign)
      offsets.each_with_index do |s,index|
        feature_start=features.length
        p=add(c[:base],mul(seam,s))
        if t['family']=='Dogbone'
          length=val.call('distance_l1',:a,60);height=val.call('distance_l2',:a,10)
          clearance=val.call('tolerance',:b,0);extra=val.call('extra_grooves',:b,0)
          depth=val.call('female_depth',:b,13);tool=val.call('tool.toolDiameter',:b,5)
          tool_depth=val.call('tool.cutDepth',:b,depth);passes=val.call('tool.cutPass',:b,1)
          raise ArgumentError, 'Dogbone: Sâu âm và Độ sâu dao phải bằng nhau; sửa trong cài đặt mẫu để đồng bộ.' if (tool_depth-depth).abs>1.0e-6
          raise ArgumentError, 'Số lượt cắt dogbone phải là số nguyên từ 1 đến 200' unless passes==passes.to_i && passes.between?(1,200)
          raise ArgumentError, 'Mộng hoặc nới rãnh không hợp lệ' unless length>0 && height>0 && clearance>=0 && extra>=0
          raise ArgumentError, 'Sâu âm phải lớn hơn 0, không vượt tấm nhận và đủ chiều cao mộng' unless depth>0 && depth<=c[:b][:thickness] && height<=depth
          v=mul(c[:a][:normal],dot(cross(seam,c[:a][:normal]),c[:into_b])>=0 ? 1 : -1)
          # As in OneClick: the female slot is L1 long; the male tab is L1 minus the
          # "nới dài rãnh" clearance on each side (Dogbone 60: slot 60, tab 55 x 10).
          width=c[:a][:thickness]+clearance;slot_length=length;tab=length-2*extra
          raise ArgumentError, 'Dogbone: L1 phải lớn hơn 2 × nới dài rãnh' unless tab>0
          nominal=rectangle(p,seam,v,slot_length,width)
          # Corner relief may extend beyond the nominal rectangle by the cutter radius.
          # Nominal points must still be on stock. This is explicit tool overrun, not extra stock.
          features << {'kind'=>'profile','points'=>relief_outline(p,seam,v,slot_length,width,tool/2),
            'verification_points'=>nominal,'normal'=>c[:into_b],'depth'=>depth,'owner'=>'b','name'=>'Dogbone âm',
            'tool'=>field(t,'tool.toolName',''),'tool_diameter'=>tool,'cut_type'=>field(t,'tool.cutType','pocket'),
            'cut_passes'=>passes.to_i,'female_depth'=>depth,'tool_cut_depth'=>tool_depth,
            'relief_overrun'=>true,'nominal_length'=>slot_length,'nominal_width'=>width}
          top=add(p,mul(na,c[:a][:thickness]/2));center=add(top,mul(c[:into_b],height/2))
          features << {'kind'=>'profile','points'=>rectangle(center,seam,c[:into_b],tab,height),
            'verification_points'=>[add(top,mul(seam,-tab/2)),add(top,mul(seam,tab/2))],'tab_width'=>tab,
            'normal'=>mul(na,-1),'depth'=>c[:a][:thickness],'owner'=>'a','name'=>'Biên mộng dương',
            'tool'=>field(t,'tool.toolName',''),'cut_type'=>'outside','reference_only'=>true,
            'stock_extension_mm'=>height,'cut_passes'=>passes.to_i}
          # D1 / D2 beside the slot (L4 / L3 past its ends), on the receiving board: on the
          # slot face, or with "Mặt đối diện" drilled from the board's other face (screw
          # pilot holes driven from outside into the tenon board).
          # Each hole has its own "Mặt đối diện" (holeD1.opposite / holeD2.opposite); the
          # template-wide one of 3.38 still turns both.
          both=field(t,'opposite',false)==true
          [['holeD1','distance_l4',-1],['holeD2','distance_l3',1]].each do |key,lkey,sign|
            opposite=both || field(t,key+'.opposite',false)==true
            diameter=val.call(key+'.diameter',:b,0);next if diameter<=0
            distance=slot_length/2+val.call(lkey,:b,0)
            cut=val.call(key+'.cutDepth',:b,0)
            raise ArgumentError, 'Lỗ kèm dogbone sâu vượt tấm nhận' if cut>c[:b][:thickness]
            at=add(p,mul(seam,sign*distance));into=c[:into_b]
            if opposite then at=add(at,mul(into,c[:b][:thickness]));into=mul(into,-1) end
            features << circle(at,into,diameter,cut,'b',key,field(t,key+'.toolName',''),field(t,key+'.cutType','drill'))
          end
        elsif t['oneclick_type']=='chot_dot'
          diameter=val.call('holeD.diameter',:b,5);depth=val.call('holeD.cutDepth',:b,13)
          above=val.call('above_side_number',:a,0);below=val.call('under_side_number',:a,1)
          raise ArgumentError, 'Số lỗ đợt phải là số nguyên 0–20' unless [above,below].all? { |n| n==n.to_i && n.between?(0,20) }
          raise ArgumentError, 'Sâu chốt đợt vượt tấm nhận' if depth>c[:b][:thickness]
          pitch=val.call('distance_l1',:a,32);gap=val.call('distance_l2',:a,4)
          raise ArgumentError, 'Bước chốt đợt và khoảng hở phải không âm' if pitch<=0 || gap<0
          [[above,1],[below,-1]].each do |count,sign|
            count.to_i.times do |i|
              delta=sign*(c[:a][:thickness]/2+gap+diameter/2+i*pitch)
              center=add(p,mul(c[:a][:normal],delta))
              features << circle(center,c[:into_b],diameter,depth,'b',sign>0 ? 'Chốt đợt trên' : 'Chốt đợt dưới',field(t,'holeD.toolName',''))
            end
          end
        end
        stamp_station(features,feature_start,index,offsets,placement,c[:span])
      end
      raise ArgumentError, 'Mẫu không tạo được đặc trưng nào' if features.empty?
      validate_features(features,c);features
    end
    def plane_polygon(feature)
      points=feature_outline(feature);origin=points.first
      n=feature['normal'];u=unit(sub(points[1],origin));v=cross(n,u)
      [origin,u,v,points.map { |p| d=sub(p,origin);[dot(d,u),dot(d,v)] }]
    end
    def point_in_polygon?(point,polygon)
      inside=false;j=polygon.length-1
      polygon.each_with_index do |pi,i|
        pj=polygon[j]
        if (pi[1]>point[1])!=(pj[1]>point[1]) && point[0]<(pj[0]-pi[0])*(point[1]-pi[1])/(pj[1]-pi[1])+pi[0]
          inside=!inside
        end
        j=i
      end
      inside
    end
    def segment_distance_2d(p,a,b)
      dx=b[0]-a[0];dy=b[1]-a[1];len=dx*dx+dy*dy
      return Math.hypot(p[0]-a[0],p[1]-a[1]) if len<1.0e-12
      t=[0.0,[1.0,((p[0]-a[0])*dx+(p[1]-a[1])*dy)/len].min].max
      Math.hypot(p[0]-a[0]-t*dx,p[1]-a[1]-t*dy)
    end
    def crossing_segments?(a,b,c,d)
      cross2=lambda { |p,q,r| (q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0]) }
      cross2.call(a,b,c)*cross2.call(a,b,d)<-1.0e-8 && cross2.call(c,d,a)*cross2.call(c,d,b)<-1.0e-8
    end
    def validate_profile_collisions(features)
      # Hinge pilot holes (kind holes) are checked as the round holes they are.
      list=features.reject { |f| f['annotation'] }.flat_map { |f| f['kind']=='holes' ? f['points'].map { |q| f.merge('kind'=>'circle','center'=>q) } : [f] }
      list.combination(2).each do |a,b|
        next unless a['owner']==b['owner'] && dot(a['normal'],b['normal']).abs>0.99999
        next if a['kind']=='circle' && b['kind']=='circle'
        if a['kind']=='circle';a,b=b,a;end
        origin,u,v,polygon=plane_polygon(a)
        other=b['kind']=='circle' ? b['center'] : b['points'].first
        next if dot(sub(other,origin),a['normal']).abs>0.01
        if b['kind']=='circle'
          d=sub(b['center'],origin);p=[dot(d,u),dot(d,v)]
          overlap=point_in_polygon?(p,polygon) || polygon.each_index.any? { |i| segment_distance_2d(p,polygon[i],polygon[(i+1)%polygon.length])<b['diameter']/2-0.01 }
        else
          vertices=b['points'].map { |p| d=sub(p,origin);[dot(d,u),dot(d,v)] }
          overlap=vertices.any? { |p| point_in_polygon?(p,polygon) } || polygon.any? { |p| point_in_polygon?(p,vertices) } || polygon.each_index.any? do |i|
            vertices.each_index.any? { |j| crossing_segments?(polygon[i],polygon[(i+1)%polygon.length],vertices[j],vertices[(j+1)%vertices.length]) }
          end
        end
        raise ArgumentError, 'Biên mộng/rãnh xung đột với liên kết khác' if overlap
      end
    end
  end
end
