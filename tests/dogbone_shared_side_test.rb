# encoding: UTF-8
# Dogbone with pilot holes drilled from the far face (Mặt đối diện, Dogbone 60_KHOANMOI:
# L3 = L4 = 20, D 3 x 5) on a shared divider / middle side: the shelves left and right at
# the same height. The pilot holes of one joint come out on the face the other shelf is
# slotted into: they keep two_face_offset (10 mm) away from its slots, the slots (13 + 13
# deep in 17.5) never overlap through the board — by the rule set, by hand, after Cập nhật.
require_relative 'helpers'
class DogboneSharedSideTest < Minitest::Test
  include CabinetHelpers
  OFFSET=10.0
  def pilot_config(rule: false)
    cfg=JSON.parse(JSON.generate(config))
    t=cfg['templates'].find { |x| x['name']=='Dogbone 60' }
    set=->(k,v) { t['fields'].find { |f| f['key']==k }['value']=v }
    {'holeD1.diameter'=>3,'holeD1.cutDepth'=>'5','holeD1.toolName'=>'T1','holeD2.diameter'=>3,'holeD2.cutDepth'=>'5','holeD2.toolName'=>'T1',
     'distance_l3'=>'20','distance_l4'=>'20','holeD1.opposite'=>true,'holeD2.opposite'=>true}.each { |k,v| set.(k,v) }
    if rule
      s=cfg['rule_sets'].first
      cfg['rules'].find { |x| x['set_id']==s['id'] && x['key']=='chia_ngang_chia_dung_tiep_xuc' && x['product']=='wardrobe' }['template']=t['id']
    end
    [cfg,t]
  end
  def shelves;by('connector').select { |r| names(r)[1]=='Chia 1' && names(r)[0].start_with?('Đợt') };end
  # Machining of a relation on the divider: [face x, y from, y to, kind].
  def on_divider(r)
    HPLink3.output_groups(@model,r).map { |g| JSON.parse(g.get_attribute(HPLink3::DICT,'feature')) }.select { |f| f['owner']=='b' }.map do |f|
      pts=f['center'] ? [f['center']] : f['points'];ys=pts.map { |p| p[1] };rad=f['center'] ? f['diameter']/2.0 : 0
      [pts.first[0].round(2),ys.min-rad,ys.max+rad,f['center'] ? :hole : :slot]
    end
  end
  def gap(p,q);[q[1]-p[2],p[1]-q[2]].max;end
  def assert_clear
    one,two=shelves.map { |r| on_divider(r) };refute_nil two
    [[one,two],[two,one]].each do |mine,theirs|
      mine.select { |m| m[3]==:hole }.each do |h|
        theirs.select { |o| o[0]==h[0] }.each { |o| assert_operator gap(h,o),:>=,OFFSET-0.01,"pilot hole #{h.inspect} on #{o.inspect}" }
      end
      mine.select { |m| m[3]==:slot }.each do |s|
        theirs.select { |o| o[3]==:slot && o[0]!=s[0] }.each { |o| assert_operator gap(s,o),:>,0,'slots overlapping right through the divider' }
      end
    end
  end
  def test_rule_set
    build(dividers:[400],door: :none,shelves:[360]);cfg,=pilot_config(rule:true);report=run_rules([@frame],cfg)
    assert_empty report['errors'].map { |e| e['reason'] },'no "Dogbone âm: không nằm trên mặt thật" any more'
    assert_equal %w[ok ok],shelves.map { |r| r['status'] };assert_clear
  end
  def test_by_hand_then_update
    build(dividers:[400],door: :none,shelves:[360]);cfg,t=pilot_config
    ['Đợt 1','Đợt 1-1'].each do |s|
      a=[@frame,board(s)].map(&:persistent_id);b=[@frame,board('Chia 1')].map(&:persistent_id)
      HPLink3.manual_execute({'template'=>t,'catalog'=>cfg['templates'],'a_path'=>a,'b_path'=>b,'face_sign'=>1,'placement'=>{'mode'=>'row'}},false)
    end
    assert_equal %w[ok ok],shelves.map { |r| r['status'] };assert_clear
    placed=shelves.map { |r| on_divider(r) }
    2.times { HPLink3.update(@model) }
    assert_clear;assert_equal placed,shelves.map { |r| on_divider(r) },'Cập nhật keeps the positions'
  end
  # Rule set 1 (camdogbone shelves): 3.38 dropped Đợt 1-1 ↔ Chia 1 ("xung đột"); now made.
  def test_camdogbone_shelves_both_sides_are_made
    build(dividers:[400],door: :none,shelves:[360]);cfg,=pilot_config;report=run_rules([@frame],cfg)
    assert_empty report['errors'].map { |e| [e['pair'],e['reason']] }
    assert_equal [['Đợt 1 ↔ Chia 1','camdogbone','ok'],['Đợt 1-1 ↔ Chia 1','camdogbone','ok']],summary('connector').select { |n,_| n.end_with?('Chia 1') && n.start_with?('Đợt') }
    assert_clear
  end
  def test_without_far_face_holes_unchanged
    # Pilot holes on the slot face (no Mặt đối diện): the far-face rule does not apply.
    build(dividers:[400],door: :none,shelves:[360]);cfg,t=pilot_config
    %w[holeD1.opposite holeD2.opposite].each { |k| t['fields'].find { |f| f['key']==k }['value']=false }
    a=[@frame,board('Đợt 1')].map(&:persistent_id);b=[@frame,board('Chia 1')].map(&:persistent_id)
    HPLink3.manual_execute({'template'=>t,'catalog'=>cfg['templates'],'a_path'=>a,'b_path'=>b,'face_sign'=>1,'placement'=>{'mode'=>'row'}},false)
    r=shelves.first;assert_equal 'ok',r['status'];assert_nil r['auto_moves']
    assert on_divider(r).all? { |m| (m[0]-(400-T/2)).abs<0.01 },'everything on the face the shelf meets'
  end
end
