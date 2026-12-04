# encoding: UTF-8
# Giường (product "bed") as OneClick draws it (d764a064-Untitled.skp, "PB G"): a standing
# cabinet laid on its back (frame up = -x). Double sides (Hồi kép), a 65 mm cleat frame
# (Tấm đứng / Tấm ngang), a long rail (Thanh chia đứng) crossing three cross rails (Thanh
# chia ngang) by halved joints, every rail notched 17.5 x 65 at its ends round the cleats.
# OneClick joins: each Hồi to Tấm nóc and to the inner Tấm đáy, the long rail to Tấm nóc /
# Tấm đáy and each cross rail to both inner Hồi: D12, two cams at 50 and 135 (joint 185 long).
# Nothing between the crossing rails, nothing on the cleats.
require_relative 'helpers'
module BedModel
  module_function
  # Notched rails: outline in the bed's [x, z] (thin along y) or [y, z] (thin along x).
  def rail_x(parent,name,outline,y0,y1,fuji)
    g=FakeBuild.prism(parent,name,outline.map { |x,z| [z,x] },y0,y1,fuji)
    g.transformation=Geom::Transformation.axes(Geom::Point3d.new(0,0,0),[0,0,1],[1,0,0],[0,1,0]);g
  end
  def rail_y(parent,name,outline,x0,x1,fuji)
    g=FakeBuild.prism(parent,name,outline,x0,x1,fuji)
    g.transformation=Geom::Transformation.axes(Geom::Point3d.new(0,0,0),[0,1,0],[0,0,1],[1,0,0]);g
  end
  # Bed coordinates (mm): headboard (Tấm nóc) at x 0, foot (Tấm đáy) at x 2112.5, sides
  # along x, the deck on top (z 260). lying: false keeps the frame standing (same boards).
  def build(model,lying: true)
    f=model.entities.add_group;f.name='PB G';f.set_attribute('fuji_dict','comp_type','FujiFrame');e=f.entities
    b=->(name,lo,hi,type,id,parent=e) { FakeBuild.box(parent,name,lo,hi,'sheet_type'=>type,'sheet_id'=>id) }
    sub=->() { s=e.add_group;s.set_attribute('fuji_dict','comp_type','FujiSubFrame');s.entities }
    b.('Tấm đứng 1',[17.5,35,185],[2077.5,52.5,250],'normal','TD1',sub.())
    b.('Tấm đứng 2',[17.5,1827.5,185],[2077.5,1845,250],'normal','TD2',sub.())
    b.('Tấm ngang 1',[2060,52.5,185],[2077.5,1827.5,250],'normal','TN1',sub.())
    b.('Tấm ngang 2',[17.5,52.5,185],[35,1827.5,250],'normal','TN2',sub.())
    d=sub.()
    b.('Cánh 1',[19.5,37,260],[2075.5,939,277.5],'smart_door','C1',d).set_attribute('fuji_dict','comp_type','door')
    b.('Cánh 2',[19.5,941,260],[2075.5,1843,277.5],'smart_door','C2',d).set_attribute('fuji_dict','comp_type','door')
    s=sub.();slots=[519.4,1038.8,1558.2]
    long=[[17.5,0]]+slots.flat_map { |x| [[x,0],[x,127],[x+17.5,127],[x+17.5,0]] }+[[2077.5,0],[2077.5,185],[2060,185],[2060,250],[35,250],[35,185],[17.5,185]]
    rail_x(s,'Thanh chia đứng',long,931.2,948.7,'sheet_type'=>'VER_HALVED_JOINT','sheet_id'=>'TCD')
    cross=[[35,0],[1845,0],[1845,185],[1827.5,185],[1827.5,250],[948.7,250],[948.7,123],[931.2,123],[931.2,250],[52.5,250],[52.5,185],[35,185]]
    slots.reverse.each_with_index { |x,i| rail_y(s,"Thanh chia ngang #{i+1}",cross,x,x+17.5,'sheet_type'=>'HOZ_HALVED_JOINT','sheet_id'=>"TCN#{i+1}") }
    b.('Tấm nóc',[0,0,0],[17.5,1880,900],'TOP','NOC')
    b.('Hồi trái ngoài',[17.5,0,0],[2077.5,17.5,300],'ENDL','HT1');b.('Hồi trái trong',[17.5,17.5,0],[2077.5,35,300],'ENDL','HT2')
    b.('Hồi phải ngoài',[17.5,1862.5,0],[2077.5,1880,300],'ENDR','HP1');b.('Hồi phải trong',[17.5,1845,0],[2077.5,1862.5,300],'ENDR','HP2')
    b.('Tấm đáy ngoài',[2095,0,0],[2112.5,1880,300],'BOTTOM','DAY1');b.('Tấm đáy trong',[2077.5,0,0],[2095,1880,300],'BOTTOM','DAY2')
    b.('Giằng trên',[-17.5,0,785],[0,1880,850],'TOP_STRETCHER','GT')
    if lying
      frame=Geom::Transformation.axes(Geom::Point3d.new(2112.5/25.4,0,0),[0,1,0],[0,0,-1],[-1,0,0])
      e.to_a.each { |c| c.transformation=frame.inverse*c.transformation };f.transformation=frame
    end
    f
  end
end
class BedTest < Minitest::Test
  include Helpers
  # Rule set 2 with the bed rules the user has (D12) and no hinge on the deck.
  def bed_config(height: 1600)
    cfg=JSON.parse(JSON.generate(config));set=cfg['rule_sets'].find { |s| s['name']=='Bộ quy luật 2' }
    d12=cfg['templates'].find { |t| t['name']=='D12' }
    set['products']['bed']=%w[hoi_noc hoi_day chia_noc_day hoi_tam_dung].to_h { |k| [k,"#{d12['oneclick_type']}/#{d12['id']}"] }
    cfg['settings'].find { |x| x['key']=='cam_face_height' }['value']=height
    [cfg,set['id']]
  end
  def run_bed(lying: true,height: 1600)
    @model=Sketchup::Model.new;@bed=BedModel.build(@model,lying:lying)
    cfg,id=bed_config(height:height);@model.selection.clear;@model.selection.add(@bed)
    @report=HPLink3.auto_execute({'config'=>cfg,'rule_set_id'=>id,'product'=>'bed','options'=>{'hinges'=>false}},false)
  end
  def joints(status='ok');by('connector').select { |r| r['status']==status }.map { |r| names(r).join(' ↔ ') }.sort;end
  def relation(a,b);by('connector').find { |r| names(r)==[a,b] };end
  def cams(r);HPLink3.output_groups(@model,r).map { |g| JSON.parse(g.get_attribute(HPLink3::DICT,'feature')) }.select { |f| f['name']=='CAM mặt' };end
  ONECLICK=(%w[Hồi\ trái\ ngoài Hồi\ trái\ trong Hồi\ phải\ ngoài Hồi\ phải\ trong].flat_map { |h| ["#{h} ↔ Tấm nóc","#{h} ↔ Tấm đáy trong"] }+
            ['Thanh chia đứng ↔ Tấm nóc','Thanh chia đứng ↔ Tấm đáy trong']+
            (1..3).flat_map { |i| ["Thanh chia ngang #{i} ↔ Hồi trái trong","Thanh chia ngang #{i} ↔ Hồi phải trong"] }).sort.freeze
  def test_same_joints_as_oneclick
    run_bed
    assert_empty @report['errors'],'no "CAM mặt: vượt biên tấm" on the notched rails'
    assert_equal ONECLICK,joints
    assert by('connector').all? { |r| r['template']['name']=='D12' }
    # The crossing rails are a halved joint: no cam, reported.
    crossings=@report['skipped'].select { |s| s['key']=='khau' }.map { |s| s['pair'] }.sort
    assert_equal (1..3).map { |i| "Thanh chia đứng ↔ Thanh chia ngang #{i}" },crossings
    refute joints.any? { |j| j.include?('Thanh chia đứng') && j.include?('Thanh chia ngang') }
    # The 65 mm cleats stay under Chiều dài tối thiểu cho liên kết (90), as before.
    assert joints('suppressed').all? { |j| j.match?(/Tấm (đứng|ngang)/) }
  end
  def test_two_cams_at_50_and_135_on_the_notched_rails
    run_bed
    long=cams(relation('Thanh chia đứng','Tấm nóc'))
    assert_equal [50.0,135.0],long.map { |f| f['center'][2].round(1) }.sort,'joint 185 long (notch 65 at the top), L1 50'
    long.each { |f| assert_in_delta 17.5+34.5,f['center'][0],0.01 }
    side=cams(relation('Thanh chia ngang 1','Hồi trái trong'))
    assert_equal [50.0,135.0],side.map { |f| f['center'][2].round(1) }.sort
    side.each { |f| assert_in_delta 35+34.5,f['center'][1],0.01 }
  end
  def test_doubled_sides_take_the_cam_on_the_inside_face
    run_bed
    {'Hồi trái ngoài'=>17.5,'Hồi trái trong'=>35,'Hồi phải trong'=>1845,'Hồi phải ngoài'=>1862.5}.each do |side,y|
      %w[Tấm\ nóc Tấm\ đáy\ trong].each do |end_board|
        list=cams(relation(side,end_board));assert_equal 2,list.length
        list.each { |f| assert_in_delta y,f['center'][1],0.01,"#{side} ↔ #{end_board}: never on the outside of the bed" }
      end
    end
    assert cams(relation('Thanh chia đứng','Tấm nóc')).all? { |f| (f['center'][1]-948.7).abs<0.01 },'as OneClick: +y face'
  end
  def test_cross_rails_face_as_shelves_of_the_laid_cabinet
    # Lying cabinet: the cross rails are its shelves, cam underneath (towards the foot) up to
    # Cao đổi mặt cam from the foot, above it on top — measured along the bed.
    run_bed(height:1500)
    {1=>1575.7,2=>1056.3,3=>519.4}.each do |i,x|
      cams(relation("Thanh chia ngang #{i}",'Hồi trái trong')).each { |f| assert_in_delta x,f['center'][0],0.01,"rail #{i}" }
    end
  end
  def test_update_keeps_every_bed_joint
    run_bed;before=data.map { |r| [r['id'],r['status']] }.sort
    HPLink3.update(@model)
    assert_equal before,data.map { |r| [r['id'],r['status']] }.sort
    assert_equal ONECLICK,joints
  end
  def test_standing_frame_same_joints
    run_bed(lying:false)
    assert_empty @report['errors'];assert_equal ONECLICK,joints
  end
end
