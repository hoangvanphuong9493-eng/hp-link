# encoding: UTF-8
# Pilot holes of the hinge on the door, as OneClick (Untitled.skp, OneClick setting BẢN LỀ A:
# L2 48, L3 26.5, D1 3 / T1 / drill / depth 2): one hinge31 object per cup, both holes in
# it, sharing the cup's minifixID. A template without D1 / L2 makes no pilot hole.
require_relative 'helpers'
class HingePilotTest < Minitest::Test
  include CabinetHelpers
  def pilot_config(native: 1)
    cfg=JSON.parse(JSON.generate(config))
    cfg['templates'].select { |t| t['oneclick_type']=='hinge' }.each do |t|
      {'distance_l2'=>'48','distance_l3'=>'26.5','holeD1.diameter'=>3,'holeD1.toolDiameter'=>3,'holeD1.toolName'=>'T1','holeD1.cutDepth'=>'2','holeD1.cutPass'=>'1','holeD1.cutType'=>'drill'}.each do |k,v|
        t['fields'].find { |f| f['key']==k }['value']=v
      end
    end
    cfg['settings'].find { |s| s['key']=='output_oneclick_format' }['value']=native
    cfg
  end
  def outputs(r);HPLink3.output_groups(@model,r);end
  def features(r);outputs(r).map { |g| JSON.parse(g.get_attribute(HPLink3::DICT,'feature')) };end
  def test_no_pilot_holes_without_d1
    build;run_rules
    assert features(by('hinge').first).none? { |f| f['kind']=='holes' },'stock template: cups only, as before'
  end
  def test_pilot_holes_next_to_each_cup
    build;run_rules([@frame],pilot_config)
    hinge=by('hinge').first;assert_equal 'ok',hinge['status']
    cups=features(hinge).select { |f| f['name']=='Bản lề BẢN LỀ A' }
    pilots=features(hinge).select { |f| f['kind']=='holes' }
    assert_equal 2,cups.length;assert_equal 2,pilots.length,'one pilot pair per cup'
    cups.each do |cup|
      pair=pilots.find { |p| p['station']==cup['station'] };assert pair,'same position as its cup'
      zs=pair['points'].map { |q| q[2] }.sort
      assert_in_delta cup['center'][2]-24,zs[0],0.01;assert_in_delta cup['center'][2]+24,zs[1],0.01
      # The door's hinge edge is its left edge x = 1.5; cup at M 21.5, pilots at L3 26.5.
      assert_in_delta 1.5+21.5,cup['center'][0],0.01
      pair['points'].each { |q| assert_in_delta 1.5+26.5,q[0],0.01;assert_in_delta cup['center'][1],q[1],0.01 }
      assert_equal 3.0,pair['diameter'];assert_equal 2.0,pair['depth'];assert_equal 'T1',pair['tool']
    end
  end
  def test_oneclick_objects_hinge31_share_the_cup_id
    build;run_rules([@frame],pilot_config)
    groups=outputs(by('hinge').first)
    cups=groups.select { |g| g.get_attribute('fuji_dict','type')=='hinge35' }
    pilots=groups.select { |g| g.get_attribute('fuji_dict','type')=='hinge31' }
    assert_equal 2,cups.length;assert_equal 2,pilots.length
    assert_equal cups.map { |g| g.get_attribute('fuji_dict','minifixID') }.sort,pilots.map { |g| g.get_attribute('fuji_dict','minifixID') }.sort
    cfg=JSON.parse(pilots.first.get_attribute('fuji_dict','config_data'))
    assert_equal({'name'=>'BẢN LỀ A','diameter'=>3.0,'tool_diameter'=>3.0,'cut_depth'=>'2','cut_pass'=>'1','tool_name'=>'T1','itemKey'=>nil,'cut_type'=>'drill'},cfg)
    assert_equal '2',pilots.first.get_attribute('fuji_dict','cut_depth')
    assert pilots.first.get_attribute('fuji_dict','minifix_modal')
    assert_equal 48,pilots.first.entities.grep(Sketchup::Edge).length,'two holes of 24 segments in one object'
  end
  def test_hp_outlines_when_not_native
    # No shelf: the fake SketchUp cannot draw a male dogbone tab in HP outline mode.
    build(shelves:[]);run_rules([@frame],pilot_config(native: 0))
    groups=outputs(by('hinge').first)
    assert_equal 4,groups.length,'two cups and two pilot pairs'
    assert groups.none? { |g| g.get_attribute('fuji_dict','type') }
  end
  def test_pilot_holes_follow_their_cup
    build;run_rules([@frame],pilot_config)
    hinge=by('hinge').first
    HPLink3.delete_relation({'id'=>hinge['id'],'station'=>'hinge:first'})
    left=features(by('hinge').first)
    assert_equal ['hinge:last'],left.map { |f| f['station'] }.uniq,'deleting a cup deletes its pilot holes'
    redraw(@frame,w:800,d:580,h:900,shelves:[360],door: :overlay);HPLink3.update(@model)
    hinge=by('hinge').first
    assert_equal 'ok',hinge['status'];assert_equal 1,features(hinge).count { |f| f['kind']=='holes' }
  end
end
