# encoding: UTF-8
require 'minitest/autorun'
require 'tmpdir'
require_relative 'fake_sketchup'
ENV['APPDATA']=Dir.mktmpdir('hp_link_cfg')
require_relative '../hp_link3/main'
module Helpers
  T=17.5
  def config;@config||=JSON.parse(File.read(File.join(__dir__,'../hp_link3/ui/catalog.json')));end
  def set_id;config['rule_sets'].first['id'];end
  def data;HPLink3.records(@model);end
  def by(op);data.select { |r| r['operation']==op };end
  def names(r);%w[a b].map { |o| (HPLink3.resolve(@model,r[o]).last.name rescue '?') };end
  def run_rules(roots,cfg=config)
    @model.selection.clear;roots.each { |r| @model.selection.add(r) }
    HPLink3.auto_execute({'config'=>cfg,'rule_set_id'=>set_id,'product'=>'wardrobe','options'=>{}},false)
  end
  def setup;HPLink3.define_singleton_method(:result) { |t| (@results ||= []) << t;t };end
end
# Cabinet as OneClick draws it: frame group, boards with sheet_type / sheet_id, doors and
# back in their own sub-frames. Front at y=0, depth towards +y; mm.
module CabinetHelpers
  include Helpers
  def build(w: 800,d: 580,h: 720,shelves: [360],door: :overlay,dividers: [])
    @model=Sketchup::Model.new;@frame=add_cabinet
    redraw(@frame,w:w,d:d,h:h,shelves:shelves,door:door,dividers:dividers);@frame
  end
  def add_cabinet(x=0)
    f=@model.entities.add_group;f.name='Tủ';f.set_attribute('fuji_dict','comp_type','FujiFrame')
    f.transformation=Geom::Transformation.translation([x/25.4,0,0]);f
  end
  def redraw(frame,w:,d:,h:,shelves:,door:,dividers: [],fresh: false)
    @gen=(@gen||0)+1;tag=fresh ? "-#{@gen}" : ''
    frame.entities.to_a.each(&:erase!);e=frame.entities
    b=->(name,lo,hi,type,id,parent=e) { FakeBuild.box(parent,name,lo,hi,'sheet_type'=>type,'sheet_id'=>id+tag) }
    b.('Hồi trái',[0,0,0],[T,d,h],'ENDL','L');b.('Hồi phải',[w-T,0,0],[w,d,h],'ENDR','R')
    b.('Tấm nóc',[T,0,h-T],[w-T,d,h],'TOP','TOP');b.('Tấm đáy',[T,0,0],[w-T,d,T],'BOTTOM','BOT')
    dividers.each_with_index { |x,i| b.("Chia #{i+1}",[x-T/2,0,T],[x+T/2,d-27,h-T],'VER_DIV',"V#{i+1}") }
    cells=([T]+dividers.flat_map { |x| [x-T/2,x+T/2] }+[w-T]).each_slice(2).to_a
    shelves.each_with_index { |z,i| cells.each_with_index { |(x0,x1),k| b.("Đợt #{i+1}#{k>0 ? "-#{k}" : ''}",[x0,0,z],[x1,d-27,z+T],'HOZ_DIV',"S#{i+1}-#{k}") } }
    back=e.add_group;back.set_attribute('fuji_dict','comp_type','FujiSubFrame')
    b.('Hậu',[T-9,d-27,T-9],[w-T+9,d-17,h-T+9],'smart_back','BACK',back.entities).set_attribute('fuji_dict','comp_type','back')
    doors=e.add_group;doors.set_attribute('fuji_dict','comp_type','FujiSubFrame')
    spans=case door
          when :overlay then [[1.5,w-1.5]]
          when :half then [[T/2+1,w-T/2-1]]
          when :inset then [[T+2,w-T-2]]
          when :none then []
          else door
          end
    y=door==:inset ? [0,T] : [-T-2,-2]
    spans.each_with_index do |(x0,x1),i|
      b.("Cánh#{i>0 ? " #{i+1}" : ''}",[x0,y[0],2],[x1,y[1],h-2],'smart_door',"DOOR#{i}",doors.entities).set_attribute('fuji_dict','comp_type','door')
    end
    frame
  end
  def run_rules(roots=[@frame],cfg=config);super(roots,cfg);end
  def board(name,root=@frame);found=nil;walk(root.entities) { |g| found ||= g if g.name==name };found;end
  def walk(ents=@model.entities,&b);ents.each { |e| next unless e.is_a?(Sketchup::Group);yield e;walk(e.entities,&b) };end
  def summary(op);by(op).map { |r| [names(r).join(' ↔ '),r['template']['name'],r['status']] }.sort;end
end
