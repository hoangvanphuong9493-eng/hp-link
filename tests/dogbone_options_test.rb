# encoding: UTF-8
# Dogbone D1 / D2 holes: their cut type (Kiểu đường cắt) and "Mặt đối diện" (drilled from
# the receiving board's other face). The stock template (no D1 / D2) is unchanged.
require_relative 'helpers'
class DogboneOptionsTest < Minitest::Test
  include CabinetHelpers
  def dogbone_config(cut: nil,opposite: false,d1_out: false,d2_out: false)
    cfg=JSON.parse(JSON.generate(config))
    t=cfg['templates'].find { |x| x['name']=='Dogbone 60' }
    set=->(k,v) { t['fields'].find { |f| f['key']==k }['value']=v }
    {'holeD1.diameter'=>3,'holeD1.cutDepth'=>'5','holeD1.toolName'=>'T1','holeD2.diameter'=>3,'holeD2.cutDepth'=>'5','holeD2.toolName'=>'T1',
     'distance_l3'=>'20','distance_l4'=>'20'}.each { |k,v| set.(k,v) }
    %w[holeD1 holeD2].each { |s| set.("#{s}.cutType",cut) } if cut
    set.('opposite',opposite);set.('holeD1.opposite',d1_out);set.('holeD2.opposite',d2_out)
    cfg
  end
  def joint;by('connector').find { |r| names(r)==['Chia 1','Tấm nóc'] };end
  def holes(r);HPLink3.output_groups(@model,r).map { |g| JSON.parse(g.get_attribute(HPLink3::DICT,'feature')) }.select { |f| %w[holeD1 holeD2].include?(f['name']) };end
  def test_d1_d2_drilled_on_the_slot_face_by_default
    build(dividers:[400],door: :none,shelves:[]);run_rules([@frame],dogbone_config)
    r=joint;assert_equal 'ok',r['status']
    hs=holes(r);assert_equal 4,hs.length,'two dogbones, D1 and D2 each'
    top_underside=720-T
    hs.each do |h|
      assert_equal 'drill',h['cut_type'];assert_equal 3.0,h['diameter'];assert_equal 5.0,h['depth']
      assert_in_delta top_underside,h['center'][2],0.01,'on the face the divider meets'
      assert_operator h['normal'][2],:>,0.99,'drilled up into the top'
    end
  end
  def test_cut_type_of_the_holes
    build(dividers:[400],door: :none,shelves:[]);run_rules([@frame],dogbone_config(cut:'inside'))
    assert_equal ['inside'],holes(joint).map { |h| h['cut_type'] }.uniq
  end
  def test_opposite_face
    build(dividers:[400],door: :none,shelves:[]);report=run_rules([@frame],dogbone_config(opposite:true))
    assert_empty report['errors'].map { |e| e['reason'] }
    r=joint;assert_equal 'ok',r['status']
    hs=holes(r);assert_equal 4,hs.length
    hs.each do |h|
      assert_in_delta 720,h['center'][2],0.01,'on the top face of the top board'
      assert_operator h['normal'][2],:<,-0.99,'drilled down from the outside'
    end
    slot=HPLink3.output_groups(@model,r).map { |g| JSON.parse(g.get_attribute(HPLink3::DICT,'feature')) }.find { |f| f['name']=='Dogbone âm' }
    assert_operator slot['normal'][2],:>,0.99,'the slot stays on the divider side'
  end
  # 3.39: each hole has its own "Mặt đối diện".
  def test_opposite_face_per_hole
    build(dividers:[400],door: :none,shelves:[]);run_rules([@frame],dogbone_config(d1_out:true))
    hs=holes(joint);assert_equal 4,hs.length
    hs.select { |h| h['name']=='holeD1' }.each { |h| assert_in_delta 720,h['center'][2],0.01;assert_operator h['normal'][2],:<,-0.99 }
    hs.select { |h| h['name']=='holeD2' }.each { |h| assert_in_delta 720-T,h['center'][2],0.01;assert_operator h['normal'][2],:>,0.99 }
  end
  # Untitled.skp: Dogbone 60_KHOANMOI made by hand between the shelf and the left side:
  # the pilot holes go to the outside of the side.
  def test_manual_shelf_to_side_holes_on_the_outside_of_the_side
    build(door: :none)
    cfg=dogbone_config(d1_out:true,d2_out:true);t=cfg['templates'].find { |x| x['name']=='Dogbone 60' }
    shelf=[@frame,board('Đợt 1')].map(&:persistent_id);side=[@frame,board('Hồi trái')].map(&:persistent_id)
    HPLink3.manual_execute({'template'=>t,'catalog'=>cfg['templates'],'a_path'=>shelf,'b_path'=>side,'face_sign'=>1,'placement'=>{'mode'=>'row'}},false)
    r=data.find { |x| x['a']==shelf && x['b']==side };assert_equal 'ok',r['status'],r['error']
    hs=holes(r);refute_empty hs
    hs.each { |h| assert_in_delta 0,h['center'][0],0.01,'outer face of the left side (x = 0)';assert_operator h['normal'][0],:>,0.99 }
  end
end
