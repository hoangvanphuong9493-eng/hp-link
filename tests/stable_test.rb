# encoding: UTF-8
# Guard of what works today (3.36): these tests describe the plugin as it is and must stay
# green when something is added. A failure here means a stable feature changed.
require_relative 'helpers'
class StableTest < Minitest::Test
  include CabinetHelpers
  def ids;data.map { |r| r['id'] }.sort;end
  def feature(r,name);HPLink3.output_groups(@model,r).map { |g| JSON.parse(g.get_attribute(HPLink3::DICT,'feature')) }.select { |f| f['name']==name };end
  # Every relation is ok (or suppressed on purpose) and each one's contours are in the model.
  def assert_healthy
    bad=data.reject { |r| %w[ok suppressed].include?(r['status']) }
    assert_empty bad.map { |r| [r['operation'],names(r),r['error']] }
    data.select { |r| r['status']=='ok' }.each do |r|
      next if r['operation']=='edge_banding'
      refute_empty HPLink3.output_groups(@model,r),"no contours for #{names(r)}"
    end
  end
  # --- Rule set on a standard OneClick cabinet ---------------------------------------
  def test_rule_set_on_a_standard_cabinet
    build;report=run_rules
    assert_empty report['errors']
    assert_equal [['Tấm nóc ↔ Hồi phải','D12','ok'],['Tấm nóc ↔ Hồi trái','D12','ok'],['Tấm đáy ↔ Hồi phải','D12','ok'],
                  ['Tấm đáy ↔ Hồi trái','D12','ok'],['Đợt 1 ↔ Hồi phải','camdogbone','ok'],['Đợt 1 ↔ Hồi trái','camdogbone','ok']].sort,summary('connector')
    assert_equal [['Hậu ↔ Hồi phải','PHAY HẬU','ok'],['Hậu ↔ Hồi trái','PHAY HẬU','ok'],['Hậu ↔ Tấm nóc','PHAY HẬU','ok'],['Hậu ↔ Tấm đáy','PHAY HẬU','ok']].sort,summary('groove')
    assert_equal 7,by('edge_banding').length,'one banding per board'
    assert_healthy
  end
  def test_divider_joints
    build(dividers:[400],door:[[1.5,398.5],[401.5,798.5]]);run_rules
    joints=summary('connector')
    assert_includes joints,['Chia 1 ↔ Tấm nóc','Dogbone 60','ok']
    assert_includes joints,['Chia 1 ↔ Tấm đáy','Dogbone 60','ok']
    assert_includes joints,['Đợt 1 ↔ Chia 1','camdogbone','ok']
    assert_includes joints,['Đợt 1-1 ↔ Chia 1','camdogbone','ok']
    assert_equal [['Cánh 2 ↔ Hồi phải','BẢN LỀ A','ok'],['Cánh ↔ Hồi trái','BẢN LỀ A','ok']],summary('hinge'),'two doors: one on each side'
    assert_healthy
  end
  # --- Hinges A / B / C by overlay ---------------------------------------------------
  def test_hinge_type_follows_the_overlay
    {overlay:'BẢN LỀ A',half:'BẢN LỀ B',inset:'BẢN LỀ C'}.each do |door,type|
      build(door:door);run_rules
      assert_equal [['Cánh ↔ Hồi trái',type,'ok']],summary('hinge'),door.to_s
    end
  end
  def test_hinge_cups_at_l_from_the_door_ends
    build;run_rules
    cups=feature(by('hinge').first,'Bản lề BẢN LỀ A').map { |f| f['center'][2].round(1) }.sort
    assert_equal 2,cups.length
    assert_in_delta 2+80,cups.first,0.6;assert_in_delta 718-80,cups.last,0.6
  end
  # --- Cam face ------------------------------------------------------------------------
  def test_cam_face_under_1700_is_underneath
    build;run_rules
    bottom=by('connector').find { |r| names(r)==['Tấm đáy','Hồi trái'] }
    cams=feature(bottom,'CAM mặt');refute_empty cams
    assert cams.all? { |f| f['normal'][2]>0 },'bottom board: cam drilled from underneath (feature normal points up into the board)'
  end
  # --- Cập nhật ------------------------------------------------------------------------
  def test_update_after_an_identical_redraw_keeps_every_relation
    build;run_rules;before=ids
    redraw(@frame,w:800,d:580,h:720,shelves:[360],door: :overlay);HPLink3.update(@model)
    assert_equal before,ids;assert_healthy
  end
  def test_update_after_resize_and_new_oneclick_ids_keeps_the_links
    build;run_rules;n=data.length
    redraw(@frame,w:900,d:600,h:760,shelves:[400],door: :overlay,fresh:true);HPLink3.update(@model)
    assert_equal n,data.length;assert_healthy
    assert_equal 6,by('connector').length;assert_equal 4,by('groove').length;assert_equal 1,by('hinge').length
  end
  def test_added_and_removed_shelf_on_update
    build;run_rules
    redraw(@frame,w:800,d:580,h:720,shelves:[240,480],door: :overlay);HPLink3.update(@model)
    assert_equal 4,by('connector').count { |r| names(r).first.start_with?('Đợt') },'new shelf joined'
    redraw(@frame,w:800,d:580,h:720,shelves:[],door: :overlay);HPLink3.update(@model)
    assert_equal 0,by('connector').count { |r| names(r).first.start_with?('Đợt') },'shelf gone, joints gone'
    assert_healthy
  end
  def test_deleted_relation_stays_deleted_after_update
    build;run_rules
    victim=by('connector').find { |r| names(r)==['Đợt 1','Hồi trái'] }
    HPLink3.delete_relation({'id'=>victim['id']});HPLink3.update(@model)
    refute by('connector').any? { |r| names(r)==['Đợt 1','Hồi trái'] }
    assert by('connector').any? { |r| names(r)==['Đợt 1','Hồi phải'] }
    assert_healthy
  end
  def test_running_the_rule_set_again_replaces_without_duplicates
    build;run_rules;n=data.length;run_rules
    assert_equal n,data.length;assert_healthy
  end
  # --- Manual links --------------------------------------------------------------------
  def test_manual_cam_between_two_boards
    build(door: :none)
    d12=config['templates'].find { |t| t['name']=='D12' }
    shelf=[@frame,board('Đợt 1')].map(&:persistent_id);side=[@frame,board('Hồi trái')].map(&:persistent_id)
    HPLink3.manual_execute({'template'=>d12,'catalog'=>config['templates'],'a_path'=>shelf,'b_path'=>side,'face_sign'=>1,'placement'=>{'mode'=>'row'}},false)
    r=data.find { |x| x['a']==shelf }
    assert_equal 'ok',r['status'];refute_empty feature(r,'CAM mặt')
  end
  def test_manual_banding_of_one_board
    build(door: :none)
    band=config['templates'].find { |t| t['name']=='21' };top=[@frame,board('Tấm nóc')].map(&:persistent_id)
    HPLink3.manual_execute({'template'=>band,'catalog'=>config['templates'],'a_path'=>top,'b_path'=>top,'glue_all_edges'=>true},false)
    faces=board('Tấm nóc').entities.grep(Sketchup::Face).select { |f| f.normal.to_a[2].abs<0.5 }
    assert faces.all? { |f| f.get_attribute(HPLink3::DICT,'band_relation') },'every edge banded'
  end
  # --- Đặt tên nhóm and tags -------------------------------------------------------------
  def test_group_names_number_in_order
    build;second=add_cabinet(1000);redraw(second,w:800,d:580,h:720,shelves:[360],door: :overlay)
    assert_equal 7,HPLink3.name_group(@model,[[@frame]],'Tủ A');assert_equal 7,HPLink3.name_group(@model,[[second]],'Tủ B')
    first=[];walk(@frame.entities) { |g| first << g.get_attribute(HPLink3::DICT,'part_id') if g.get_attribute(HPLink3::DICT,'part_id') }
    after=[];walk(second.entities) { |g| after << g.get_attribute(HPLink3::DICT,'part_id') if g.get_attribute(HPLink3::DICT,'part_id') }
    assert_equal (1..7).to_a,first.sort;assert_equal (8..14).to_a,after.sort
    names=[];walk(@frame.entities) { |g| names << g.name if g.get_attribute(HPLink3::DICT,'part_id') }
    assert_includes names,'[1]   Hồi trái'
  end
  def test_tags_once_per_board
    build;@model.selection.clear;@model.selection.add(@frame)
    HPLink3.label_command;count=->() { n=0;walk { |g| n+=1 if HPLink3.label_node?(g) };n }
    assert_equal 7,count.();HPLink3.label_command;assert_equal 7,count.(),'tagging again does not double the tags'
  end
end
