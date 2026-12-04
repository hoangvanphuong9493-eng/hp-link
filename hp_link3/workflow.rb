# encoding: UTF-8
require_relative 'core'
require_relative 'operations'
module HPLink3
  module Workflow
    ROLES={
      'auto'=>'Tự nhận diện','side'=>'Hồi / hông','top'=>'Nóc','bottom'=>'Đáy',
      'shelf'=>'Đợt (chưa phân loại)','shelf_fixed'=>'Đợt cố định','shelf_mobile'=>'Đợt di động',
      'divider'=>'Chia đứng','door'=>'Cánh','back'=>'Hậu','no_hole'=>'Không khoan (OneClick)','plinth'=>'Len chân / thanh chân','plinth_top'=>'Len nóc',
      'drawer_part'=>'Thành hộc kéo','drawer_bottom'=>'Đáy hộc kéo','corner'=>'Hộp góc sau (corner)','unknown'=>'Chưa xác định'
    }.freeze
    # Panel types OneClick writes in fuji_dict (sheet_type / comp_type) on every board.
    ONECLICK_SHEET_ROLES={
      'TOP'=>'top','TOP_STRETCHER'=>'top','BOTTOM'=>'bottom','BOTTOM_STRETCHER'=>'plinth','TOEBASE'=>'plinth','TOPBASE'=>'plinth_top','TOP_BASE'=>'plinth_top','TOP_PLINTH'=>'plinth_top',
      'ENDL'=>'side','ENDR'=>'side','VER_DIV'=>'divider',
      'HOZ_DIV'=>'shelf_fixed','DRAWER_SUPPORT'=>'shelf_fixed','FIX_SHELF'=>'shelf_fixed','ADJ_SHELF'=>'shelf_mobile',
      'smart_back'=>'back','BACK'=>'back','smart_door'=>'door','DOOR'=>'door',
      'ENDL_DRAWER'=>'drawer_part','ENDR_DRAWER'=>'drawer_part','BACK_DRAWER'=>'drawer_part','FRONT_DRAWER'=>'drawer_part',
      'BOTTOM_DRAWER'=>'drawer_bottom','DRAWER_DOOR'=>'drawer_part','corners'=>'corner'
    }.freeze
    ONECLICK_COMP_ROLES={'door'=>'door','back'=>'back','no_hole'=>'no_hole'}.freeze
    module_function
    def path_key(panel);panel.fetch(:path).join('/');end
    def oneclick_role(panel)
      ONECLICK_COMP_ROLES[panel[:oc_comp_type].to_s] || ONECLICK_SHEET_ROLES[panel[:oc_sheet_type].to_s]
    end
    def normalized(text)
      text.to_s.downcase.unicode_normalize(:nfd).gsub(/\p{Mn}/,'').tr('đ','d')
    end
    def named_role(panel)
      text=normalized([panel[:name],panel[:definition_name],panel[:tag]].join(' ')).gsub(/[_-]/,' ')
      # Drawer box parts ("Hộc - Thành trái", "Ngăn kéo - Đáy", "Drawer side"): the drawer
      # moves, so it is never fixed to the cabinet; its own parts follow the Hộc kéo rules.
      if text.match?(/\b(hoc|ngan keo|drawer)\b/) && !text.match?(/\b(canh|door|mat hoc|mat ngan keo|front)\b/)
        return text.match?(/\b(day|bottom)\b/) ? 'drawer_bottom' : 'drawer_part'
      end
      return 'door' if text.match?(/\b(canh|door)\b/)
      # OneClick's corner box at the back top (corner_back): not a back panel.
      return 'corner' if text.match?(/\bcorners?\b/)
      return 'back' if text.match?(/\b(hau|back)\b/)
      return 'shelf_mobile' if text.match?(/di dong|adjustable|shelf mobile/)
      return 'shelf_fixed' if text.match?(/co dinh|fixed/)
      return 'divider' if text.match?(/chia dung|vach giua|divider/)
      return 'top' if text.match?(/\b(noc|dinh|top)\b/)
      return 'bottom' if text.match?(/\b(day|bottom)\b/)
      return 'side' if text.match?(/\b(hoi|hong|side)\b/)
      return 'shelf' if text.match?(/\b(dot|tang|shelf)\b/)
      nil
    end
    def limits(panels,axis)
      [panels.map { |p| Core.dot(p[:center],axis)-Core.radius(p,axis) }.min,
       panels.map { |p| Core.dot(p[:center],axis)+Core.radius(p,axis) }.max]
    end
    def roles(panels,overrides={},up=[0,0,1],settings={})
      scopes=panels.group_by { |p| p[:scope] || 'selection' }
      panels.each_with_object({}) do |panel,result|
        key=path_key(panel);chosen=overrides[key]
        if chosen && chosen!='auto'
          raise ArgumentError, 'Vai trò không hợp lệ' unless ROLES.key?(chosen)
          role=chosen;source='manual'
        elsif (role=oneclick_role(panel))
          source='oneclick'
        elsif (role=named_role(panel))
          source='name'
        else
          scope=scopes[panel[:scope] || 'selection'];alignment=Core.dot(panel[:normal],up).abs
          source='geometry'
          if alignment>0.98
            low,high=limits(scope,up);center=Core.dot(panel[:center],up);half=Core.radius(panel,up)
            role= if (center+half-high).abs<=0.5 && (center-half-low).abs>0.5
                    'top'
                  elsif (center-half-low).abs<=0.5 && (center+half-high).abs>0.5
                    'bottom'
                  else 'shelf'
                  end
          elsif alignment<0.1
            back=Float(settings.fetch('default_back_thickness',10))
            part=Float(settings.fetch('default_part_thickness',17.5))
            if panel[:thickness]<=back+0.1 && panel[:thickness]<part-2
              role='back'
            else
              low,high=limits(scope,panel[:normal]);center=Core.dot(panel[:center],panel[:normal])
              role=((center-panel[:thickness]/2-low).abs<=0.5 || (center+panel[:thickness]/2-high).abs<=0.5) ? 'side' : 'divider'
            end
          else
            role='unknown'
          end
        end
        result[key]={'role'=>role,'source'=>source,'label'=>ROLES.fetch(role)}
      end
    end
    # Cam face of board A. A face another board lies against where A meets B (the side of the
    # next cabinet, the box standing on it, a back a few mm away) hides the cam: it goes there
    # (gaps from cover_gaps; with both faces covered, the closer one). Otherwise horizontal
    # boards up to cam_face_height above `low` get the cam underneath, higher ones on top; a
    # vertical board turned to the front or the back (back, rail) takes it on its back face
    # (`back`: direction to the back of the cabinet); other vertical boards face the inside.
    # `low` is the SketchUp origin (Z=0, the floor: a wall cabinet hung at 1500 mm is measured
    # from the floor) or, with cam_face_datum 0, the foot of the cabinet.
    def cam_face_sign(a,low,middle,up,limit,gaps=nil,back=nil)
      if gaps
        minus,plus=gaps
        # A board of the same cabinet a few mm off a face: no fitting fits there (no_fitting_gap).
        return minus==:blocked ? 1 : -1 if (minus==:blocked)!=(plus==:blocked)
        unless minus==:blocked
          return plus ? 1 : -1 if minus.nil? != plus.nil?
          return plus<minus ? 1 : -1 if minus && plus && (minus-plus).abs>COVER_CLOSER
        end
      end
      align=Core.dot(a[:normal],up)
      if align.abs>0.98
        down=Core.dot(a[:center],up)-low<=limit+1.0e-6
        return (align>0)==down ? -1 : 1
      end
      if back && (along=Core.dot(a[:normal],back)).abs>0.9
        return along>0 ? 1 : -1
      end
      inward=Core.dot(Core.sub(middle,a[:center]),a[:normal])
      inward.abs>0.3 ? (inward>0 ? 1 : -1) : nil
    end
    COVER_REACH=25.0   # a board this close in front of a face hides it (mm)
    COVER_CLOSER=5.0   # both faces covered: the one closer by this much takes the cam
    WALL_REACH=100.0   # a wall (or any thick solid) this close: the face is against the wall
    # A solid for the hidden-face test: its 8 corners (mm) and the box around them. A wall or
    # another thick solid also gives its large faces ([unit normal, plane offset, lo, hi]):
    # its box says little (sockets, a slanted wall).
    def solid(path,corners,faces=nil)
      item={path:path,corners:corners,lo:(0..2).map { |i| corners.map { |c| c[i] }.min },hi:(0..2).map { |i| corners.map { |c| c[i] }.max }}
      item[:faces]=faces if faces
      item
    end
    def panel_solid(p)
      corners=[-1,1].product([-1,1],[-1,1]).map do |signs|
        signs.each_with_index.inject(p[:center]) { |point,(k,i)| Core.add(point,Core.mul(p[:axes][i],k*p[:sizes][i]/2.0)) }
      end
      solid(p[:path],corners)
    end
    # Gap (mm) between each face of board A and a solid lying against it where A's cams sit
    # (10..50 mm from B, along at least half the joint): [-normal face, +normal face], nil
    # where the face is open. :blocked where a board of the same cabinet (`peers`, a Hash of
    # paths) stands 0.3..`narrow` mm off the face: a fitting there is refused (no_fitting_gap),
    # the cabinet being assembled as one. Solids in `skip` (drawers, doors) hide nothing.
    # `twins`: boards doubling A (Hồi kép: another side of the same cabinet lying flat on its
    # face along the joint). Such a board is part of A: neither it nor what lies behind it
    # hides or blocks the cam, the face is chosen as for one board (OneClick: both layers of
    # a doubled side take the cam on the face turned to the inside).
    def cover_gaps(a,b,solids,peers: {},skip: {},narrow: 0.0,twins: {})
      n=a[:normal];nb=b[:normal];seam=Core.cross(n,nb);return [nil,nil] if Core.length(seam)<0.5
      seam=Core.unit(seam)
      ca=Core.dot(a[:center],nb);cb=Core.dot(b[:center],nb);dir=ca>=cb ? 1 : -1
      plane=cb+dir*b[:thickness]/2.0;zone=[plane+dir*10.0,plane+dir*50.0].sort
      sa=Core.dot(a[:center],seam);ra=Core.radius(a,seam);sb=Core.dot(b[:center],seam);rb=Core.radius(b,seam)
      span=[[sa-ra,sb-rb].max,[sa+ra,sb+rb].min];return [nil,nil] if span[1]-span[0]<1.0
      reach=[COVER_REACH,narrow,WALL_REACH].max+1.0
      box=(0..2).map { |i| axis=[0,0,0];axis[i]=1;r=Core.radius(a,axis);[a[:center][i]-r-reach,a[:center][i]+r+reach] }
      t=Core.dot(a[:center],n);near=solids.select do |s|
        s[:path]!=a[:path] && s[:path]!=b[:path] && !skip[s[:path]] && (0..2).all? { |i| s[:hi][i]>=box[i][0] && s[:lo][i]<=box[i][1] }
      end
      [-1,1].map do |side|
        face=t+side*a[:thickness]/2.0;blocked=false
        doubled=!twins.empty? && near.any? do |s|
          next false unless twins[s[:path]] && !s[:faces]
          pn=s[:corners].map { |c| Core.dot(c,n) };gap=side>0 ? pn.min-face : face-pn.max
          next false unless gap.abs<=0.31
          pb=s[:corners].map { |c| Core.dot(c,nb) };pu=s[:corners].map { |c| Core.dot(c,seam) }
          [pb.max,zone[1]].min-[pb.min,zone[0]].max>=0.8*(zone[1]-zone[0]) && [pu.max,span[1]].min-[pu.min,span[0]].max>=0.5*(span[1]-span[0])
        end
        next nil if doubled
        out=Core.mul(n,side);mid=Core.add(Core.add(Core.add(a[:center],Core.mul(out,a[:thickness]/2.0)),Core.mul(nb,(zone[0]+zone[1])/2.0-ca)),Core.mul(seam,(span[0]+span[1])/2.0-sa))
        walls=near.select { |s| s[:faces] }.flat_map do |s|
          s[:faces].filter_map do |fn,d,lo,hi|
            along=Core.dot(fn,out);next unless along.abs>0.99
            gap=(d-Core.dot(fn,mid))/along;next if gap< -1.0 || gap>WALL_REACH
            box=[lo,hi].transpose;corners=box[0].product(box[1],box[2])
            pb=corners.map { |c| Core.dot(c,nb) };next if [pb.max,zone[1]].min-[pb.min,zone[0]].max<0.8*(zone[1]-zone[0])
            pu=corners.map { |c| Core.dot(c,seam) };lo2=[pu.min,span[0]].max;hi2=[pu.max,span[1]].min
            [lo2,hi2,[gap,0.0].max] if hi2>lo2
          end
        end
        covers=near.reject { |s| s[:faces] }.filter_map do |s|
          pn=s[:corners].map { |c| Core.dot(c,n) };gap=side>0 ? pn.min-face : face-pn.max;depth=side>0 ? pn.max-face : face-pn.min
          next if gap< -1.0 || gap>reach-1.0 || depth<gap+2.0
          pb=s[:corners].map { |c| Core.dot(c,nb) }
          next if [pb.max,zone[1]].min-[pb.min,zone[0]].max<0.8*(zone[1]-zone[0])
          pu=s[:corners].map { |c| Core.dot(c,seam) };lo=[pu.min,span[0]].max;hi=[pu.max,span[1]].min
          next unless hi>lo
          blocked=true if peers[s[:path]] && gap>0.31 && gap<narrow
          [lo,hi,[gap,0.0].max] if gap<=COVER_REACH
        end
        next :blocked if blocked
        # Nearest covers first, until half of the joint is covered.
        taken=[];found=nil
        (covers+walls).sort_by { |c| c[2] }.each do |lo,hi,gap|
          taken << [lo,hi]
          length=taken.sort.each_with_object([]) { |(l,h),m| m.empty? || l>m[-1][1] ? m << [l,h] : m[-1][1]=[m[-1][1],h].max }.sum { |l,h| h-l }
          if length>=0.5*(span[1]-span[0]) then found=gap;break end
        end
        found
      end
    end
    # Direction to the back of a cabinet: towards its back panel, or away from its doors.
    def back_direction(scope,typed,middle)
      backs=scope.select { |p| typed[path_key(p)]['role']=='back' }
      if (back=backs.max_by { |p| p[:sizes].sort.last(2).inject(:*) })
        along=Core.dot(Core.sub(back[:center],middle),back[:normal])
        return along.abs>1.0 ? Core.mul(back[:normal],along>0 ? 1 : -1) : nil
      end
      door=scope.select { |p| typed[path_key(p)]['role']=='door' }.max_by { |p| p[:sizes].sort.last(2).inject(:*) }
      return nil unless door
      along=Core.dot(Core.sub(door[:center],middle),door[:normal])
      along.abs>1.0 ? Core.mul(door[:normal],along>0 ? -1 : 1) : nil
    end
    # Machining on the large faces of a board (holes, dogbone slots), by face:
    # [board path, side, point on the face plane, depth, footprint box on the face, board thickness].
    # Reference outlines are left out.
    def face_marks(a,b,features,with_station=false)
      (features || []).filter_map do |f|
        next if f['reference_only'] || f['annotation'] || f['depth'].to_f<=0 || !f['normal']
        point=f['center'] || (f['points'] && f['points'].transpose.map { |v| v.sum/v.length.to_f })
        next unless point
        board=f['owner']=='a' ? a : b;n=board[:normal];along=Core.dot(f['normal'],n)
        next unless along.abs>0.99
        axes=board[:axes].each_index.reject { |k| k==board[:ti] }.map { |k| board[:axes][k] }
        outline=f['kind']=='circle' ? [point] : f['points']
        r=f['kind']=='circle' ? f['diameter'].to_f/2 : 0.0
        box=axes.map { |u| v=outline.map { |q| Core.dot(q,u) };[v.min-r,v.max+r] }
        mark=[board[:path],along>0 ? 1 : -1,Core.sub(point,Core.mul(n,Core.dot(Core.sub(point,board[:center]),n))),f['depth'].to_f,box,board[:thickness]]
        with_station ? mark+[f['station']] : mark
      end
    end
    # A board machined from both faces (divider with shelves left and right, shelf with
    # dividers above and below) would get both on one spot and break through: the joint on
    # the second face moves along its seam by two_face_offset (10 mm) so the positions are
    # that far apart. items: {record:, a:, b:, features:, regen: ->(shift) { features or nil }}.
    # The shift is stored on the relation (station_shift) and kept by Cập nhật.
    def stagger_two_faces!(items,offset)
      return [] if offset<=0
      # Marks indexed by board: only joints on the same board are ever compared.
      index=Hash.new { |h,k| h[k]=[] }
      store=lambda { |item| item[:marks]=face_marks(item[:a],item[:b],item[:features]);item[:marks].each { |m| index[m[0]] << [m,item] } }
      drop=lambda { |item| item[:marks].map(&:first).uniq.each { |path| index[path].reject! { |_,owner| owner.equal?(item) } } }
      items.each { |item| store.call(item) }
      # Slack of the tightest pair: positions on the two faces must be offset apart.
      gap=lambda do |item,marks|
        marks.select { |m| m[1]<0 }.flat_map do |path,side,point|
          index[path].filter_map { |o,owner| Core.length(Core.sub(o[2],point))-offset if !owner.equal?(item) && o[1]==-side }
        end.min
      end
      moved=[]
      3.times do
        changed=false
        items.each do |item|
          current=gap.call(item,item[:marks])
          next if current.nil? || current>=-0.01
          base=item[:record]['station_inset'].to_f;best=nil
          [offset,2*offset].each do |step|
            prepared=(item[:regen].call('station_inset'=>base+step) rescue nil);features=prepared && prepared[:features]
            next unless features && !prepared[:suppressed] && features.length==item[:features].length
            distance=gap.call(item,face_marks(item[:a],item[:b],features)) || Float::INFINITY
            best=[base+step,features,distance] if best.nil? || distance>best[2]
            break if distance>=-0.01 # the first step that is enough (10 mm), not the largest
          end
          next unless best && best[2]>current
          drop.call(item);item[:record]['station_inset']=best[0];item[:features]=best[1];store.call(item)
          moved << item unless moved.include?(item);changed=true
        end
        break unless changed
      end
      moved
    end
    # Two-face machining whose outlines still overlap while the depths reach through the
    # board (dogbone slots 13 + 13 mm in a 17.5 mm shelf): [item, station, other item].
    def through_overlaps(items)
      boards=Hash.new { |h,k| h[k]=[] }
      items.each { |item| face_marks(item[:a],item[:b],item[:features],true).each { |m| boards[m[0]] << m+[item] } }
      boards.values.flat_map do |all|
        all.select { |m| m[1]<0 }.flat_map do |path,side,point,depth,box,thick,station,item|
          all.filter_map do |o|
            next unless o[1]==-side && !o[7].equal?(item) && depth+o[3]>=thick-0.01
            overlap=box.zip(o[4]).map { |(a0,a1),(b0,b1)| [a1,b1].min-[a0,b0].max }
            [item,station,o[7]] if overlap.all? { |v| v>0.01 }
          end
        end
      end.uniq { |x,st,y| [x.object_id,st,y.object_id] }
    end
    # Holes a joint drills into B from B's far face (dogbone pilot holes with Mặt đối diện):
    # they come out on the face that the board across B is joined to (Hồi / vách giữa chung
    # with shelves left and right). face_marks of those holes only (with station).
    def far_face_marks(a,b,features)
      toward=Core.dot(Core.sub(a[:center],b[:center]),b[:normal])
      return [] if toward.abs<1.0e-6
      far=(features || []).select { |f| f['owner']=='b' && f['normal'] && Core.dot(f['normal'],b[:normal])*(toward>0 ? 1 : -1)>0.99 }
      face_marks(a,b,far,true)
    end
    # Such a hole on the machining of another joint, same face of the same board:
    # [item, station, other item] (the joint drilling the hole moves).
    def far_face_overlaps(items)
      all=items.flat_map { |item| face_marks(item[:a],item[:b],item[:features],true).map { |m| m+[item] } }
      items.flat_map do |item|
        far_face_marks(item[:a],item[:b],item[:features]).flat_map do |path,side,_,_,box,_,station|
          all.filter_map do |o|
            next unless o[0]==path && o[1]==side && !o[7].equal?(item)
            [item,station,o[7]] if box.zip(o[4]).all? { |(a0,a1),(b0,b1)| [a1,b1].min-[a0,b0].max>0.01 }
          end
        end
      end.uniq { |x,st,y| [x.object_id,st,y.object_id] }
    end
    # With far-face holes on either joint, the position at `station` of item is clear of other
    # when: its far holes are offset away from other's machining on that face (and other's far
    # holes from its machining), and nothing of both reaching through the board is that close.
    def far_clear?(item,station,other,offset)
      near=lambda { |p,q| p.zip(q).all? { |(a0,a1),(b0,b1)| [a1,b1].min-[a0,b0].max>-offset+0.01 } }
      mine=face_marks(item[:a],item[:b],item[:features],true).select { |m| m[6]==station }
      theirs=face_marks(other[:a],other[:b],other[:features],true)
      my_far=far_face_marks(item[:a],item[:b],item[:features]).select { |m| m[6]==station }
      their_far=far_face_marks(other[:a],other[:b],other[:features])
      return true if my_far.empty? && their_far.empty?
      my_far.none? { |m| theirs.any? { |o| o[0]==m[0] && o[1]==m[1] && near.call(m[4],o[4]) } } &&
        their_far.none? { |o| mine.any? { |m| o[0]==m[0] && o[1]==m[1] && near.call(m[4],o[4]) } } &&
        mine.none? { |m| theirs.any? { |o| o[0]==m[0] && o[1]==-m[1] && m[3]+o[3]>=m[5]-0.01 && near.call(m[4],o[4]) } }
    end
    # Moved machining stays on the boards (not on an edge: the commit checks the real faces).
    def on_boards?(item,features)
      features.all? do |f|
        next true if f['from_face']
        panel=f['owner']=='a' ? item[:a] : item[:b];next true unless panel && panel[:axes]
        Core.validation_points(f).all? do |p|
          delta=Core.sub(p,panel[:center])
          panel[:axes].each_with_index.all? { |axis,i| Core.dot(delta,axis).abs<=panel[:sizes][i]/2+(i==panel[:ti] ? 0.31 : 0.01) }
        end
      end
    end
    # Such a position (only that one) moves along the joint until the outlines are offset
    # apart; what cannot be cleared is reported. Pilot holes drilled from the far face
    # (dogbone Mặt đối diện) also keep offset away from the joint across the board.
    def clear_through!(items,offset)
      warnings=[]
      entries=through_overlaps(items).map { |e| e+[false] }+far_face_overlaps(items).map { |e| e+[true] }
      entries.each do |item,station,other,far|
        next if far && far_clear?(item,station,other,offset) # cleared by an earlier move
        record=item[:record];moves=record['auto_moves'] || {};done=false
        (1..12).flat_map { |k| [k*10.0,-k*10.0] }.each do |step|
          trial=moves.merge(station=>moves[station].to_f+step)
          prepared=(item[:regen].call('auto_moves'=>trial) rescue nil)
          next unless prepared && !prepared[:suppressed] && prepared[:features].length==item[:features].length
          next unless on_boards?(item,prepared[:features])
          test=item.merge(features:prepared[:features])
          mine=face_marks(test[:a],test[:b],test[:features],true).select { |m| m[6]==station && m[1]<0 }
          theirs=face_marks(other[:a],other[:b],other[:features],true)
          clear=mine.all? do |m|
            theirs.none? { |o| o[0]==m[0] && o[1]==-m[1] && m[4].zip(o[4]).all? { |(a0,a1),(b0,b1)| [a1,b1].min-[a0,b0].max>-offset+0.01 } }
          end
          next unless clear && far_clear?(test,station,other,offset)
          record['auto_moves']=trial;item[:features]=prepared[:features];done=true;break
        end
        warnings << [item,other] unless done
      end
      warnings
    end
    # Support choice for a door: a real overlay / inset first (a door merely standing beside a
    # covered divider last), the preferred side, outer sides, fuller overlay (A, B, C), left-most.
    def hinge_rank(c,prefer=nil,side_role=false)
      [c[:adjacent] ? 1 : 0,prefer && c[:side]!=prefer ? 1 : 0,side_role ? 0 : 1,%w[A B C].index(c[:type]),Core.dot(c[:b][:center],c[:lateral].map(&:abs))]
    end
    # A drawer front: drawer parts (OneClick drawer sheets or boards named Hộc / ngăn kéo)
    # within 100 mm behind the door, inside its outline (20 mm slack), and the drawer box
    # taking the door's middle. A tall door with drawers inside behind it (ngăn kéo âm)
    # keeps its hinges: its middle is not on a drawer.
    def drawer_behind?(door,panels,typed)
      nd=door[:normal];dd=Operations.range(door,nd)
      inplane=door[:axes].each_index.reject { |k| k==door[:ti] }.map { |k| door[:axes][k] }
      box=panels.select do |p|
        next false unless DRAWER_ROLES.include?(typed[path_key(p)]['role'])
        pr=Operations.range(p,nd);gap=[pr[0]-dd[1],dd[0]-pr[1]].max
        gap.between?(-1.0,100.0) && inplane.all? { |u| r=Operations.range(p,u);d=Operations.range(door,u);r[0]>=d[0]-20 && r[1]<=d[1]+20 }
      end
      return false if box.empty?
      inplane.all? do |u|
        c=Core.dot(door[:center],u);ranges=box.map { |p| Operations.range(p,u) }
        c>=ranges.map(&:first).min-1.0e-6 && c<=ranges.map(&:last).max+1.0e-6
      end
    end
    # Two doors hung on the two faces of one divider share it: neither can cover it whole,
    # both take the half-overlay hinge (B), even when the gap between them is off the middle
    # of the divider (one door would read A, the other B). An outer side keeps A.
    def shared_support_type(c,other_doors,outer=false)
      return c[:type] if outer || !(c[:type]=='A' || (c[:type]=='C' && c[:adjacent]))
      support=c[:b];side=Core.dot(Core.sub(c[:a][:center],support[:center]),c[:lateral])
      other_doors.any? { |d| Core.dot(Core.sub(d[:center],support[:center]),c[:lateral])*side<0 } ? 'B' : 'A'
    end
    # Door wider than tall by `ratio` (a flap door over an upper compartment).
    def flap_door?(door,ratio)
      w=door_width_axis(door);inplane=door[:axes].each_index.reject { |k| k==door[:ti] }.map { |k| door[:axes][k] }
      up=inplane.max_by { |u| u[2].abs };return false unless up[2].abs>0.9
      Core.radius(door,w)>=ratio*Core.radius(door,up)
    end
    def door_width_axis(door)
      i=door[:axes].each_index.reject { |k| k==door[:ti] }.min_by { |k| door[:axes][k][2].abs }
      axis=door[:axes][i];axis[axis.each_index.max_by { |k| axis[k].abs }]<0 ? Core.mul(axis,-1) : axis
    end
    def door_order(door)
      n=door[:normal].map(&:abs);[n.each_index.max_by { |k| n[k] },Core.dot(door[:center],n).round,Core.dot(door[:center],door_width_axis(door))]
    end
    # Two doors side by side in one front: same plane, edges a few mm apart, same height band.
    def neighbour_doors?(a,b)
      return false unless Core.dot(a[:normal],b[:normal]).abs>0.999 && (Core.dot(Core.sub(a[:center],b[:center]),a[:normal])).abs<a[:thickness]
      w=door_width_axis(a);ra=Operations.range(a,w);rb=Operations.range(b,w)
      gap=[rb[0]-ra[1],ra[0]-rb[1]].max;return false unless gap.between?(-1,20)
      z=[0,0,1];za=Operations.range(a,z);zb=Operations.range(b,z)
      [za[1],zb[1]].min-[za[0],zb[0]].max>0.5*[za[1]-za[0],zb[1]-zb[0]].min
    end
    def settings(config)
      (config['settings']||[]).each_with_object({}) { |f,h| h[f['key']]=f['value'] }
    end
    def rule_map(config,set_id,product)
      set=(config['rule_sets']||[]).find { |s| s['id']==set_id }
      raise ArgumentError, 'Chọn một bộ quy luật hợp lệ' unless set
      raise ArgumentError, 'Nhóm sản phẩm không hợp lệ' unless %w[wardrobe plastic bed wall drawer unidentified].include?(product)
      refs=(set.fetch('products',{})[product] || {}).dup
      %w[back_groove edge_banding].each { |key| refs[key]=set[key].to_s }
      (config['rules']||[]).select { |r| r['set_id']==set_id && [product,nil].include?(r['product']) }.each do |r|
        template=(config['templates']||[]).find { |t| t['id']==r['template'] }
        raise ArgumentError, "Quy tắc #{r['name']}: mẫu không tồn tại" if r['enabled'] && r['template']!='none' && !template
        refs[r['key']]=r['enabled'] && template ? "#{template['oneclick_type']}/#{template['id']}" : ''
      end
      # Corner box rule never set (a rule set made before it): the cam / dowel of Hồi – nóc.
      refs['hop_goc']=refs['hoi_noc'].to_s unless refs.key?('hop_goc')
      refs
    end
    DRAWER_ROLES=%w[drawer_part drawer_bottom].freeze
    # Rules of one product as OneClick lists them (Quy luật liên kết tự động). Plinth rules
    # exist but OneClick leaves them on "Không liên kết" (audits 3, 4, 7: no joint).
    CABINET_RULES=%w[bat_vit_khong_lo_vit hoi_noc hoi_day hoi_tam_dung hoi_tam_di_dong chia_noc_day
                     chia_ngang_chia_dung_tiep_xuc chia_ngang_chia_dung_cat_nhau hoi_hau chia_ngang_hau chia_dung_hau noc_day_hau hop_goc len_chan len_chan_hoi
                     len_noc_noc len_noc_hoi ban_le].freeze
    PRODUCT_RULES={'wardrobe'=>CABINET_RULES,'plastic'=>CABINET_RULES,'bed'=>CABINET_RULES,'wall'=>CABINET_RULES,
                   'drawer'=>%w[lien_ket_tam_ngan_keo ranh_day_ngan_keo],'unidentified'=>%w[tam_chua_xac_dinh_tiep_xuc]}.freeze
    # User rules added in the rule table: a pair of roles (either order) -> its own key.
    def custom_rules(config,set_id,product)
      (config['rules']||[]).select { |r| r['custom'] && r['set_id']==set_id && [product,nil].include?(r['product']) && r['role_a'] && r['role_b'] }
    end
    def rule_key(a,b,refs,product,customs=[])
      return nil if [a,b].include?('no_hole')
      custom=customs.find { |r| [r['role_a'],r['role_b']].sort==[a,b].sort }
      return custom['key'] if custom
      return 'tam_chua_xac_dinh_tiep_xuc' if product=='unidentified'
      return 'lien_ket_tam_ngan_keo' if product=='drawer'
      return nil if [a,b].any? { |role| DRAWER_ROLES.include?(role) }
      # The corner box at the back top (OneClick corner_back) with the sides, top, shelves
      # around it (never the thin back, a door).
      if [a,b].include?('corner')
        return nil if ([a,b]-['corner']).any? { |role| %w[back door].include?(role) }
        return 'hop_goc'
      end
      # The rule is about the pair of roles, whichever board carries the edge:
      # a top between the sides and sides standing on a bottom both use hoi_noc / hoi_day.
      directed_rule_key(a,b,refs) || directed_rule_key(b,a,refs)
    end
    def directed_rule_key(a,b,refs)
      if b=='side'
        return 'hoi_noc' if a=='top'
        return 'hoi_day' if a=='bottom'
        return 'hoi_tam_dung' if a=='shelf_fixed'
        return 'hoi_tam_di_dong' if a=='shelf_mobile'
        if a=='shelf'
          fixed=refs['hoi_tam_dung'].to_s;mobile=refs['hoi_tam_di_dong'].to_s
          raise ArgumentError, 'Cần phân loại đợt cố định/di động vì hai quy tắc dùng mẫu khác nhau' unless fixed==mobile
          return 'hoi_tam_dung'
        end
      end
      return 'len_chan' if a=='plinth' && b=='bottom'
      return 'len_chan_hoi' if a=='plinth' && b=='side'
      return 'len_noc_noc' if a=='plinth_top' && b=='top'
      return 'len_noc_hoi' if a=='plinth_top' && b=='side'
      return 'chia_noc_day' if a=='divider' && %w[top bottom].include?(b)
      return 'chia_ngang_chia_dung_tiep_xuc' if %w[shelf shelf_fixed shelf_mobile].include?(a) && b=='divider'
      # A thick back (hậu 17) joined to the boards around it.
      if b=='back'
        return 'hoi_hau' if a=='side'
        return 'chia_ngang_hau' if %w[shelf shelf_fixed shelf_mobile].include?(a)
        return 'chia_dung_hau' if a=='divider'
        return 'noc_day_hau' if %w[top bottom].include?(a)
      end
      nil
    end
    def aabb(panel)
      axes=[[1,0,0],[0,1,0],[0,0,1]]
      [axes.each_with_index.map { |v,i| panel[:center][i]-Core.radius(panel,v) },
       axes.each_with_index.map { |v,i| panel[:center][i]+Core.radius(panel,v) }]
    end
    def candidate_pairs(panels)
      entries=panels.map { |p| [p,*aabb(p)] }.sort_by { |e| e[1][0] }
      active=[];pairs=[]
      entries.each do |entry|
        active.reject! { |other| other[2][0]<entry[1][0]-0.3 }
        active.each do |other|
          next unless (other[0][:scope] || 'selection')==(entry[0][:scope] || 'selection')
          next unless [1,2].all? { |i| other[1][i]<=entry[2][i]+0.3 && entry[1][i]<=other[2][i]+0.3 }
          pairs << [other[0],entry[0]]
        end
        active << entry
      end
      pairs
    end
    # Two boards passing right through each other (each runs on past both faces of the
    # other): a halved joint cut in the drawing (OneClick khấu: Thanh chia đứng × Thanh chia
    # ngang of a bed). No edge of one meets the face of the other: no cam / dowel, as OneClick.
    def crossing?(a,b,tolerance=0.3)
      return false unless Core.dot(a[:normal],b[:normal]).abs<1.0e-5
      through=lambda do |p,q|
        c=Core.dot(p[:center],q[:normal]);r=Core.radius(p,q[:normal]);t=Core.dot(q[:center],q[:normal])
        c-r<t-q[:thickness]/2.0-tolerance && c+r>t+q[:thickness]/2.0+tolerance
      end
      seam=Core.unit(Core.cross(a[:normal],b[:normal]))
      sa=Core.dot(a[:center],seam);ra=Core.radius(a,seam);sb=Core.dot(b[:center],seam);rb=Core.radius(b,seam)
      through.call(a,b) && through.call(b,a) && [sa+ra,sb+rb].min-[sa-ra,sb-rb].max>tolerance
    end
    def oriented_contact(a,b)
      begin
        return Core.contact(a,b)
      rescue ArgumentError
        Core.contact(b,a)
      end
    end
    def catalog_closure(template,catalog,seen=[])
      raise ArgumentError, 'Tham chiếu mẫu liên kết bị lặp' if seen.include?(template['id']) || seen.length>=8
      result=[template]
      if template['family']=='Tổ hợp'
        %w[end_connector.config_id middle_connector.config_id].each do |key|
          child=catalog.find { |t| t['id']==Core.field(template,key) }
          raise ArgumentError, 'Mẫu tổ hợp tham chiếu cấu hình đã mất' unless child
          result+=catalog_closure(child,catalog,seen+[template['id']])
        end
      end
      result.uniq { |t| t['id'] }
    end
    def auto_plan(panels,config,set_id,product,overrides={},options={})
      raise ArgumentError, 'Vùng chọn cần ít nhất hai tấm hợp lệ' if panels.length<2
      raise ArgumentError, 'Vùng chọn vượt giới hạn 1500 tấm' if panels.length>1500
      up={'x'=>[1,0,0],'y'=>[0,1,0],'z'=>[0,0,1]}.fetch(options.fetch('up_axis','z'))
      refs=rule_map(config,set_id,product);policy=Operations.policy(settings(config));customs=custom_rules(config,set_id,product)
      typed=roles(panels,overrides,up,policy);templates=config.fetch('templates')
      plans=[];skipped=[];errors=[];contacts=0;used=[]
      set=config['rule_sets'].find { |entry| entry['id']==set_id }
      errors << {'pair'=>'Bộ quy tắc','reason'=>'Chống cong đang bật nhưng chưa có bộ sinh HP LINK; hãy tắt hoặc xử lý bằng OneClick.'} if set.dig('anti_warp','enabled')
      resolve_template=lambda do |ref|
        type,id=ref.to_s.split('/',2);t=templates.find { |item| item['id']==id && item['oneclick_type']==type }
        raise ArgumentError, 'Quy tắc tham chiếu mẫu không tồn tại' unless t
        raise ArgumentError, "#{t['name']}: bộ tạo hình học chưa hỗ trợ mẫu này" unless Operations.supported?(t,templates)
        t
      end
      add_plan=lambda do |a,b,template,key,face_sign=1|
        type=Operations.kind(template);title=type=='edge_banding' ? a[:name] : "#{a[:name]} ↔ #{b[:name]}"
        workflow={'mode'=>'auto','rule_set_id'=>set_id,'product'=>product,'rule_key'=>key}
        if type=='edge_banding'
          workflow['glue_all_edges']=options['glue_all_edges']==true
          workflow['scope']=a[:scope].split('/').map(&:to_i) if a[:scope] && a[:scope]!='selection'
        end
        draft={'a'=>a[:path].dup,'b'=>b[:path].dup,'template'=>template,'catalog'=>catalog_closure(template,templates),
          'datum'=>'a_local','operation'=>type,'face_sign'=>face_sign,'placement'=>nil,'workflow'=>workflow,'production_settings'=>policy}
        peers=panels.select { |p| (p[:scope]||'selection')==(a[:scope]||'selection') }
        prepared=Operations.generate(draft,a,b,policy,peers)
        draft['_features']=prepared[:features];draft['_pair']=title;draft['_suppressed']=prepared[:suppressed]
        draft['_boards']=[a,b,peers]
        plans << draft;used << key
        skipped << {'pair'=>title,'key'=>key,'reason'=>prepared[:suppressed]} if prepared[:suppressed]
      rescue ArgumentError => e
        errors << {'pair'=>title,'reason'=>e.message}
      end
      # Cam face chosen per board: hidden faces first (cam_face_hidden), then the height rule.
      scopes_info={};solids_list=nil
      auto_face=lambda do |a,b,board=a|
        key=board[:scope]||'selection' # a rectangle of a notched board: the board's cabinet
        info=scopes_info[key] ||= begin
          scope=panels.select { |p| (p[:scope]||'selection')==key }
          middle=Core.mul(scope.map { |p| p[:center] }.inject([0,0,0]) { |sum,v| Core.add(sum,v) },1.0/scope.length)
          movable=scope.select { |p| Operations.movable_part?(p) || %w[door drawer_part drawer_front drawer_bottom].include?(typed[path_key(p)]['role']) }
          # A cabinet laid down (OneClick bed: its frame's up is level): faces follow the
          # cabinet's own up, heights measured from its foot (the floor is along another axis).
          own=scope.first[:frame_up];own=nil unless own && scope.all? { |p| p[:frame_up] && Core.dot(p[:frame_up],own)>0.999 } && Core.dot(own,up).abs<0.98
          own_up=own || up
          {up:own_up,low:policy['cam_face_datum']>0 && !own ? 0.0 : limits(scope,own_up)[0],middle:middle,back:policy['cam_face_hidden']>0 ? back_direction(scope,typed,middle) : nil,
           peers:(scope-movable).to_h { |p| [p[:path],true] },movable:movable.to_h { |p| [p[:path],true] },scope:scope}
        end
        vertical=Core.dot(a[:normal],info[:up]).abs<=0.98
        gaps=nil
        if policy['cam_face_hidden']>0
          solids_list ||= begin
            given=options['solids'];given=given.call if given.respond_to?(:call)
            given.is_a?(Array) ? given : panels.map { |p| panel_solid(p) }
          end
          # A standing board doubled by another of the same role (Hồi kép).
          role=typed[path_key(a)]['role']
          twins=vertical ? info[:scope].select { |p| p[:path]!=a[:path] && typed[path_key(p)]['role']==role }.to_h { |p| [p[:path],true] } : {}
          gaps=cover_gaps(a,b,solids_list,peers:info[:peers],skip:info[:movable],narrow:policy['no_fitting_gap'],twins:twins)
        end
        cam_face_sign(a,info[:low],info[:middle],info[:up],policy['cam_face_height'],gaps,info[:back])
      end
      unidentified_ref=refs['tam_chua_xac_dinh_tiep_xuc'].to_s
      unidentified_ref=(rule_map(config,set_id,'unidentified')['tam_chua_xac_dinh_tiep_xuc'].to_s rescue '') if unidentified_ref.empty?
      candidate_pairs(panels).each do |a,b|
        pair_roles=[a,b].map { |p| typed[path_key(p)]['role'] }
        # Doors get hinges; a back gets its groove unless a back rule (Hồi – hậu …) has a template.
        next if pair_roles.include?('door')
        if pair_roles.include?('back')
          next if pair_roles.count('back')>1
          back_key=rule_key(*pair_roles,refs,product,customs)
          next unless back_key && !refs[back_key].to_s.empty?
        end
        if (a[:parts] || b[:parts]) && crossing?(a,b)
          skipped << {'pair'=>"#{a[:name]} ↔ #{b[:name]}",'key'=>'khau','reason'=>'Hai tấm cắt khấu vào nhau (khấu / halved joint): không khoan cam chốt, như OneClick'};next
        end
        begin;c=oriented_contact(a,b);rescue ArgumentError;next;end
        contacts+=1;a,b=c[:a],c[:b];title="#{a[:name]} ↔ #{b[:name]}"
        # Contact found on a rectangle of a notched board: the joint is made between the whole
        # boards (as every later update reads them), the cam face still chosen at the joint.
        whole=c[:whole] ? [c[:whole][:a],c[:whole][:b]] : [a,b]
        begin
          key=rule_key(typed[path_key(a)]['role'],typed[path_key(b)]['role'],refs,product,customs);ref=key && refs[key]
          # Boards not drawn by OneClick (role guessed from the name or the shape): two
          # standing boards meeting (drawer box, bed frame, a divider butting into a side)
          # have no cabinet rule — they take "Tấm chưa xác định tiếp xúc", as OneClick does
          # for parts it cannot name. OneClick boards keep their own rules.
          if key.nil? && !unidentified_ref.to_s.empty? && [a,b].any? { |p| %w[name geometry].include?(typed[path_key(p)]['source']) } &&
             [a,b].none? { |p| (DRAWER_ROLES+%w[no_hole door back]).include?(typed[path_key(p)]['role']) }
            key='tam_chua_xac_dinh_tiep_xuc';ref=unidentified_ref
          end
          unless ref && !ref.empty?
            roles_text=[a,b].map { |p| typed[path_key(p)]['label'] }.join(' – ')
          reason=if [a,b].any? { |p| typed[path_key(p)]['role']=='no_hole' } then 'Tấm đánh dấu no_hole trong OneClick: không khoan liên kết'
                 elsif product!='drawer' && [a,b].any? { |p| DRAWER_ROLES.include?(typed[path_key(p)]['role']) } then 'Chi tiết hộc kéo: liên kết theo nhóm Hộc kéo của bộ quy tắc'
                 elsif key then "Quy tắc #{key} không gán mẫu / đã tắt trong bộ quy tắc"
                 else "Bộ quy tắc không có liên kết cho cặp #{roles_text}" end
          skipped << {'pair'=>title,'reason'=>reason,'key'=>key};next
          end
          template=resolve_template.call(ref)
          raise ArgumentError, 'Quy tắc cạnh–mặt cần mẫu cam/chốt/mộng, không phải rãnh hoặc dán cạnh' unless Operations.kind(template)=='connector'
          face_sign=options.fetch('face_sign',1)
          # Cam heads go on the face looking into the cabinet so they stay hidden.
          face_sign=auto_face.call(a,b,whole[0]) || face_sign unless options.key?('face_sign')
          add_plan.call(*whole,template,key,face_sign)
        rescue ArgumentError => e;errors << {'pair'=>title,'reason'=>e.message};end
      end
      # Bundle-wide operations have their own eligibility and never inherit CAM thresholds.
      drawer_refs=product=='drawer' ? refs : (rule_map(config,set_id,'drawer') rescue {})
      # Rãnh đáy hộc kéo left empty in this rule set: the drawers take the Rãnh hậu groove
      # (PHAY HẬU) — a set made for a 17 mm back (Hồi – hậu by cam) still grooves its drawers.
      drawer_groove=drawer_refs['ranh_day_ngan_keo'].to_s
      drawer_groove=refs['back_groove'].to_s if drawer_groove.empty? && refs['back_groove'].to_s.start_with?('groove/')
      groove_passes=[['back_groove',refs['back_groove'],%w[back],lambda { |role| !%w[back door].include?(role) },'Rãnh hậu','Không có tấm Hậu xuyên vào tấm nhận. Kiểm tra hình học và vai trò tấm.'],
        ['ranh_day_ngan_keo',drawer_groove,product=='drawer' ? %w[bottom drawer_bottom] : %w[drawer_bottom],
         lambda { |role| product=='drawer' ? !%w[door].include?(role) : role=='drawer_part' },'Rãnh đáy hộc kéo','Không có đáy hộc kéo xuyên vào thành hộc.']]
      groove_passes.each do |key,ref,male_roles,host_ok,label,missing|
        next if ref.to_s.empty?
        males=panels.select { |p| male_roles.include?(typed[path_key(p)]['role']) }
        next if males.empty? && key=='ranh_day_ngan_keo' && product!='drawer'
        begin
          groove=resolve_template.call(ref)
          # Rãnh hậu set to a cam / dowel template: the back is joined edge-to-face to the
          # boards around it (a thick back fixed between the sides) instead of grooved.
          if key=='back_groove' && Operations.kind(groove)=='connector'
            found=0
            males.each do |male|
              panels.each do |host|
                next if host[:path]==male[:path] || (host[:scope]||'selection')!=(male[:scope]||'selection')
                next unless host_ok.call(typed[path_key(host)]['role'])
                c=(Core.contact(male,host) rescue nil);next unless c
                face=options.key?('face_sign') ? options['face_sign'] : (auto_face.call(male,host) || 1)
                found+=1;add_plan.call(male,host,groove,key,face)
              end
            end
            used << key
            skipped << {'pair'=>label,'key'=>key,'reason'=>'Hậu không chạm cạnh vào hồi / nóc / đáy nào để bắt cam chốt.'} if found.zero?
            next
          end
          raise ArgumentError, 'Quy tắc rãnh phải chọn mẫu Rãnh hoặc mẫu cam chốt' unless Operations.kind(groove)=='groove'
          found=0
          males.each do |male|
            panels.each do |host|
              next if host[:path]==male[:path] || (host[:scope]||'selection')!=(male[:scope]||'selection')
              next unless host_ok.call(typed[path_key(host)]['role'])
              begin;contact=Operations.groove_contact(male,host);rescue ArgumentError;next;end
              next unless contact
              found+=1;add_plan.call(male,host,groove,key)
            end
          end
          used << key
          skipped << {'pair'=>label,'key'=>key,'reason'=>missing} if found.zero?
        rescue ArgumentError => e;errors << {'pair'=>label,'reason'=>e.message};end
      end
      # "Quy luật cho cánh – Bản lề": off ("Không liên kết") makes no hinge; a chosen hinge
      # template picks its family (BẢN LỀ / BẢN LỀ KÍNH …) whose A / B / C follow the door.
      hinge_rule=(config['rules']||[]).find { |r| r['key']=='ban_le' && r['set_id']==set_id && [product,nil].include?(r['product']) }
      hinge_ref=hinge_rule && hinge_rule['enabled'] && hinge_rule['template']!='none' ? templates.find { |t| t['id']==hinge_rule['template'] } : nil
      skipped << {'pair'=>'Bản lề','key'=>'ban_le','reason'=>'Quy luật cho cánh – Bản lề đang là "Không liên kết": không tạo bản lề'} if hinge_rule && !hinge_ref
      if options.fetch('hinges',true) && (!hinge_rule || hinge_ref)
        family=hinge_ref ? hinge_ref['name'].to_s.strip.upcase.sub(/\s+[ABC]\z/,'') : nil
        hinge_templates=templates.select { |t| Operations.kind(t)=='hinge' && (family ? t['name'].to_s.strip.upcase.sub(/\s+[ABC]\z/,'')==family : !normalized(t['name']).include?('kinh')) }
        by_type=%w[A B C].to_h { |type| [type,hinge_templates.find { |t| t['name'].to_s.strip.upcase.end_with?(' '+type) } || hinge_ref] }
        doors=panels.select { |p| typed[path_key(p)]['role']=='door' }.sort_by { |d| door_order(d) }
        previous=nil;jobs=[]
        doors.each do |door|
          # Hinges made by OneClick / another plugin stay; no second set of cups.
          if HPLink3.respond_to?(:foreign_hinge?) && HPLink3.foreign_hinge?(door[:entity])
            skipped << {'pair'=>door[:name],'key'=>'ban_le','reason'=>'Cánh đã có bản lề của OneClick / plugin khác: giữ nguyên, không khoan thêm (xóa bản lề đó nếu muốn HP LINK tạo lại)'}
            previous=nil;next
          end
          # A drawer front: a "door" with a drawer box right behind it opens by sliding.
          if drawer_behind?(door,panels,typed)
            skipped << {'pair'=>door[:name],'key'=>'ban_le','reason'=>'Mặt ngăn kéo (có hộc kéo phía sau): không tạo bản lề'};previous=nil;next
          end
          chosen=(options['hinge_sides'] || {})[door[:path].join('/')]
          # Cánh lật: a door this much wider than tall hangs on its top edge, from the board
          # above it (top, shelf, divider rail) when one carries it; otherwise from the sides.
          if !chosen && policy['hinge_flap_ratio']>0 && flap_door?(door,policy['hinge_flap_ratio'])
            top=panels.filter_map do |support|
              next unless support[:normal][2].abs>0.98 && !%w[door back].include?(typed[path_key(support)]['role']) && (support[:scope]||'selection')==(door[:scope]||'selection')
              # The board at the door's top edge (covered by it or just above it), not a shelf
              # behind the middle of the door.
              next unless (Operations.range(door,[0,0,1])[1]-Operations.range(support,[0,0,1])[1]).abs<=support[:thickness]+5
              c=Operations.hinge_contact(door,support);c && c[:side]==1 && !c[:adjacent] ? [support,c] : nil
            end
            unless top.empty?
              support,c=top.min_by { |sp,cc| [%w[A B C].index(cc[:type]),-cc[:span]] }
              if by_type[c[:type]]
                jobs << [door,support,c,nil];previous=nil;next
              end
            end
          end
          candidates=Operations.loose_hinges(!!chosen) do
            panels.filter_map do |support|
              # A side chosen by hand may be any standing board (a room panel beside the door).
              next unless (chosen ? support[:normal][2].abs<0.1 : %w[side divider].include?(typed[path_key(support)]['role'])) && (support[:scope]||'selection')==(door[:scope]||'selection')
              c=Operations.hinge_contact(door,support);c && [support,c]
            end
          end
          if candidates.empty?
            skipped << {'pair'=>door[:name],'key'=>'ban_le','reason'=>'Cánh không phủ / lọt vào hồi hoặc chia đứng nào: không tạo bản lề'};previous=nil;next
          end
          # Neighbouring doors open as pairs: after a door hinged on its left, the next one
          # hinges on its right (and the other way round).
          prefer=chosen || (previous && neighbour_doors?(previous[0],door) ? -previous[1] : nil)
          # HP Dựng Hình writes the hinge side it drew the door for (ban_le: trai / phai).
          prefer ||= {'trai'=>-1,'phai'=>1}[door[:dh_hinge].to_s]
          support,c=candidates.min_by do |sp,cc|
            r=hinge_rank(cc,prefer,typed[path_key(sp)]['role']=='side')
            chosen ? [r[1],r[0]]+r[2..] : r # a side chosen by hand wins over everything
          end
          previous=[door,c[:side]]
          jobs << [door,support,c,chosen]
        end
        jobs.each do |door,support,c,chosen|
          type=shared_support_type(c,jobs.reject { |j| j[0].equal?(door) || !j[1][:path].eql?(support[:path]) }.map(&:first),typed[path_key(support)]['role']=='side')
          template=by_type[type]
          unless template
            skipped << {'pair'=>"#{door[:name]} ↔ #{support[:name]}",'key'=>'ban_le','reason'=>"Cần mẫu bản lề tên kết thúc bằng \" #{type}\" (#{ {'A'=>'phủ hồi','B'=>'giữa hồi','C'=>'lọt hồi'}[type]})"};next
          end
          add_plan.call(door,support,template,'ban_le')
          plans.last['hinge_side']=chosen if chosen && plans.last && plans.last['a']==door[:path]
        end
      end
      if !refs['edge_banding'].to_s.empty?
        begin
          band=resolve_template.call(refs['edge_banding']);raise ArgumentError, 'Quy tắc dán cạnh phải chọn mẫu Nẹp dán cạnh' unless Operations.kind(band)=='edge_banding'
          panels.each { |p| add_plan.call(p,p,band,'edge_banding') }
        rescue ArgumentError => e;errors << {'pair'=>'Dán cạnh','reason'=>e.message};end
      end
      # Make unhandled enabled rules visible; no claim that the entire catalog is generated.
      refs.each do |key,ref|
        next if ref.to_s.empty? || used.include?(key) || %w[back_groove ranh_day_ngan_keo edge_banding ban_le].include?(key)
        if key=='bat_vit_khong_lo_vit'
          skipped << {'pair'=>'Quy tắc '+key,'key'=>key,'reason'=>'Bắt vít không lộ vít: HP LINK chưa sinh thao tác này (OneClick tự xử lý khi xuất).'};next
        end
        skipped << {'pair'=>'Quy tắc '+key,'key'=>key,'reason'=>'Không tìm thấy vai trò / hình học tương ứng trong vùng chọn; chưa sinh thao tác này.'}
      end
      items=plans.filter_map do |plan|
        next unless plan['operation']=='connector' && plan['_boards'] && !plan['_suppressed'] && !plan['_features'].to_a.empty?
        a,b,peers=plan['_boards']
        regen=lambda { |changes| Operations.generate(plan.merge(changes),a,b,policy,peers) }
        {record:plan,a:a,b:b,features:plan['_features'],regen:regen}
      end
      offset=policy['two_face_offset'].to_f
      stagger_two_faces!(items,offset)
      warnings=offset>0 ? clear_through!(items,offset) : []
      items.each { |item| item[:record]['_features']=item[:features] }
      warnings.each do |x,y|
        skipped << {'pair'=>"#{x[:record]['_pair']} / #{y[:record]['_pair']}",'key'=>'two_face','reason'=>'Gia công hai mặt cùng tấm chồng nhau, tổng độ sâu ≥ dày tấm (dễ thủng): kiểm tra, dùng Di chuyển liên kết nếu cần.'}
      end
      {'plans'=>plans,'panels'=>panels.map { |p| {'path'=>p[:path],'name'=>p[:name],'role'=>typed[path_key(p)]} },
       'contacts'=>contacts,'skipped'=>skipped,'errors'=>errors}
    end
  end
end
