# encoding: UTF-8
# Rule-set relations follow the cabinet. On Cập nhật every cabinet that was linked by a rule
# set is linked again from its current geometry with the same rule set, so boards that
# OneClick redrew (new ids), resized, added or removed are always handled the same way as
# a fresh run. Relations are matched to the previous ones by the boards' OneClick sheet_id,
# which keeps their id, drawn output and the user's own choices (cam face, flipped / moved /
# deleted positions, hinge side, single-edge banding). Hand-made relations, and rule-set
# runs on a hand-picked set of boards, keep the anchor recovery.
require 'digest'
module HPLink3
  # Choices made on a relation after it was generated; they move to the regenerated one.
  CARRIED_KEYS=%w[outputs output_pid output_format output_fingerprint signature anchors flipped_stations
                  station_moves excluded_stations hinge_side band_faces].freeze
  class << self
    # Stable name of a board across OneClick redraws: sheet_id, else an HP token, else pid.
    def panel_ident(entity)
      sid=oneclick_attribute(entity,'sheet_id');return "s:#{sid}" if sid
      token=entity.get_attribute(DICT,'source_uuid',nil);return "t:#{token}" if token
      "p:#{entity.persistent_id}"
    end
    def saved_ident(record,owner)
      ident=(record['ident'] || {})[owner];return ident if ident
      entity=(resolve(Sketchup.active_model,record[owner]).last rescue nil);return panel_ident(entity) if entity
      identity=record.dig('anchors','sources',owner,'identity') || {}
      sid=(identity['external'] || {}).find { |k,_| k.end_with?(':sheet_id') }
      return "s:#{sid[1]}" if sid
      identity['token'] ? "t:#{identity['token']}" : nil
    end
    def remember_idents!(model,data)
      data.each do |record|
        %w[a b].each do |owner|
          entity=(resolve(model,record[owner]).last rescue nil)
          (record['ident'] ||= {})[owner]=panel_ident(entity) if entity
        end
      end
    end
    # A cabinet: OneClick frame, or a cabinet group of HP Dựng Hình (TuCauThang_Tu).
    def fuji_frame?(entity)
      entity.get_attribute('fuji_dict','comp_type',nil)=='FujiFrame' || (entity.definition.get_attribute('fuji_dict','comp_type',nil)=='FujiFrame' rescue false) ||
        !entity.get_attribute('TuCauThang_Tu','params',nil).nil?
    end
    # The cabinet a rule-set relation belongs to. Runs since 2.0 store it; a run on hand-picked
    # boards stores none (anchor recovery). Older files: the innermost OneClick frame around
    # the board, never a room group around several cabinets.
    def cabinet_of(record)
      workflow=record['workflow'] || {}
      return nil unless workflow['mode']=='auto' && workflow['rule_set_id']
      return workflow['cabinet'] if workflow['cabinet']
      return nil if workflow.key?('run')
      path=(resolve(Sketchup.active_model,record['a']) rescue nil);return nil unless path
      index=path.rindex { |e| fuji_frame?(e) };index && index<path.length-1 ? path.first(index+1).map(&:persistent_id) : nil
    end
    # One key per generated relation: hinges by door, banding by board + band, joints by the
    # pair of boards in either order (the rule set may swap which board is A after an edit).
    def refresh_key(op,ida,idb,record)
      case op
      when 'hinge' then [op,ida]
      when 'edge_banding' then [op,ida,record.dig('template','id')]
      when 'connector' then [op]+[ida.to_s,idb.to_s].sort
      else [op,ida,idb]
      end
    end
    # Rule-set relations the user deleted on purpose: not generated again by Cập nhật (a new
    # run of the rule set on that cabinet starts clean).
    def removed_keys(model);JSON.parse(model.get_attribute(DICT,'auto_removed','{}')) rescue {};end
    def note_removed!(model,list)
      removed=removed_keys(model);changed=false
      list.each do |r|
        cabinet=cabinet_of(r);next unless cabinet
        # Both names of each board: its sheet_id, and its pid — Cập nhật names a board by pid
        # when two boards of the cabinet share a sheet_id (a board copied inside it), and the
        # deleted relation must stay deleted either way.
        names=%w[a b].map { |o| [saved_ident(r,o),r[o].is_a?(Array) && r[o].last ? "p:#{r[o].last}" : nil].compact.uniq }
        names[0].product(names[1].empty? ? [nil] : names[1]).each do |ia,ib|
          (removed[cabinet.join('/')] ||= []) << JSON.generate(refresh_key(r['operation'],ia,ib,r));changed=true
        end
      end
      model.set_attribute(DICT,'auto_removed',JSON.generate(removed.transform_values(&:uniq))) if changed
    end
    def forget_removed!(model,cabinet_keys)
      removed=removed_keys(model);return if (removed.keys & cabinet_keys).empty?
      cabinet_keys.each { |k| removed.delete(k) };model.set_attribute(DICT,'auto_removed',JSON.generate(removed))
    end
    # The cabinet's frame, or the frame OneClick put in its place (same depth, found by its
    # identity) unless that frame already is another linked cabinet (a copy).
    # Same frame found anywhere in the model (the cabinet was grouped into a room or taken
    # out of one): by its persistent id, else by its saved identity when that is unique.
    def find_frame(model,pid,saved,live_keys)
      hits=[];queue=model.entities.select { |e| instance?(e) }.map { |e| [e] };visits=0
      until queue.empty? || visits>20_000
        path=queue.shift;node=path.last;visits+=1
        next if node.get_attribute(DICT,'generated',false)
        return path if node.persistent_id==pid
        hits << path if saved && identity_score(saved,identity_info(node))>=95
        entities(node).each { |c| queue << path+[c] if instance?(c) } if path.length<8
      end
      hits=hits.reject { |p| live_keys.include?(p.map(&:persistent_id).join('/')) }
      hits.length==1 ? hits.first : nil
    end
    def cabinet_root(model,ids,records,live_keys)
      return resolve(model,ids) if (resolve(model,ids) rescue nil)
      saved=records.map { |r| (r.dig('anchors','scope') || [])[ids.length-1] }.compact.first
      moved=find_frame(model,ids.last,saved,live_keys);return moved if moved
      records.each do |record|
        chain=record.dig('anchors','scope');next unless chain.is_a?(Array) && chain.length>=ids.length
        path=(recover_scope(model,chain.first(ids.length)) rescue nil);next unless path
        # That frame already carries its own relations: it is a copy, and the cabinet these
        # relations belonged to was deleted.
        return :deleted if live_keys.include?(path.join('/'))
        return resolve(model,path)
      end
      nil
    end
    # Is the pair of an old relation still in contact (only asked when the rule set reported
    # an error, to keep that pair's relation instead of dropping it)?
    def pair_alive?(record,a,b)
      case record['operation']
      when 'hinge' then !Operations.loose_hinges(!!record['hinge_side']) { Operations.hinge_contact(a,b) }.nil?
      when 'groove' then !Operations.groove_contact(a,b).nil?
      when 'edge_banding' then true
      else !(Workflow.oriented_contact(a,b) rescue nil).nil?
      end
    rescue ArgumentError
      false
    end
    # Returns {data:, retired:, touched: [ids to plan], removed_moves: [[old key, new key]]}.
    def refresh_cabinets!(model,data,config,only=nil)
      result={data:data,retired:[],touched:[],removed_moves:[]}
      return result unless config
      # Files from before 3.30: a room made unique moved the boards' paths but left the cabinet
      # on old ids. The boards' path still holds the cabinet at the same depth: take it from there.
      data.each do |r|
        cab=r.dig('workflow','cabinet');next unless cab.is_a?(Array) && !cab.empty? && r['a'].is_a?(Array) && r['a'].length>cab.length
        own=r['a'].first(cab.length);next if own==cab
        next unless (resolve(model,r['a']) rescue nil) && !(resolve(model,cab) rescue nil)
        r['workflow']['cabinet']=own
      end
      cabinets=data.to_h { |r| [r['id'],cabinet_of(r)] }
      groups=data.group_by { |r| (c=cabinets[r['id']]) && c.join('/') };groups.delete(nil)
      # A run on a sub-frame inside an already linked cabinet belongs to that cabinet.
      groups.keys.sort_by(&:length).each do |key|
        outer=groups.keys.find { |k| k!=key && key.start_with?(k+'/') }
        groups[outer].concat(groups.delete(key)) if outer
      end
      live_keys=groups.keys.select { |k| (resolve(model,k.split('/').map(&:to_i)) rescue nil) }
      saved_roles=JSON.parse(model.get_attribute(DICT,'roles','{}')) rescue {}
      ident_roles=JSON.parse(model.get_attribute(DICT,'roles_ident','{}')) rescue {}
      all_removed=removed_keys(model)
      groups.each do |key,olds|
        next if only && olds.none? { |r| only.call(r) } && !only.call({'a'=>key.split('/').map(&:to_i),'b'=>[]})
        begin
          refresh_one!(model,result,config,key,olds,live_keys,saved_roles,ident_roles,all_removed)
        rescue ArgumentError => e
          Sketchup.status_text="HP LINK: #{e.message}"
        end
      end
      result
    end
    def refresh_one!(model,result,config,key,olds,live_keys,saved_roles,ident_roles,all_removed)
      root=cabinet_root(model,key.split('/').map(&:to_i),olds,live_keys)
      if root==:deleted
        result[:retired].concat(olds);result[:data]=result[:data].reject { |r| olds.include?(r) };return
      end
      return unless root
      new_key=root.map(&:persistent_id).join('/')
      workflow=olds.first['workflow'];set_id=workflow['rule_set_id'];product=workflow['product'] || 'wardrobe'
      return unless (config['rule_sets'] || []).any? { |s| s['id']==set_id }
      # Hidden boards (doors hidden to look inside) still belong to the cabinet.
      panels=scan_roots(model,[root],true)['panels'];return if panels.empty?
      raw=panels.to_h { |p| [p[:path],panel_ident(p[:entity])] }
      counts=raw.values.tally
      # Two boards with one sheet_id (a board copied inside the cabinet) are told apart by pid.
      idents=raw.to_h { |path,id| [path,counts[id]>1 ? "p:#{path.last}" : id] };by_ident=idents.invert
      # A relation whose board is still where it was takes that board's ident (two boards with
      # one sheet_id, the two corner_back boards of OneClick, are told apart by pid).
      ident_of=lambda do |r,o|
        stored=r.dig('ident',o);live=idents[r[o]]
        live && (stored.nil? || stored==raw[r[o]] || stored==live) ? live : (stored || saved_ident(r,o))
      end
      removed=(all_removed[key] || [])|(all_removed[new_key] || [])
      manual_list=result[:data].reject { |r| r.dig('workflow','mode')=='auto' }
      print=Digest::SHA256.hexdigest(JSON.generate([panels.map { |p| [idents[p[:path]],p[:path],p[:center].map { |v| v.round(2) },p[:sizes].map { |v| v.round(2) },p[:axes].flatten.map { |v| v.round(4) },p[:oc_sheet_type]] }.sort_by(&:to_s),
        Workflow.rule_map(config,set_id,product),Workflow.custom_rules(config,set_id,product),Workflow.settings(config),(config['rules'] || []).select { |r| r['set_id']==set_id && r['key']=='ban_le' },
        removed.sort,saved_roles,ident_roles,manual_list.map { |r| [r['a'],r['b'],r['operation']] },new_key]))
      return if new_key==key && olds.all? { |r| r.dig('workflow','cabinet_print')==print }
      overrides=saved_roles.dup
      panels.each { |p| role=ident_roles[idents[p[:path]]];overrides[p[:path].join('/')]=role if role }
      options=(workflow['run'] || {}).dup
      sides={};olds.each { |r| next unless r['hinge_side'] && r['operation']=='hinge';door=by_ident[ident_of.(r,'a')];sides[door.join('/')]=r['hinge_side'] if door }
      options['hinge_sides']=sides
      # Cam faces look at the boards around the cabinet too (the next cabinet's side).
      options['solids']=lambda { result[:solids] ||= solid_index(model) }
      report=Workflow.auto_plan(panels,config,set_id,product,overrides,options)
      # Pairs that already have a hand-made relation of the same kind are left to it.
      manual=manual_list.flat_map do |r|
        ia=ident_of.(r,'a');ib=ident_of.(r,'b')
        [refresh_key(r['operation'],ia,ib,r),refresh_key(r['operation'],ib,ia,r)].map { |k| JSON.generate(k) }
      end
      # Boards banded by hand as a whole (not one edge): the rule set leaves their banding alone.
      hand_banded=manual_list.select { |r| r['operation']=='edge_banding' && !r.dig('workflow','edges') }.map { |r| ident_of.(r,'a') }
      old_by_key={}
      olds.each { |r| old_by_key[JSON.generate(refresh_key(r['operation'],ident_of.(r,'a'),ident_of.(r,'b'),r))] ||= r }
      fresh=[];used={}
      report['plans'].each do |draft|
        record=draft.reject { |k,_| k.start_with?('_') };record['datum']='a_local'
        ida=idents[record['a']];idb=idents[record['b']]
        own_key=JSON.generate(refresh_key(record['operation'],ida,idb,record))
        next if removed.include?(own_key) || (record['operation']!='edge_banding' && manual.include?(own_key))
        next if record['operation']=='edge_banding' && hand_banded.include?(ida)
        old=old_by_key[own_key]
        run=workflow['run'] || {}
        if old && !used[old['id']]
          used[old['id']]=true;record['id']=old['id']
          CARRIED_KEYS.each { |k| record[k]=old[k] if old.key?(k) }
          # Moves made with Di chuyển liên kết only; older files mixed in automatic ones.
          record.delete('station_moves') unless old['user_moved']
          record['user_moved']=true if old['user_moved']
          if old['face_locked'] then record['face_sign']=old['face_sign'];record['face_locked']=true end
          # Edges given to another band with the single-edge tool stay with that band.
          %w[edges glue_all_edges hand_edges].each { |k| record['workflow'][k]=old['workflow'][k] if old['workflow'].key?(k) }
          record['status']=old['status']
        else
          record['id']=SecureRandom.uuid;record['status']='new'
        end
        record['workflow']=record['workflow'].merge('cabinet'=>root.map(&:persistent_id),'run'=>run,'cabinet_print'=>print)
        record['ident']={'a'=>ida,'b'=>idb}
        fresh << record;result[:touched] << record['id']
      end
      # A pair the rule set failed on this time keeps its old relation while its boards are
      # still in contact; everything else that is no longer produced goes.
      errors=!report['errors'].empty?
      olds.each do |r|
        next if used[r['id']]
        a=(id=ident_of.(r,'a')) && by_ident[id];b=(id=ident_of.(r,'b')) && by_ident[id]
        pa=a && panels.find { |p| p[:path]==a };pb=b && panels.find { |p| p[:path]==b }
        if errors && pa && pb && pair_alive?(r,pa,pb)
          fresh << r.merge('a'=>a,'b'=>b,'workflow'=>r['workflow'].merge('cabinet'=>root.map(&:persistent_id),'cabinet_print'=>print))
        else
          result[:retired] << r
        end
      end
      result[:removed_moves] << [key,new_key] if new_key!=key && all_removed[key]
      result[:data]=result[:data].reject { |r| olds.include?(r) }+fresh
    end
  end
end
