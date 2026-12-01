# encoding: UTF-8
# Tìm theo ID: slow on big projects (every board, every contour edge walked on each search)
# and it matched OneClick's own numbers in part names of other cabinets, selecting whole
# cabinets. It now looks up the ID HP LINK gave the board (Đặt tên nhóm, the ID on the tag)
# and selects that board itself.
require_relative 'helpers'
class FindTest < Minitest::Test
  include Helpers
  def board(parent,name,lo,hi,id: nil,contours: 0)
    g=FakeBuild.box(parent,name,lo,hi);g.set_attribute(HPLink3::DICT,'part_id',id) if id
    contours.times do
      c=g.entities.add_group;c.set_attribute(HPLink3::DICT,'generated',true)
      pts=(0...96).map { |k| a=k*Math::PI/48;[1+0.2*Math.cos(a),1+0.2*Math.sin(a),0] };pts.each_cons(2) { |p,q| c.entities.add_line(p,q) }
    end
    g
  end
  def model_with_two_cabinets(contours: 0,extra: 0)
    @model=Sketchup::Model.new
    @named=@model.entities.add_group;@named.name='Tủ A';sub=@named.entities.add_group;sub.name='Ngăn kéo'
    @mine=board(sub.entities,'[45]   Tấm trước',[0,0,0],[400,18,150],id: 45,contours: contours)
    board(@named.entities,'[46]   Hồi trái',[0,0,0],[18,580,720],id: 46,contours: contours)
    @oneclick=@model.entities.add_group;@oneclick.name='Tủ B (OneClick)'
    @other=board(@oneclick.entities,'[45]Tấm nóc',[1000,0,700],[1800,580,718],contours: contours)
    board(@oneclick.entities,'[47]Tấm đáy',[1000,0,0],[1800,580,18],contours: contours)
    extra.times { |i| c=@model.entities.add_group;c.name="Tủ #{i}";20.times { |k| board(c.entities,"[#{1000+i*20+k}]Tấm",[0,0,0],[300,18,300],contours: contours) } }
  end
  def test_finds_the_id_given_to_the_board_and_selects_that_board
    model_with_two_cabinets
    r=HPLink3.find_parts(@model,{'text'=>'45'})
    assert_equal 1,r['count'];assert_equal ['[45]   Tấm trước'],r['names']
    assert_equal [@mine],@model.selection.to_a,'the board itself is selected, not its cabinet'
    assert_equal [@named,@named.entities.find { |e| e.name=='Ngăn kéo' }],@model.active_path,'its group is opened'
    assert @oneclick.hidden?,'the other cabinet is hidden'
    refute @mine.hidden?
    assert_equal 'Tủ A',r['items'].first['group'].sub('Ngăn kéo','Tủ A')
    # Show everything again: exactly what was hidden.
    HPLink3.restore_found(@model)
    refute @oneclick.hidden?
    refute @model.entities.any?(&:hidden?)
  end
  def test_oneclick_number_used_when_no_board_has_that_hp_id
    model_with_two_cabinets
    r=HPLink3.find_parts(@model,{'text'=>'47'})
    assert_equal ['[47]Tấm đáy'],r['names'],'no HP LINK ID 47: the number in the name'
    r=HPLink3.find_parts(@model,{'text'=>'45, 46'})
    assert_equal ['[45]   Tấm trước','[46]   Hồi trái'].sort,r['names'].sort
    assert_equal [@named],@model.active_path,'two boards: their shared group is opened'
    assert_equal 2,@model.selection.to_a.length
  end
  def test_picking_one_result_selects_it
    model_with_two_cabinets
    r=HPLink3.find_parts(@model,{'text'=>'45, 46'})
    i=r['items'].find { |it| it['name']=='[45]   Tấm trước' }['i']
    HPLink3.pick_found(@model,i)
    assert_equal [@mine],@model.selection.to_a
  end
  def test_name_search_still_finds_cabinets_and_parts
    model_with_two_cabinets
    r=HPLink3.find_parts(@model,{'text'=>'tam nóc','by_id'=>false,'by_name'=>true})
    assert_equal ['[45]Tấm nóc'],r['names']
  end
  def test_restore_after_the_model_was_reopened
    model_with_two_cabinets
    HPLink3.find_parts(@model,{'text'=>'45'})
    HPLink3.instance_variable_set(:@find_hidden,nil) # as after reopening the file
    assert_operator HPLink3.restore_found(@model),:>,0
    refute @oneclick.hidden?
  end
  def test_fast_on_a_big_project
    model_with_two_cabinets(contours: 12,extra: 40)
    t=Process.clock_gettime(Process::CLOCK_MONOTONIC)
    HPLink3.find_parts(@model,{'text'=>'45'});first=Process.clock_gettime(Process::CLOCK_MONOTONIC)-t
    t=Process.clock_gettime(Process::CLOCK_MONOTONIC)
    5.times { |k| HPLink3.find_parts(@model,{'text'=>(1000+k*7).to_s}) };next5=Process.clock_gettime(Process::CLOCK_MONOTONIC)-t
    puts format("\n  Tìm lần đầu %.0f ms, 5 lần sau %.0f ms (804 tấm, ~916.000 nét lỗ khoan)",first*1000,next5*1000)
    assert_operator next5,:<,first*5,'later searches reuse the index'
  end
end
