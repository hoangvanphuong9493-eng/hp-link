# encoding: UTF-8
# Shared production policy and non-destructive rectangular-panel operations.
require_relative 'core'
module HPLink3
  module Operations
    C=Core
    DEFAULTS={'no_connector_dim'=>90,'no_connector_thick'=>11,'no_edge_thick'=>8,
      'min_edge_banding_length'=>40,'no_fitting_gap'=>20,'hinge_avoidance_clearance'=>10,
      'groove_min_depth'=>1,'num_of_segment'=>96,'cam_face_height'=>1700,'cam_face_datum'=>1,'cam_face_hidden'=>1,'hinge_flap_ratio'=>0,'two_face_offset'=>10,'hinge_shelf_shift'=>60,'auto_update'=>0,'oneclick_edge_attributes'=>1,'output_oneclick_format'=>1,'default_part_thickness'=>17.5,'default_back_thickness'=>10}.freeze
    EDGE_CONTACT_GAP=0.5 # mm: a board this close to an edge face counts as touching it
    HINGE_GAP=10.0       # mm: door-to-carcass clearance still recognised as a hinge position
    OVERLAY_GAP=25.0     # mm: the same for a door covering the side / divider edge
    module_function
    # A hinge side chosen by hand (Đổi bên bản lề): the door may stand up to OVERLAY_GAP from
    # that support in width and depth (a side flush with the door front, a panel of the room
    # beside the door). The rule set itself keeps the strict 10 mm.
    def loose_hinges(on=true)
      before=@loose_hinges;@loose_hinges=on
      yield
    ensure
      @loose_hinges=before
    end
    def hinge_gap;@loose_hinges ? OVERLAY_GAP : HINGE_GAP;end
    def policy(values={})
      DEFAULTS.merge(values || {}).each_with_object({}) do |(key,value),result|
        next unless DEFAULTS.key?(key)
        number=Float(value)
        raise ArgumentError, "Cài đặt #{key} phải là số hữu hạn không âm" unless number.finite? && number>=0
        if key=='num_of_segment'
          raise ArgumentError, 'Số đoạn phải là số nguyên từ 12 đến 720' unless number==number.to_i && number.between?(12,720)
          number=number.to_i
        end
        result[key]=number
      end
    end
    def kind(template)
      return 'connector' unless template.is_a?(Hash)
      return 'groove' if template['oneclick_type']=='groove'
      return 'edge_banding' if template['oneclick_type']=='edge_banding'
      return 'hinge' if template['oneclick_type']=='hinge'
      'connector'
    end
    def supported?(template,catalog=[])
      %w[groove edge_banding hinge].include?(kind(template)) || C.supported?(template,catalog)
    end
    def range(panel,axis)
      center=C.dot(panel[:center],axis);r=C.radius(panel,axis);[center-r,center+r]
    end
    def context(a,b,type='connector')
      return C.contact(a,b) if type=='connector'
      if type=='edge_banding'
        seam=a[:axes].each_with_index.find { |_,i| i!=a[:ti] }.first
        return {a:a,b:b,seam:seam,span:2*C.radius(a,seam),base:a[:center]}
      end
      if type=='hinge'
        c=hinge_contact(a,b)
        raise ArgumentError, 'Cánh và tấm đỡ không ở vị trí lắp bản lề (phủ, giữa hoặc lọt)' unless c
        return c
      end
      raise ArgumentError, 'Rãnh cần hai tấm có mặt lớn vuông góc' unless C.dot(a[:normal],b[:normal]).abs<1.0e-5
      seam=a[:axes].find { |axis| C.dot(axis,a[:normal]).abs<0.1 && C.dot(axis,b[:normal]).abs<0.1 }
      raise ArgumentError, 'Trục rãnh không phù hợp với hai tấm' unless seam
      {a:a,b:b,seam:seam,span:2*C.radius(a,seam),base:a[:center]}
    end
    # "Chiều dài tối thiểu cho liên kết" is measured on the joined edge, as in OneClick:
    # a 60x1600 strip still gets cams along its 1600 edge but none on its 60 ends.
    # Manual links skip the length threshold: the user placed them on purpose (OneClick does the same).
    def connector_reason(c,p,manual=false)
      limit=p['no_connector_dim'];thick=p['no_connector_thick']
      [c[:a],c[:b]].each do |panel|
        return "Không tạo liên kết: dày tấm #{format('%g',panel[:thickness])} < ngưỡng #{format('%g',thick)} mm" if panel[:thickness]+1.0e-6<thick
      end
      return "Không tạo liên kết: chiều dài đoạn liên kết #{format('%g',c[:span].round(1))} < ngưỡng #{format('%g',limit)} mm (Chiều dài tối thiểu cho liên kết)" if !manual && c[:span]+1.0e-6<limit
      nil
    end
    # Drawer boxes and doors move: OneClick does not count them when it checks the room in
    # front of a cam face (a drawer side 13.5 mm from the side panel still gets its cam).
    def movable_part?(p)
      st=p[:oc_sheet_type].to_s;ct=p[:oc_comp_type].to_s
      st.match?(/DRAWER/i) || %w[smart_door DOOR].include?(st) || ct=='door'
    end
    # A board of the same cabinet stands 0.3..gap mm off the face: no room for the fitting.
    # Boards of another cabinet in the selection do not count: each cabinet is assembled on
    # its own (a cam on a side turned to the next cabinet is tightened before they meet).
    def narrow_space?(panel,point,outward,peers,gap)
      return false if gap<=0
      peers.any? do |other|
        next false if other[:path]==panel[:path] || movable_part?(other)
        next false if panel[:scope] && other[:scope] && other[:scope]!=panel[:scope]
        # A finite opposing stock face, never an infinite supporting plane.
        next false unless other[:axes].any? { |axis| C.dot(axis,outward).abs>0.99999 }
        low,_high=range(other,outward);origin=C.dot(point,outward);distance=low-origin
        next false unless distance>0.31 && distance<gap-1.0e-6
        other[:axes].each_with_index.all? do |axis,i|
          C.dot(axis,outward).abs>0.99999 || C.dot(C.sub(point,other[:center]),axis).abs<other[:sizes][i]/2-0.01
        end
      end
    end
    def decorate(features,template,p,role=nil)
      features.map do |f|
        t=template
        if role
          custom=(t['output_layers']||{})[role].to_s.strip
          name=custom.empty? ? {'groove'=>'Fuji Groove','edge_banding'=>'HP_DAN_CANH'}.fetch(role) : custom
          raise ArgumentError, 'Tên layer không hợp lệ (tối đa 120 ký tự)' if name.length>120 || name.match?(/[\x00-\x1f]/)
          f=f.merge('layer'=>name,'layer_role'=>role,'template_id'=>t['id'],'template_name'=>t['name'])
        end
        f.merge('segments'=>p['num_of_segment'])
      end
    end
    # touch: a hand-made groove also takes a board that only touches the face (OneClick cuts
    # the template depth there), up to GROOVE_TOUCH_GAP away.
    GROOVE_TOUCH_GAP=0.5
    def groove_contact(a,b,touch=false)
      c=context(a,b,'groove');nb=b[:normal];na=a[:normal];seam=c[:seam]
      ar=range(a,nb)
      # The male edge must penetrate one finite large face, ending inside the stock.
      face_sign=C.dot(C.sub(a[:center],b[:center]),nb)>=0 ? 1 : -1
      plane=C.dot(b[:center],nb)+face_sign*b[:thickness]/2
      edge=face_sign==1 ? ar[0] : ar[1]
      penetration=(plane-edge)*face_sign
      if touch && penetration>-GROOVE_TOUCH_GAP && penetration<=1.0e-6
        return nil unless face_sign==1 ? ar[1]>plane : ar[0]<plane # A stands on the face, outside B
      else
        return nil unless penetration>1.0e-6 && penetration<b[:thickness]-1.0e-6 && ar[0]<plane && ar[1]>plane
      end
      a_s=range(a,seam);b_s=range(b,seam);start=[a_s[0],b_s[0]].max;finish=[a_s[1],b_s[1]].min
      a_n=range(a,na);b_n=range(b,na)
      return nil unless finish-start>0.01 && [a_n[1],b_n[1]].min-[a_n[0],b_n[0]].max>0.01
      # Whole board thickness must fit inside the host face; a clipped sliver is not a slot.
      return nil unless a_n[0]>=b_n[0]-0.01 && a_n[1]<=b_n[1]+0.01
      c.merge(span:finish-start,start:start,finish:finish,plane:plane,face_sign:face_sign,
        penetration:penetration,into_b:C.mul(nb,-face_sign))
    end
    def groove(a,b,t,p,manual=false)
      c=groove_contact(a,b,manual)
      return [[], manual ? 'Tấm A không chạm / không cắm vào mặt tấm B' : 'Không có cạnh hậu xuyên vào mặt hữu hạn của tấm nhận'] unless c
      if !manual && c[:penetration]+1.0e-6<p['groove_min_depth']
        return [[],"Không tạo rãnh: độ ăn sâu thực #{format('%g',c[:penetration])} < ngưỡng #{format('%g',p['groove_min_depth'])} mm"]
      end
      vars={'w'=>c[:span],'h'=>c[:span],'pt'=>b[:thickness],'pt_a'=>a[:thickness],'pt_b'=>b[:thickness]}
      val=lambda { |key,default| C.number(C.field(t,key,default),vars) }
      extra=val.call('extra_grooves',0);wide=val.call('extra_grooves_width',0)
      depth=val.call('tool.cutDepth',c[:penetration]);diameter=val.call('tool.toolDiameter',5)
      passes=val.call('tool.cutPass',1);cut=C.field(t,'tool.cutType','pocket')
      raise ArgumentError, 'Nới rãnh phải không âm' if extra<0 || wide<0
      # A cut-through template (CẮT ĐỨT 17.7 on 17.5) may go up to 1 mm past the board.
      raise ArgumentError, 'Sâu rãnh phải lớn hơn 0 và không vượt tấm nhận' unless depth>0 && depth<=b[:thickness]+(manual ? 1.0 : 1.0e-6)
      if depth+0.01<c[:penetration]
        raise ArgumentError, 'Độ sâu cài đặt nhỏ hơn độ ăn sâu thực của hậu' unless manual
        depth=c[:penetration] # by hand: the groove takes the board that sits in it
      end
      return [[], 'Không tạo rãnh: độ sâu cài đặt nhỏ hơn ngưỡng sâu rãnh tối thiểu'] if depth+1.0e-6<p['groove_min_depth']
      width=a[:thickness]+wide
      raise ArgumentError, 'Dao rãnh không hợp lệ / lớn hơn chiều rộng rãnh' unless diameter>0 && diameter<=width
      raise ArgumentError, 'Số lượt cắt rãnh phải là số nguyên từ 1 đến 200' unless passes==passes.to_i && passes.between?(1,200)
      raise ArgumentError, 'Kiểu cắt rãnh chưa hỗ trợ' unless %w[pocket pocket2 inside outside on_vector].include?(cut)
      # As OneClick: "nới dài rãnh" is added in full at each end (back 60..1500, extra 3 ->
      # groove 57..1503) and may run past the edge of the receiving board.
      start=c[:start]-extra;finish=c[:finish]+extra
      base=C.add(C.mul(b[:normal],c[:plane]),C.mul(a[:normal],C.dot(a[:center],a[:normal])))
      center=C.add(base,C.mul(c[:seam],(start+finish)/2))
      points=C.rectangle(center,c[:seam],a[:normal],finish-start,width)
      # Checked on the real face of B over the length the back really sits in it: the
      # lengthening may run past B's edge or into a notch of B (a side cut away at the back
      # top for a corner box, BM 1 of A_TUY_N__P_NG_.skp, the back ending at the notch).
      bounds=range(b,c[:seam]);inside=[[c[:start],bounds[0]].max,[c[:finish],bounds[1]].min]
      nominal=C.rectangle(C.add(base,C.mul(c[:seam],inside.sum/2)),c[:seam],a[:normal],inside[1]-inside[0],width)
      feature={'kind'=>'profile','points'=>points,'verification_points'=>nominal,'extra_grooves'=>extra,'normal'=>c[:into_b],'depth'=>depth,'owner'=>'b','name'=>'Rãnh hậu / rãnh giao tấm',
        'tool'=>C.field(t,'tool.toolName',''),'tool_diameter'=>diameter,'cut_type'=>cut,'cut_passes'=>passes.to_i,
        'pocket2_offset'=>val.call('pocket2offset',0),'actual_penetration'=>c[:penetration],'width'=>width,'length'=>finish-start,'color'=>C.field(t,'color','')}
      C.validate_features([feature],c)
      [decorate([feature],t,p,'groove'),nil]
    end
    # Door (a) on a side/divider (b). Returns the overlay type OneClick names A/B/C:
    # A phủ hồi (door covers the side edge), B giữa hồi (covers about half), C lọt hồi (inset).
    def hinge_contact(door,support)
      nd=door[:normal];ns=support[:normal]
      return nil unless C.dot(nd,ns).abs<1.0e-5
      height=C.unit(C.cross(nd,ns))
      # Same direction whichever way the support's faces point (a mirrored side): station
      # names, moves and deleted positions keep meaning top / bottom.
      height=C.mul(height,-1) if height[height.each_index.max_by { |i| height[i].abs }]<0
      dh=range(door,height);sh=range(support,height)
      return nil if [dh[1],sh[1]].min-[dh[0],sh[0]].max<50
      dr=range(door,ns);sr=range(support,ns);dd=range(door,nd);sd=range(support,nd)
      sign=C.dot(support[:center],ns)<C.dot(door[:center],ns) ? -1 : 1
      edge=sign==-1 ? dr[0] : dr[1]
      covered=[dr[1],sr[1]].min-[dr[0],sr[0]].max
      gap=[dd[0]-sd[1],sd[0]-dd[1]].max
      # A door covering the support may stand up to OVERLAY_GAP in front of it: the side set
      # back behind a front rail / post (CT TỦ [6418] over [6237], 22 mm) is still phủ hồi.
      if gap.between?(-0.5,OVERLAY_GAP) && covered>0.2*support[:thickness]
        type=covered>=0.75*support[:thickness]-0.01 ? 'A' : 'B';adjacent=false
      elsif gap.between?(-0.5,hinge_gap) && covered>-hinge_gap
        # The door stops at the support or covers only a sliver of it (under a fifth of its
        # thickness: the 0.75 / 1.75 mm left by the gap between two doors on a divider) ->
        # C on that support, as OneClick does (doors [150] and [2264] of C_V_NH_P_NG_.skp).
        # Beside an outer side (hồi) the door is inset in width (lọt lòng) -> C as well, even
        # when the side does not reach as far forward as the door (sides 580 / 599 deep).
        # Only a last resort when choosing the support (see Workflow.hinge_rank).
        type='C';adjacent=true
      else
        inside=[dd[1],sd[1]].min-[dd[0],sd[0]].max>=0.3*door[:thickness]
        side_gap=sign==-1 ? dr[0]-sr[1] : sr[0]-dr[1]
        # Inset: the door sits between the supports. A support pushed forward into the door
        # (side moved to the front) also means inset; the door gets resized later.
        return nil unless inside && (side_gap.between?(-0.5,hinge_gap) || covered>0.01)
        type='C';adjacent=false
      end
      # Real length of the hinge edge: a door under a stair slope (trapezoid) is shorter at
      # one edge than its bounding box, and a sloped support only carries the plate where
      # it really is. Cups go on what both really have.
      # L is measured from the door's corner on its hinge edge (as the workshop measures it).
      door_edge=outline_extent(door,ns,edge-sign*0.5,height)
      dh=[[dh[0],door_edge[0]].max,[dh[1],door_edge[1]].min] if door_edge
      front=C.dot(door[:center],nd)<C.dot(support[:center],nd) ? sd[0] : sd[1]
      plate=outline_extent(support,nd,front+(front==sd[0] ? 1 : -1)*HINGE_LINE,height)
      dh=[[dh[0],plate[0]].max,[dh[1],plate[1]].min] if plate && plate[1]-plate[0]<sh[1]-sh[0]-1.0
      return nil if dh[1]-dh[0]<HINGE_MIN_EDGE
      inner=C.dot(C.sub(support[:center],door[:center]),nd)>=0 ? 1 : -1
      {a:door,b:support,type:type,adjacent:adjacent,side:hinge_side(door,support,ns),seam:height,span:dh[1]-dh[0],height_range:dh,edge:edge,edge_sign:sign,
       lateral:ns,inner:inner,base:C.add(C.add(C.mul(ns,edge),C.mul(nd,C.dot(door[:center],nd))),C.mul(height,dh[0]))}
    end
    HINGE_LINE=22.0     # mm from the support front: where the hinge plate sits
    HINGE_MIN_EDGE=60.0 # mm: shortest edge that still takes a hinge
    # [min, max] along `along` of the board's outline where the line across·p = value
    # cuts it (the board's real face, so a trapezoid or notched board gives its true
    # length there). nil without faces (geometry-only boards) or when the line misses.
    def outline_extent(panel,across,value,along)
      return nil unless panel[:faces] && panel[:world]
      n=panel[:normal]
      # Every piece of the large faces: SketchUp splits a face cut almost through by a slot
      # (a rail notch reaching the front edge) into pieces; one piece alone gave a 40 mm
      # "edge" and the hinge was dropped (BẾP DƯỚI, TES_LK.skp).
      faces=panel[:faces].select { |f| f.valid? && C.dot(C.unit(f.normal.transform(panel[:world]).to_a),n).abs>0.999 }
      return nil if faces.empty?
      hits=[]
      faces.each do |face|
        pts=face.outer_loop.vertices.map { |v| HPLink3.mm_point(v.position.transform(panel[:world])) }
        pts.each_index do |i|
          p=pts[i];q=pts[(i+1)%pts.length];a=C.dot(p,across)-value;b=C.dot(q,across)-value
          hits << C.dot(p,along) if a.abs<1.0e-6
          hits << C.dot(p,along)+a/(a-b)*(C.dot(q,along)-C.dot(p,along)) if a*b<0
        end
      end
      hits.length<2 ? nil : [hits.min,hits.max]
    rescue StandardError
      nil
    end
    # Hinge edge of the door in world terms: -1 left / front-low side, +1 the other,
    # whatever way the support's normal happens to point.
    def hinge_side(door,support,lateral)
      axis=lateral[lateral.each_index.max_by { |i| lateral[i].abs }]<0 ? C.mul(lateral,-1) : lateral
      C.dot(C.sub(support[:center],door[:center]),axis)<0 ? -1 : 1
    end
    def outer_side?(panel)
      %w[ENDL ENDR].include?(panel[:oc_sheet_type].to_s) || panel[:role]=='side'
    end
    def hinge(a,b,t,p,peers=[])
      c=hinge_contact(a,b)
      return [[],'Cánh và tấm đỡ không ở vị trí lắp bản lề'] unless c
      vars={'w'=>c[:span],'h'=>c[:span],'pt'=>a[:thickness],'pt_a'=>a[:thickness],'pt_b'=>b[:thickness]}
      val=lambda { |key,default| C.number(C.field(t,key,default),vars) }
      diameter=val.call('holeD.diameter',35);depth=val.call('holeD.cutDepth',13)
      inset=val.call('distance_m',21.5);ends=val.call('distance_l',80)
      raise ArgumentError, 'Bản lề: đường kính / độ sâu chén không hợp lệ' unless diameter>0 && depth>0
      raise ArgumentError, "Bản lề: chén sâu #{format('%g',depth)} vượt cánh dày #{format('%g',a[:thickness])}" if depth>a[:thickness]+1.0e-6
      # A short edge (stair door, small flap) too short for a cup at each end: one in the middle.
      offsets=2*ends+diameter>=c[:span] ? [c[:span]/2.0] : C.positions(c[:span],ends,C.field(t,'distance_range','1000:2,1500:3,2000:4,2400:5'))
      offsets=avoid_shelves(offsets,c,peers,p['hinge_avoidance_clearance'],ends,diameter,p['hinge_shelf_shift'])
      nd=a[:normal];face=C.dot(a[:center],nd)+c[:inner]*a[:thickness]/2
      lateral=c[:edge]-c[:edge_sign]*inset;features=[]
      # Pilot holes of the hinge on the door, as OneClick (D1, L2, L3): two holes D1 for the
      # hinge screws, L2 apart along the edge (L2/2 each side of the cup), L3 from the door
      # edge (M when L3 is 0). Only when the template sets D1 and L2: a hinge without them
      # stays as it was. They belong to the cup's position (deleted / moved with it).
      pilot_d=val.call('holeD1.diameter',0);pitch=val.call('distance_l2',0)
      pilots=nil
      if pilot_d>0 && pitch>0
        pilot_depth=val.call('holeD1.cutDepth',2);from_edge=val.call('distance_l3',0);from_edge=inset if from_edge<=0
        raise ArgumentError, 'Bản lề: lỗ mồi D1 phải sâu hơn 0 và không xuyên cánh' unless pilot_depth>0 && pilot_depth<a[:thickness]
        raise ArgumentError, 'Bản lề: L2 (khoảng cách lỗ mồi) phải lớn hơn chén D' unless pitch>diameter/2.0+pilot_d
        across=c[:edge]-c[:edge_sign]*from_edge
        pilot_axis=c[:seam];pilot_axis=C.mul(pilot_axis,-1) if pilot_axis.each_with_index.max_by { |v,_| v.abs }.first<0
        pilots=lambda do |s,cup,station,ratio|
          along=c[:height_range][0]+s
          holes=[-1,1].map { |k| C.add(C.add(C.mul(c[:lateral],across),C.mul(nd,face)),C.mul(c[:seam],along+k*pitch/2.0)) }
          {'kind'=>'holes','points'=>holes,'verification_points'=>holes,'center'=>cup,'diameter'=>pilot_d,'depth'=>pilot_depth,
           'normal'=>C.mul(nd,-c[:inner]),'owner'=>'a','name'=>"Lỗ mồi bản lề #{t['name']}",'tool'=>C.field(t,'holeD1.toolName',''),
           'cut_type'=>C.field(t,'holeD1.cutType','drill'),'tool_diameter'=>val.call('holeD1.toolDiameter',pilot_d),
           'cut_passes'=>[val.call('holeD1.cutPass',1).to_i,1].max,'station'=>station,'station_ratio'=>ratio,'hinge_axis'=>pilot_axis,'pilot'=>true}
        end
      end
      # OneClick orients the cup frame with Y along the hinge axis, pointing up when vertical.
      axis=c[:seam];axis=C.mul(axis,-1) if axis.each_with_index.max_by { |v,_| v.abs }.first<0
      offsets.each_with_index do |s,i|
        center=C.add(C.add(C.mul(c[:lateral],lateral),C.mul(nd,face)),C.mul(c[:seam],c[:height_range][0]+s))
        f=C.circle(center,C.mul(nd,-c[:inner]),diameter,depth,'a',"Bản lề #{t['name']}",C.field(t,'holeD.toolName',''),C.field(t,'holeD.cutType','inside'))
        suffix=offsets.length==1 ? 'center' : i==0 ? 'first' : i==offsets.length-1 ? 'last' : "middle:#{i}"
        features << f.merge('station'=>"hinge:#{suffix}",'station_ratio'=>s/c[:span],'tool_diameter'=>val.call('holeD.toolDiameter',5),
          'cut_passes'=>val.call('holeD.cutPass',1).to_i,'hinge_type'=>c[:type],'item_key'=>C.field(t,'itemKey',''),'hinge_axis'=>axis)
        features << pilots.call(s,center,"hinge:#{suffix}",s/c[:span]) if pilots
      end
      C.validate_features(features,c)
      # The template's own letter wins (a hinge type chosen by hand); the rule set always
      # picks the template of the measured type, so for it both agree.
      letter=t['name'].to_s.strip.upcase[/\s([ABC])\z/,1] || c[:type]
      features.each { |f| f['hinge_type']=letter }
      custom=(t['output_layers']||{})['hinge'].to_s.strip
      layer=custom.empty? ? "HP_BANLE_#{letter}" : custom
      features=features.map { |f| f.merge('layer'=>layer,'layer_role'=>f['pilot'] ? 'hinge_pilot' : 'hinge','template_id'=>t['id'],'template_name'=>t['name'],'segments'=>p['num_of_segment']) }
      [features,nil]
    end
    # Keep hinges off shelves fixed to the same support: a hinge whose cup (plus "Khoảng
    # tránh bản lề") reaches a shelf moves down hinge_shelf_shift (60 mm); otherwise just
    # below the shelf, then up 60 mm, then just above it. A new place must stay clear of every
    # shelf, a cup and a margin from the door edge, and a cup and a margin from the other
    # hinges (two hinges never end on one spot). With no such place the hinge stays put.
    def avoid_shelves(offsets,c,peers,clearance,ends,diameter=35,shift=60)
      return offsets if shift<=0
      b=c[:b];h=c[:seam];base=c[:height_range][0];span=c[:span];reach=diameter/2.0+clearance
      down=C.dot(h,[0,0,1])>=0 ? -1 : 1 # offsets grow along the seam; "down" is towards the floor
      blocked=peers.filter_map do |other|
        next if other[:path]==b[:path] || other[:path]==c[:a][:path] || C.dot(other[:normal],h).abs<0.99999
        lr=range(other,c[:lateral]);br=range(b,c[:lateral])
        next unless lr[0]<=br[1]+0.5 && lr[1]>=br[0]-0.5
        hr=range(other,h)
        # Top, bottom or a divider at the door's own end: "L" already measures the end hinge
        # from there (80 mm means 80 mm); only shelves inside the door move a hinge.
        next if hr[0]-base<=ends/2.0 || base+span-hr[1]<=ends/2.0
        [hr[0]-base-reach,hr[1]-base+reach]
      end
      edge=[reach,[ends,reach].min].max;spacing=diameter+clearance
      hit=lambda { |s| blocked.find { |lo,hi| s>lo+1.0e-6 && s<hi-1.0e-6 } }
      result=offsets.dup
      offsets.each_with_index do |s,i|
        zone=hit.call(s);next unless zone
        others=result.each_with_index.reject { |_,k| k==i }.map(&:first)
        below,above=down<0 ? [zone[0],zone[1]] : [zone[1],zone[0]]
        candidates=[s+down*shift,below,s-down*shift,above]
        pick=candidates.find do |v|
          v>=edge-1.0e-6 && v<=span-edge+1.0e-6 && !hit.call(v) && others.all? { |o| (o-v).abs>=spacing-1.0e-6 }
        end
        result[i]=pick if pick
      end
      result
    end
    # Stations of a feature list that carry a cam (the only joints the face can be flipped on).
    def cam_stations(features)
      features.select { |f| f['name']=='CAM mặt' }.map { |f| f['station'] }.compact.uniq
    end
    def subtract_intervals(interval,covered)
      covered.sort_by(&:first).inject([interval]) do |parts,(lo,hi)|
        parts.flat_map do |a,b|
          if hi<=a || lo>=b;[[a,b]]
          else;[[a,[lo,b].min],[[hi,a].max,b]].select { |x,y| y-x>0.01 };end
        end
      end
    end
    # edges: optional ["axis:sign", ...] when the user pointed at one edge (manual banding).
    # Boards lying outside an edge that touch at least half of its face (door over a shelf
    # front, back in a groove) keep it bare, as OneClick does; a small touch (a divider under
    # a rail, a back end in a side groove) keeps the band.
    def edge_covered?(a,peers,i,sign)
      major=a[:axes].each_index.reject { |k| k==a[:ti] };j=(major-[i]).first
      u=a[:axes][j];normal=a[:normal];length=a[:sizes][j]
      outward=C.mul(a[:axes][i],sign);center=C.add(a[:center],C.mul(outward,a[:sizes][i]/2))
      plane=C.dot(center,outward);at=C.dot(a[:center],normal);base=C.dot(center,u);touched=0.0
      peers.each do |other|
        next if other[:path]==a[:path]
        # A door closing over a board (overlay door on a side, top, bottom, shelf, divider,
        # drawer) does not stand for its banding: the edge shows when the door opens.
        next if (Workflow.oneclick_role(other) || Workflow.named_role(other))=='door'
        next unless other[:axes].all? { |axis| a[:axes].any? { |own| C.dot(axis,own).abs>0.99999 } }
        lo,hi=range(other,outward)
        next unless lo<=plane+EDGE_CONTACT_GAP && hi>plane+EDGE_CONTACT_GAP
        nr=range(other,normal);ur=range(other,u)
        across=[nr[1],at+a[:thickness]/2].min-[nr[0],at-a[:thickness]/2].max
        along=[ur[1]-base,length/2].min-[ur[0]-base,-length/2].max
        touched+=across*along if across>0.01 && along>0.01
      end
      touched>=0.5*length*a[:thickness]
    end
    # runs: the board's real side faces (HPLink3.band_runs) — straight edges on the outline
    # ("i:±1"), rounded / chamfered / notched runs ("f:…"). Every feature is one real face,
    # so a board with rounded corners or a curved edge is banded exactly where it has an edge.
    # Without runs (geometry-only callers) the edges are the four sides of the board box.
    # all: true glues every edge even where a board covers it; a list of edge keys glues
    # just those (edges banded by hand over the rule set's banding).
    def edge_banding(a,t,p,peers=[],all=false,edges=nil,clip=nil,runs=nil)
      hand=all.is_a?(Array) ? all : [];all=all==true
      return [[],"Không dán cạnh: dày tấm < #{format('%g',p['no_edge_thick'])} mm"] if a[:thickness]+1.0e-6<p['no_edge_thick']
      thickness=C.number(C.field(t,'edge_banding_thick',1))
      raise ArgumentError, 'Độ dày nẹp cạnh phải lớn hơn 0' unless thickness>0
      features=[]
      band=lambda do |extra|
        {'kind'=>'profile','depth'=>0,'owner'=>'a','name'=>'Dán cạnh '+t['name'],'cut_type'=>'edge_banding','tool'=>'',
         'annotation'=>true,'reference_only'=>true,'band_thickness'=>thickness,'item_key'=>C.field(t,'itemKey',''),'color'=>C.field(t,'color','')}.merge(extra)
      end
      if runs
        runs.each do |run|
          key=run[:key]
          next if edges && !edges.include?(key)
          unless all || hand.include?(key)
            if run[:axis] then next if edge_covered?(a,peers,run[:axis],run[:sign])
            elsif !edges && run[:straight] then next # inside face of a notch: it meets the rail
            end
          end
          next if run[:length]+1.0e-6<p['min_edge_banding_length']
          run[:faces].each do |face|
            features << band.call('points'=>face[:points],'normal'=>C.mul(face[:normal],-1),'station'=>"edge:#{key}",'edge_key'=>key,
              'edge_axis'=>run[:axis],'edge_sign'=>run[:sign],'from_face'=>true)
          end
        end
        return [decorate(features,t,p,'edge_banding'),features.empty? ? 'Không có đoạn cạnh hở đủ chiều dài tối thiểu để dán nẹp' : nil]
      end
      major=a[:axes].each_index.reject { |i| i==a[:ti] }
      major.each do |i|
        j=(major-[i]).first;u=a[:axes][j];normal=a[:normal];length=a[:sizes][j]
        [-1,1].each do |sign|
          next if edges && !edges.include?("#{i}:#{sign}")
          outward=C.mul(a[:axes][i],sign);center=C.add(a[:center],C.mul(outward,a[:sizes][i]/2));interval=[-length/2,length/2];covered=[]
          # A notched edge (divider under a rail) is banded where the board really has its edge face.
          real=clip && clip.call({into_a:outward,base:C.sub(center,C.mul(u,length/2)),seam:u,span:length})
          interval=[real[0]-length/2,real[1]-length/2] if real && real[1]-real[0]>0.01
          covered << [-length/2,length/2] if !all && !hand.include?("#{i}:#{sign}") && edge_covered?(a,peers,i,sign)
          subtract_intervals(interval,covered).each do |low,high|
            next if high-low+1.0e-6<p['min_edge_banding_length']
            mid=C.add(center,C.mul(u,(low+high)/2))
            features << band.call('points'=>C.rectangle(mid,u,normal,high-low,a[:thickness]),'normal'=>C.mul(outward,-1),
              'station'=>"edge:#{i}:#{sign}",'edge_key'=>"#{i}:#{sign}",'edge_axis'=>i,'edge_sign'=>sign,'edge_interval'=>[low,high])
          end
        end
      end
      [decorate(features,t,p,'edge_banding'),features.empty? ? 'Không có đoạn cạnh hở đủ chiều dài tối thiểu để dán nẹp' : nil]
    end
    # edge_clip: optional callable returning the [from,to] part of the contact (relative to
    # c[:base] along c[:seam]) where board A really has its edge face, e.g. a divider
    # notched at the top front for a rail. Stations are laid out on that part only.
    def generate(record,a,b,settings={},peers=[],edge_clip=nil,runs=nil)
      p=policy(settings);type=record.fetch('operation',kind(record['template']));c=context(a,b,type)
      reason=nil
      case type
      when 'connector'
        if record.fetch('seam_sign',1)==-1 || (!record['datum'] && C.dot(c[:seam],C.cross(a[:normal],b[:normal]))<0)
          c=c.merge(base:C.add(c[:base],C.mul(c[:seam],c[:span])),seam:C.mul(c[:seam],-1))
        end
        interval=edge_clip && edge_clip.call(c)
        if interval && interval[1]-interval[0]>0.01 && (interval[0]>0.01 || interval[1]<c[:span]-0.01)
          c=c.merge(base:C.add(c[:base],C.mul(c[:seam],interval[0])),span:interval[1]-interval[0],clipped:true)
        end
        reason=connector_reason(c,p,record.dig('workflow','mode')=='manual')
        # Stations moved along the seam so they do not meet holes drilled from the other face
        # of the same board (set by the rule set, see Workflow.stagger_two_faces!).
        shift=record['station_shift'].to_f
        c=c.merge(base:C.add(c[:base],C.mul(c[:seam],shift))) if shift.abs>1.0e-6
        face=record.fetch('face_sign',1)
        features=reason ? [] : C.generate(c,record.fetch('template'),face,record.fetch('catalog',[]),record['placement'])
        flipped=record.fetch('flipped_stations',[])
        unless reason || flipped.empty?
          # Cam positions flipped one by one (Đảo mặt tool): take those stations from the
          # opposite-face layout; dogbones and other positions keep the relation's face.
          other=C.generate(c,record.fetch('template'),-face,record.fetch('catalog',[]),record['placement'])
          features=features.reject { |f| flipped.include?(f['station']) }+other.select { |f| flipped.include?(f['station']) }
          C.validate_features(features,c)
        end
        # Two-face avoidance (Workflow.stagger_two_faces!): every position of this joint steps
        # station_inset mm towards the middle of the joint, so the cams of the second face sit
        # just inside those of the first face.
        inset=record['station_inset'].to_f
        if !reason && inset.abs>1.0e-6
          middle=C.add(c[:base],C.mul(c[:seam],c[:span]/2.0))
          where=features.group_by { |f| f['station'] }.transform_values do |list|
            f=list.find { |x| x['owner']=='b' } || list.first
            C.dot(C.sub(f['center'] || f['points'].first,middle),c[:seam])
          end
          features=features.map do |f|
            rel=where[f['station']].to_f;direction=rel.abs<1 ? 1 : (rel>0 ? -1 : 1)
            translate_feature(f,C.mul(c[:seam],direction*inset))
          end
        end
        if !reason && features.any? { |f| f['kind']=='circle' && narrow_space?(f['owner']=='a' ? a : b,f['center'],C.mul(f['normal'],-1),peers,p['no_fitting_gap']) }
          features=[];reason="Không tạo liên kết: mặt gia công ở khe hở dưới #{format('%g',p['no_fitting_gap'])} mm"
        end
        features=decorate(features,record['template'],p)
      when 'groove';features,reason=groove(a,b,record['template'],p,record.dig('workflow','mode')=='manual')
      when 'hinge';features,reason=hinge(a,b,record['template'],p,peers)
      when 'edge_banding'
        glue=record.dig('workflow','glue_all_edges')==true || (record.dig('workflow','mode')=='manual' && record.dig('workflow','edges').is_a?(Array))
        glue=record.dig('workflow','hand_edges') if !glue && record.dig('workflow','hand_edges').is_a?(Array)
        features,reason=edge_banding(a,record['template'],p,peers,glue,record.dig('workflow','edges'),edge_clip,runs)
      else;raise ArgumentError, 'Thao tác liên kết không hợp lệ';end
      # Positions moved one by one (Di chuyển liên kết tool): mm along the joint, per station.
      axis=type=='connector' ? c[:seam] : type=='hinge' ? (hinge_contact(a,b) || {})[:seam] : nil
      # User moves (Di chuyển liên kết) plus the ones the rule set adds to clear two-face
      # overlaps (auto_moves, recomputed on every run).
      moves=(record['station_moves'] || {}).merge(record['auto_moves'] || {}) { |_,mine,auto| mine.to_f+auto.to_f }
      if axis && moves.is_a?(Hash) && !moves.empty?
        features=features.map { |f| (d=moves[f['station']].to_f).abs>1.0e-6 ? translate_feature(f,C.mul(axis,d)) : f }
      end
      excluded=record.fetch('excluded_stations',[])
      features=features.reject { |f| f['station'] && excluded.include?(f['station']) }
      reason='Các vị trí liên kết đã được xóa riêng; giữ công thức cập nhật cho các vị trí còn lại' if features.empty? && !excluded.empty? && !reason
      {features:features,contact:c,suppressed:reason,move_axis:axis}
    end
    def translate_feature(f,v)
      out=f.dup
      out['center']=C.add(f['center'],v) if f['center']
      %w[points verification_points].each { |k| out[k]=f[k].map { |p| C.add(p,v) } if f[k].is_a?(Array) }
      out
    end
  end
end
