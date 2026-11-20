# encoding: UTF-8
# Cabinets built with HP Dựng Hình (TuCauThang plugin): no OneClick data, the kind of each
# board in TuCauThang_Tam/loai. Untitled.skp: the plinth took joints although its 80 mm edge
# is under "Chiều dài tối thiểu" 90, drawers were not grooved, the tag of drawer parts showed
# the band colour, and the two doors on the middle divider took one A and one B hinge.
require_relative 'helpers'
class DungHinhTest < Minitest::Test
  include Helpers
  W=1600;D=580;H=900
  def part(parent,kind,name,lo,hi,extra={})
    g=FakeBuild.box(parent,name,lo,hi,{'loai'=>kind,'uid'=>"#{kind}@#{lo.join(',')}",'vat_lieu'=>'AC021T'}.merge(extra),'TuCauThang_Tam');g
  end
  def cabinet(gap_shift: 6)
    @model=Sketchup::Model.new;@cab=@model.entities.add_group;@cab.name='Tủ vuông - TV1'
    @cab.set_attribute('TuCauThang_Tu','params','{}');e=@cab.entities
    part(e,'hoi_trai','[1]   Hồi trái',[0,0,0],[T,D,H]);part(e,'hoi_phai','[2]   Hồi phải',[W-T,0,0],[W,D,H])
    part(e,'noc','[3]   Tấm nóc',[T,0,H-T],[W-T,D,H]);part(e,'day','[4]   Tấm đáy',[T,0,80],[W-T,D,80+T])
    @plinth=part(e,'len_chan','[5]   Len chân',[T,20,0],[W-T,20+T,80])
    part(e,'vach','[6]   Thanh chia đứng',[W/2-T/2,0,80+T],[W/2+T/2,D-20,H-T])
    part(e,'hau','[7]   Hậu',[T-9,D-20,80+T-9],[W-T+9,D-12,H-T+9])
    # Two doors meeting on the divider, the gap 3 mm but off the divider's middle.
    mid=W/2+gap_shift
    # Four doors, two per compartment; the two middle ones meet on the divider.
    q=(mid-1.5)/2.0;r=(W-1.5+mid+1.5)/2.0
    @left=part(e,'canh','[8]   Cánh',[1.5,-T-2,82],[q-1.5,-2,H-2],'ban_le'=>'trai')
    part(e,'canh','[15]   Cánh',[q+1.5,-T-2,82],[mid-1.5,-2,H-2],'ban_le'=>'phai')
    part(e,'canh','[16]   Cánh',[mid+1.5,-T-2,82],[r-1.5,-2,H-2],'ban_le'=>'trai')
    @right=part(e,'canh','[9]   Cánh',[r+1.5,-T-2,82],[W-1.5,-2,H-2],'ban_le'=>'phai')
    # Drawer box (HP Dựng Hình packs it in its own group), in the right compartment, behind no door.
    box=e.add_group;box.name='Ngăn kéo 1';box.set_attribute('TuCauThang_Tam','pack_group','nk1');b=box.entities
    x0=W/2+T/2+13;x1=W-T-13;z0=80+T+20;z1=z0+150
    part(b,'nk_thanh_trai','[10]   Thành trái',[x0,30,z0],[x0+15,500,z1]);part(b,'nk_thanh_phai','[11]   Thành phải',[x1-15,30,z0],[x1,500,z1])
    part(b,'nk_truoc','[12]   Tấm trước',[x0+15,30,z0+10],[x1-15,45,z1]);part(b,'nk_sau','[13]   Tấm sau',[x0+15,485,z0+10],[x1-15,500,z1])
    @drawer_bottom=part(b,'nk_day','[14]   Đáy ngăn kéo',[x0+8,30,z0+12],[x1-8,500,z0+18])
    @cab
  end
  def test_roles_read_from_the_builder
    cabinet;panel=->(n) { HPLink3.read_panel([@cab,@cab.entities.find { |g| g.name==n }]) }
    assert_equal 'TOEBASE',HPLink3.oneclick_attribute(@plinth,'sheet_type')
    assert_equal 'door',HPLink3.oneclick_attribute(@left,'comp_type')
    assert_equal 'BOTTOM_DRAWER',HPLink3.oneclick_attribute(@drawer_bottom,'sheet_type')
    roles=HPLink3::Workflow.roles([panel.('[5]   Len chân'),panel.('[1]   Hồi trái')])
    assert_equal %w[plinth side],roles.values.map { |r| r['role'] }
  end
  def test_plinth_takes_no_joint_drawer_is_grooved
    cabinet;report=run_rules([@cab])
    joints=by('connector').map { |r| names(r) }
    refute joints.any? { |n| n.include?('[5]   Len chân') },"plinth: Len chân rules are off (#{joints.select { |n| n.include?('[5]   Len chân') }})"
    grooves=by('groove').map { |r| names(r) }
    assert grooves.include?(['[14]   Đáy ngăn kéo','[10]   Thành trái']),"drawer bottom grooved into its sides: #{grooves} #{report['skipped'].select { |s| s['key'].to_s.include?('ngan') }}"
    assert grooves.include?(['[7]   Hậu','[1]   Hồi trái']),'back grooved'
  end
  def test_doors_on_one_divider_both_take_b_when_the_gap_is_off_by_4
    cabinet(gap_shift: 4);run_rules([@cab])
    assert_equal ['BẢN LỀ B','BẢN LỀ B'],by('hinge').select { |r| names(r)[1]=='[6]   Thanh chia đứng' }.map { |r| r['template']['name'] }
  end
  def test_doors_on_one_divider_both_take_b
    cabinet;run_rules([@cab])
    types=by('hinge').to_h { |r| [names(r)[0]+'/'+r['a'].last.to_s,[names(r)[1],r['template']['name']]] }
    on_div=types.values.select { |s,_| s=='[6]   Thanh chia đứng' }
    assert_equal 2,on_div.length,"both doors on the divider: #{types}"
    assert_equal ['BẢN LỀ B','BẢN LỀ B'],on_div.map(&:last)
    # Cập nhật keeps them B.
    HPLink3.update(@model)
    assert_equal ['BẢN LỀ B','BẢN LỀ B'],by('hinge').select { |r| names(r)[1]=='[6]   Thanh chia đứng' }.map { |r| r['template']['name'] }
  end
  def test_tag_material_is_the_board_material_not_the_band_colour
    cabinet;run_rules([@cab])
    side=@cab.entities.grep(Sketchup::Group).find { |g| g.name=='Ngăn kéo 1' }.entities.find { |g| g.name=='[10]   Thành trái' }
    side.entities.grep(Sketchup::Face).each { |f| f.material=@model.materials.add('#70FFFF') }
    panel=HPLink3.read_panel([@cab,side.parent.parent.instances.first,side]) rescue HPLink3.read_panel([@cab,@cab.entities.find { |g| g.name=='Ngăn kéo 1' },side])
    assert_equal 'AC021T',HPLink3.board_material(panel)
  end
end
