# encoding: UTF-8
# Minimal SketchUp API for running HP LINK outside SketchUp (rebuilt for 3.34).
# Lengths are inches, as in SketchUp; FakeBuild takes millimetres.
require 'json'
$LOADED_FEATURES << 'sketchup.rb' << 'extensions.rb'
def file_loaded?(_);false;end
def file_loaded(_);end
class SketchupExtension
  attr_accessor :creator,:version,:description,:name
  def initialize(name,path);@name=name;@path=path;end
end
# Anything UI-only answers nil and accepts any call.
class FakeAny
  def initialize(*);end
  def method_missing(*);self;end
  def respond_to_missing?(*);true;end
  def to_s;'';end
end
module Geom
  class Point3d
    attr_reader :x,:y,:z
    def initialize(*a);a=a.first if a.length==1;@x,@y,@z=a.to_a.map(&:to_f);end
    def to_a;[x,y,z];end
    def transform(t);t.point(self);end
    def distance(o);Math.sqrt(to_a.zip(o.to_a).sum { |p,q| (p-q)**2 });end
    def -(o);Vector3d.new(to_a.zip(o.to_a).map { |p,q| p-q });end
    def +(v);Point3d.new(to_a.zip(v.to_a).map(&:sum));end
    def ==(o);o.respond_to?(:to_a) && to_a.zip(o.to_a).all? { |p,q| (p-q).abs<1.0e-9 };end
    def [](i);to_a[i];end
    def clone;self.class.new(to_a);end
  end
  class Vector3d < Point3d
    def transform(t);t.vector(self);end
    def dot(o);to_a.zip(o.to_a).sum { |p,q| p*q };end
    def cross(o);a=to_a;b=o.to_a;Vector3d.new([a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]);end
    def length;Math.sqrt(dot(self));end
    def normalize;l=length;Vector3d.new(to_a.map { |c| c/l });end
    def reverse;Vector3d.new(to_a.map(&:-@));end
    def valid?;length>0;end
    def parallel?(o);cross(o).length<1.0e-9;end
  end
  class Transformation
    attr_reader :m
    def initialize(m=nil)
      @m=case m
         when nil then Array.new(4) { |i| Array.new(4) { |j| i==j ? 1.0 : 0.0 } }
         when Array then m.length==16 ? (0..3).map { |r| (0..3).map { |c| m[c*4+r].to_f } } : m
         when Point3d then t=Transformation.new;t.m[0][3],t.m[1][3],t.m[2][3]=m.to_a;t.m
         else m
         end
    end
    def self.translation(v);t=new;t.m[0][3],t.m[1][3],t.m[2][3]=v.to_a.map(&:to_f);t;end
    def self.axes(o,x,y,z)
      t=new;[x,y,z].each_with_index { |a,c| a.to_a.each_with_index { |v,r| t.m[r][c]=v.to_f } };t.m[0][3],t.m[1][3],t.m[2][3]=o.to_a;t
    end
    def self.rotation(point,axis,angle)
      x,y,z=Geom::Vector3d.new(axis.to_a).normalize.to_a;c=Math.cos(angle);s=Math.sin(angle);t=1-c
      r=[[t*x*x+c,t*x*y-s*z,t*x*z+s*y],[t*x*y+s*z,t*y*y+c,t*y*z-s*x],[t*x*z-s*y,t*y*z+s*x,t*z*z+c]]
      tr=new;3.times { |i| 3.times { |j| tr.m[i][j]=r[i][j] } }
      o=point.to_a;moved=(0..2).map { |i| o[i]-(0..2).sum { |k| r[i][k]*o[k] } };tr.m[0][3],tr.m[1][3],tr.m[2][3]=moved;tr
    end
    def self.scaling(*a);t=new;s=a.length==1 ? [a[0]]*3 : a.last(3);3.times { |i| t.m[i][i]=s[i].to_f };t;end
    def *(o)
      return point(o) if o.is_a?(Point3d) && !o.is_a?(Vector3d)
      return vector(o) if o.is_a?(Vector3d)
      Transformation.new(Array.new(4) { |i| Array.new(4) { |j| (0..3).sum { |k| m[i][k]*o.m[k][j] } } })
    end
    def to_a;(0..3).flat_map { |c| (0..3).map { |r| m[r][c] } };end
    def origin;Point3d.new(m[0][3],m[1][3],m[2][3]);end
    def xaxis;Vector3d.new(m[0][0],m[1][0],m[2][0]);end
    def yaxis;Vector3d.new(m[0][1],m[1][1],m[2][1]);end
    def zaxis;Vector3d.new(m[0][2],m[1][2],m[2][2]);end
    def identity?;self.m==Transformation.new.m;end
    def point(p);a=p.to_a+[1];Point3d.new((0..2).map { |i| (0..3).sum { |k| m[i][k]*a[k] } });end
    def vector(v);a=v.to_a+[0];Vector3d.new((0..2).map { |i| (0..3).sum { |k| m[i][k]*a[k] } });end
    def inverse
      a=m.map(&:dup);inv=Array.new(4) { |i| Array.new(4) { |j| i==j ? 1.0 : 0.0 } }
      4.times do |c|
        p=(c..3).max_by { |r| a[r][c].abs };a[c],a[p]=a[p],a[c];inv[c],inv[p]=inv[p],inv[c]
        d=a[c][c];4.times { |j| a[c][j]/=d;inv[c][j]/=d }
        4.times do |r|
          next if r==c
          f=a[r][c];4.times { |j| a[r][j]-=f*a[c][j];inv[r][j]-=f*inv[c][j] }
        end
      end
      Transformation.new(inv)
    end
  end
  class BoundingBox
    def initialize;@min=nil;@max=nil;end
    def add(*ps)
      ps.flatten.each do |p|
        p=p.respond_to?(:position) ? p.position.to_a : p.to_a
        @min=@min ? @min.zip(p).map(&:min) : p.dup;@max=@max ? @max.zip(p).map(&:max) : p.dup
      end
      self
    end
    def empty?;@min.nil?;end
    def valid?;!empty?;end
    def min;Point3d.new(@min || [0,0,0]);end
    def max;Point3d.new(@max || [0,0,0]);end
    def width;empty? ? 0.0 : @max[0]-@min[0];end
    def height;empty? ? 0.0 : @max[1]-@min[1];end
    def depth;empty? ? 0.0 : @max[2]-@min[2];end
    def center;Point3d.new(@min.zip(@max).map { |a,b| (a+b)/2 });end
    def diagonal;Math.sqrt(width**2+height**2+depth**2);end
    def corner(i);Point3d.new([(i&1)==1 ? @max[0] : @min[0],(i&2)==2 ? @max[1] : @min[1],(i&4)==4 ? @max[2] : @min[2]]);end
    def contains?(p);a=p.to_a;(0..2).all? { |i| a[i]>=@min[i]-1.0e-9 && a[i]<=@max[i]+1.0e-9 };end
  end
  def self.intersect_line_plane(*);nil;end
end
module Sketchup
  @pid=0
  def self.next_pid;@pid+=1;end
  def self.active_model;@model ||= Model.new;end
  def self.active_model=(m);@model=m;end
  def self.status_text=(_);end
  def self.version;'26.0.0';end
  def self.platform;:platform_win;end
  def self.temp_dir;Dir.tmpdir;end
  def self.register_extension(*);true;end
  def self.add_observer(*);true;end
  def self.read_default(*a);a[2];end
  def self.write_default(*);true;end
  def self.find_support_file(*);nil;end
  def self.collect_points(ents,tr=Geom::Transformation.new)
    ents.flat_map do |e|
      case e
      when Face then e.vertices.map { |v| v.position.transform(tr) }
      when Edge then e.vertices.map { |v| v.position.transform(tr) }
      when Group then collect_points(e.entities,tr*e.transformation)
      else []
      end
    end
  end
  class ModelObserver;end;class EntitiesObserver;end;class AppObserver;end;class SelectionObserver;end;class EntityObserver;end;class DefinitionObserver;end
  class Color;attr_reader :rgb;def initialize(*a);@rgb=a;end;def to_a;@rgb;end;end
  class AttributeDictionary < Hash;attr_reader :name;def initialize(n);super();@name=n;end;end
  class AttributeDictionaries
    include Enumerable
    def initialize(h);@h=h;end
    def each(&b);@h.values.each(&b);end
    def [](n);@h[n];end
    def delete(n);@h.delete(n.respond_to?(:name) ? n.name : n);end
  end
  module Attrs
    def dicts;@dicts ||= {};end
    def get_attribute(d,k,default=nil);v=dicts[d.to_s]&.[](k.to_s);v.nil? ? default : v;end
    def set_attribute(d,k,v);(dicts[d.to_s] ||= AttributeDictionary.new(d.to_s))[k.to_s]=v;end
    def delete_attribute(d,k=nil);k.nil? ? dicts.delete(d.to_s) : dicts[d.to_s]&.delete(k.to_s);end
    def attribute_dictionaries;dicts.empty? ? nil : AttributeDictionaries.new(dicts);end
    def attribute_dictionary(n,create=false);dicts[n] || (create ? (dicts[n]=AttributeDictionary.new(n)) : nil);end
    def copy_attrs_from(o);o.dicts.each { |k,v| d=AttributeDictionary.new(k);v.each { |a,b| d[a]=b };dicts[k]=d };end
  end
  class Entity
    include Attrs
    def persistent_id;@pid ||= Sketchup.next_pid;end
    def entityID;persistent_id;end
    def valid?;!@deleted;end
    def deleted?;!!@deleted;end
    def add_observer(*);true;end
    def remove_observer(*);true;end
  end
  class Layer < Entity
    attr_accessor :name,:color,:visible,:folder
    def initialize(n);@name=n;@visible=true;end
    def visible?;@visible;end
    def display_name;@name;end
  end
  class Material < Entity
    attr_accessor :name,:color,:alpha,:texture
    def initialize(n);@name=n;end
    def display_name;@name;end
  end
  class Vertex;attr_reader :position;def initialize(p);@position=p;end;end
  class Drawingelement < Entity
    attr_accessor :material,:layer,:hidden,:casts_shadows,:receives_shadows
    def hidden?;!!@hidden;end
    def visible?;!hidden?;end
    def erase!;@deleted=true;@collection&.remove(self);true;end
    def parent;@collection&.parent;end
    def model;Sketchup.active_model;end
    attr_writer :collection
  end
  class Edge < Drawingelement
    attr_accessor :soft,:smooth
    def initialize(a,b,c=nil);@start=Geom::Point3d.new(a.to_a);@end=Geom::Point3d.new(b.to_a);@collection=c;@layer=Sketchup.active_model.layers['Layer0'];end
    def vertices;[Vertex.new(@start),Vertex.new(@end)];end
    def start;Vertex.new(@start);end
    def end;Vertex.new(@end);end
    def length;@start.distance(@end);end
    def faces;[];end
    def soft?;!!@soft;end
    def smooth?;!!@smooth;end
    def line;[@start,@end-@start];end
  end
  class Loop;attr_reader :vertices;def initialize(v);@vertices=v;end;def edges;[];end;def outer?;true;end;end
  class ConstructionPoint < Drawingelement;attr_reader :position;def initialize(p);@position=p;end;end
  class ConstructionLine < Drawingelement;def initialize(*);end;end
  class Text < Drawingelement;attr_accessor :text,:point,:display_leader,:vector;def initialize(text=nil,point=nil,*);@text=text;@point=point;end;end
  class Face < Drawingelement
    PointUnknown=0;PointInside=1;PointOnVertex=2;PointOnEdge=4;PointOutside=16;PointNotOnPlane=32
    attr_accessor :back_material
    attr_reader :normal
    def initialize(points,collection);@points=points.map { |p| Geom::Point3d.new(p.to_a) };@collection=collection;@layer=Sketchup.active_model.layers['Layer0'];set_normal;end
    def newell;n=[0,0,0];@points.each_with_index { |p,i| q=@points[(i+1)%@points.length];n[0]+=(p.y-q.y)*(p.z+q.z);n[1]+=(p.z-q.z)*(p.x+q.x);n[2]+=(p.x-q.x)*(p.y+q.y) };n;end
    def set_normal;@normal=Geom::Vector3d.new(newell).normalize;end
    def vertices;@points.map { |p| Vertex.new(p) };end
    def outer_loop;Loop.new(vertices);end
    def loops;[outer_loop];end
    def edges;@points.each_index.map { |i| Edge.new(@points[i],@points[(i+1)%@points.length],@collection) };end
    def reverse!;@points.reverse!;set_normal;self;end
    def area;Math.sqrt(newell.sum { |c| c*c })/2.0;end
    def plane;n=@normal.to_a;n+[-n.zip(@points[0].to_a).sum { |a,b| a*b }];end
    def bounds;Geom::BoundingBox.new.add(@points);end
    def classify_point(p)
      d=(p-@points[0]).dot(@normal);return PointNotOnPlane if d.abs>1.0e-3
      drop=@normal.to_a.each_with_index.max_by { |v,_| v.abs }.last;keep=[0,1,2]-[drop]
      pts=@points.map { |q| q.to_a.values_at(*keep) };x,y=p.to_a.values_at(*keep)
      return PointOnVertex if pts.any? { |a,b| (a-x).abs<1.0e-3 && (b-y).abs<1.0e-3 }
      pts.each_index do |i|
        a=pts[i];b=pts[(i+1)%pts.length];len=Math.hypot(b[0]-a[0],b[1]-a[1]);next if len<1.0e-9
        cross=((b[0]-a[0])*(y-a[1])-(b[1]-a[1])*(x-a[0]))/len
        t=((x-a[0])*(b[0]-a[0])+(y-a[1])*(b[1]-a[1]))/len**2
        return PointOnEdge if cross.abs<1.0e-3 && t>=-1.0e-6 && t<=1+1.0e-6
      end
      inside=false;j=pts.length-1
      pts.each_index { |i| xi,yi=pts[i];xj,yj=pts[j];inside=!inside if (yi>y)!=(yj>y) && x<(xj-xi)*(y-yi)/(yj-yi)+xi;j=i }
      inside ? PointInside : PointOutside
    end
    def pushpull(d,*)
      off=@normal.to_a.map { |c| -c*d };top=@points.map { |p| Geom::Point3d.new(p.to_a.zip(off).map(&:sum)) }
      @collection.add_face(top.reverse.map(&:to_a))
      @points.each_index { |i| j=(i+1)%@points.length;@collection.add_face([@points[j],@points[i],top[i],top[j]].map(&:to_a)) }
      reverse! if d>0
      nil
    end
  end
  class Entities
    include Enumerable
    attr_reader :parent
    def initialize(parent);@parent=parent;@items=[];end
    def each(&b);@items.dup.each(&b);end
    def to_a;@items.dup;end
    def length;@items.length;end
    alias size length
    def count(*a,&b);a.empty? && !b ? @items.length : super;end
    def [](i);@items[i];end
    def <<(e);e.collection=self if e.respond_to?(:collection=);@items << e;e;end
    def remove(e);@items.delete(e);end
    def add_group(*ents)
      g=Group.new(self);@items << g
      ents.flatten.each { |e| @items.delete(e);g.entities << e }
      g
    end
    def add_instance(definition,tr);g=ComponentInstance.new(self,definition);g.transformation=tr.is_a?(Geom::Transformation) ? tr : Geom::Transformation.new(tr);@items << g;g;end
    def add_face(*pts)
      pts=pts.flatten(1) if pts.length==1 && pts[0].is_a?(Array) && pts[0][0].respond_to?(:to_a) && !pts[0][0].is_a?(Numeric)
      pts=pts.map { |p| p.respond_to?(:position) ? p.position : p }
      return nil if pts.length<3
      f=Face.new(pts,self);return nil if f.newell.all? { |c| c.abs<1.0e-12 }
      @items << f;f
    end
    def add_line(a,b);e=Edge.new(a,b,self);@items << e;e;end
    def add_edges(*pts);pts=pts.flatten(1) if pts.length==1;pts.each_cons(2).map { |a,b| add_line(a,b) };end
    def add_curve(*pts);add_edges(*pts);end
    # As SketchUp: the edges of a polygon of n segments around center, normal to `normal`.
    def add_circle(center,normal,radius,n=24)
      c=Geom::Point3d.new(center.to_a);z=Geom::Vector3d.new(normal.to_a).normalize
      u=(z.to_a[0].abs<0.9 ? Geom::Vector3d.new(1,0,0) : Geom::Vector3d.new(0,1,0)).cross(z).normalize;v=z.cross(u)
      pts=(0..n).map { |k| a=2*Math::PI*k/n;Geom::Point3d.new((0..2).map { |i| c.to_a[i]+radius*(Math.cos(a)*u.to_a[i]+Math.sin(a)*v.to_a[i]) }) }
      pts.each_cons(2).map { |p,q| add_line(p,q) }
    end
    def add_cpoint(p);c=ConstructionPoint.new(p);c.collection=self;@items << c;c;end
    def add_cline(*);c=ConstructionLine.new;c.collection=self;@items << c;c;end
    def add_text(t,p,v=nil);x=Text.new(t,p,v);x.collection=self;@items << x;x;end
    def add_3d_text(*);true;end
    def add_dimension_linear(*);t=Text.new;t.collection=self;@items << t;t;end
    def erase_entities(*ents);ents.flatten.each { |e| e.erase! if e.respond_to?(:erase!) };end
    def transform_entities(*);true;end
    def add_observer(*);true;end
    def remove_observer(*);true;end
    def model;Sketchup.active_model;end
    def active_section_plane;nil;end
    def build;yield self;end
  end
  class ComponentDefinition < Entity
    attr_accessor :description
    attr_reader :name
    def name=(n);@name=n.to_s;end
    attr_reader :entities,:instances
    def initialize(name);@name=name;@entities=Entities.new(self);@instances=[];end
    def bounds;box=Geom::BoundingBox.new;Sketchup.collect_points(@entities).each { |p| box.add(p) };box;end
    def group?;@name.start_with?('Group#');end
    def image?;false;end
    def count_instances;@instances.length;end
    def behavior;FakeAny.new;end
    def model;Sketchup.active_model;end
  end
  class Group < Drawingelement
    attr_accessor :name,:transformation,:locked
    attr_reader :definition
    def definition=(d);@definition.instances.delete(self);@definition=d;d.instances << self unless d.instances.include?(self);end
    def initialize(collection,definition=nil)
      @collection=collection;@definition=definition || ComponentDefinition.new("Group##{Sketchup.next_pid}")
      @definition.instances << self;@transformation=Geom::Transformation.new;@name='';@layer=Sketchup.active_model.layers['Layer0']
    end
    def entities;@definition.entities;end
    def locked?;!!@locked;end
    def manifold?;false;end
    def bounds;box=Geom::BoundingBox.new;Sketchup.collect_points(entities,@transformation).each { |p| box.add(p) };box;end
    def erase!;@definition.instances.delete(self);super;end
    def transform!(t);@transformation=t*@transformation;true;end
    def move!(t);@transformation=t.is_a?(Geom::Transformation) ? t : Geom::Transformation.new(t);true;end
    def explode;[];end
    def copy;g=Group.new(@collection,@definition);g.copy_attrs_from(self);g.name=name;g.transformation=transformation;@collection << g;g;end
    def make_unique
      return self if @definition.instances.length<=1
      fresh=ComponentDefinition.new(@definition.name+'#u');fresh.copy_attrs_from(@definition)
      @definition.entities.each do |e|
        if e.is_a?(Group)
          g=Group.new(fresh.entities,e.definition);g.copy_attrs_from(e);g.name=e.name;g.transformation=e.transformation;g.layer=e.layer;g.material=e.material;g.hidden=e.hidden?
          fresh.entities << g
        else
          Sketchup.copy_entity(e,fresh.entities)
        end
      end
      @definition.instances.delete(self);@definition=fresh;fresh.instances << self;self
    end
  end
  class ComponentInstance < Group
    def initialize(collection,definition);super(collection,definition);end
  end
  def self.copy_entity(e,into)
    case e
    when Face then f=into.add_face(e.vertices.map { |v| v.position.to_a });f.copy_attrs_from(e);f.material=e.material;f.layer=e.layer;f
    when Edge then l=into.add_line(e.start.position,e.end.position);l.copy_attrs_from(e);l.layer=e.layer;l
    when Group
      g=into.add_group;g.copy_attrs_from(e);g.name=e.name;g.transformation=e.transformation;g.layer=e.layer;g.material=e.material
      e.entities.each { |c| copy_entity(c,g.entities) };g
    end
  end
  class Selection
    include Enumerable
    def initialize;@items=[];end
    def each(&b);@items.dup.each(&b);end
    def add(*e);@items.concat(e.flatten);end
    def clear;@items.clear;end
    def remove(*e);e.flatten.each { |x| @items.delete(x) };end
    def toggle(*e);add(*e);end
    def length;@items.length;end
    alias size length
    def empty?;@items.empty?;end
    def first;@items.first;end
    def to_a;@items.dup;end
    def add_observer(*);true;end
    def remove_observer(*);true;end
    def contains?(e);@items.include?(e);end
    alias include? contains?
  end
  class Collection
    include Enumerable
    def initialize(klass);@klass=klass;@items={};end
    def [](n)
      return @items.values[n] if n.is_a?(Integer)
      @items[n.to_s]=@klass.new(n.to_s) if n.to_s=='Layer0' && !@items[n.to_s]
      @items[n.to_s]
    end
    def add(n);@items[n.to_s] ||= @klass.new(n.to_s);end
    def each(&b);@items.values.each(&b);end
    def length;@items.length;end
    def remove(n);@items.delete(n.respond_to?(:name) ? n.name : n);end
    def purge_unused;true;end
    def add_folder(n);FakeAny.new;end
    def folders;[];end
    def unique_name(n);n;end
    def add_observer(*);true;end
  end
  class Definitions < Collection
    def initialize;super(ComponentDefinition);end
    # As SketchUp: a name already used gets "#1", "#2" …
    def add(n)
      name=n.to_s;k=0;name="#{n}##{k+=1}" while @items.key?(name)
      d=ComponentDefinition.new(name);@items[name]=d;d
    end
    def load(*);nil;end
  end
  class Model
    include Attrs
    attr_accessor :active_path,:title,:path
    attr_reader :entities,:selection,:layers,:materials,:definitions
    def initialize
      Sketchup.active_model=self
      @layers=Collection.new(Layer);@layers.add('Layer0')
      @materials=Collection.new(Material);@definitions=Definitions.new
      @entities=Entities.new(self);@selection=Selection.new;@title='Test';@path='';@ops=[]
    end
    def active_entities;(active_path && active_path.last) ? active_path.last.entities : @entities;end
    def start_operation(*);@ops << true;true;end
    def commit_operation;@ops.pop;true;end
    def abort_operation;@ops.pop;true;end
    def add_observer(*);true;end
    def remove_observer(*);true;end
    def bounds;box=Geom::BoundingBox.new;Sketchup.collect_points(@entities).each { |p| box.add(p) };box;end
    def active_view;FakeAny.new;end
    def options;Hash.new { |h,k| h[k]={} };end
    def rendering_options;{};end
    def shadow_info;{};end
    def styles;FakeAny.new;end
    def pages;[];end
    def tools;FakeAny.new;end
    def guid;'fake-model';end
    def valid?;true;end
    def model;self;end
    def find_entity_by_persistent_id(*ids)
      want=ids.flatten;found={}
      walk=lambda { |ents| ents.each { |e| found[e.persistent_id]=e if want.include?(e.persistent_id);walk.(e.entities) if e.is_a?(Group) } }
      walk.(@entities);r=want.map { |i| found[i] };ids.length==1 && !ids[0].is_a?(Array) ? r.first : r
    end
    def raytest(*);nil;end
    def save(*);true;end
    def number_faces;0;end
  end
  class InputPoint < FakeAny;def valid?;false;end;end
  class Tools;end
  module Licensing;end
end
module UI
  class HtmlDialog < FakeAny
    STYLE_DIALOG=0;STYLE_WINDOW=1;STYLE_UTILITY=2
    def visible?;false;end
  end
  class Toolbar < FakeAny;def each;[].each;end;def restore;end;end
  class Command < FakeAny;def initialize(*,&b);@b=b;end;end
  def self.menu(*);FakeAny.new;end
  def self.add_context_menu_handler(*);true;end
  def self.start_timer(*);0;end
  def self.stop_timer(*);true;end
  def self.messagebox(*);6;end
  def self.savepanel(*);nil;end
  def self.openpanel(*);nil;end
  def self.inputbox(*);false;end
  def self.beep;end
  def self.refresh_toolbars;end
  def self.scale_factor(*);1.0;end
  def self.set_cursor(*);true;end
  def self.create_cursor(*);0;end
end
MB_YESNO=4;IDYES=6;IDNO=7;MB_OK=0;MF_GRAYED=1;MF_ENABLED=0;MF_CHECKED=8;MF_UNCHECKED=0
CONSTRAIN_MODIFIER_KEY=16;COPY_MODIFIER_KEY=17;ALT_MODIFIER_KEY=18
VK_SHIFT=16;VK_CONTROL=17;VK_UP=38;VK_DOWN=40;VK_LEFT=37;VK_RIGHT=39;VK_DELETE=46
# Boards in mm. box: axis aligned; prism: outline [[x,y]...] extruded along z (local).
module FakeBuild
  module_function
  def mm(v);v/25.4;end
  def box(parent,name,lo,hi,fuji={},dict='fuji_dict')
    g=parent.add_group;g.name=name;fuji.each { |k,v| g.set_attribute(dict,k,v) }
    x0,y0,z0=lo.map { |v| mm(v) };x1,y1,z1=hi.map { |v| mm(v) }
    e=g.entities
    e.add_face([[x0,y0,z0],[x0,y1,z0],[x1,y1,z0],[x1,y0,z0]])
    e.add_face([[x0,y0,z1],[x1,y0,z1],[x1,y1,z1],[x0,y1,z1]])
    e.add_face([[x0,y0,z0],[x1,y0,z0],[x1,y0,z1],[x0,y0,z1]])
    e.add_face([[x0,y1,z0],[x0,y1,z1],[x1,y1,z1],[x1,y1,z0]])
    e.add_face([[x0,y0,z0],[x0,y0,z1],[x0,y1,z1],[x0,y1,z0]])
    e.add_face([[x1,y0,z0],[x1,y1,z0],[x1,y1,z1],[x1,y0,z1]])
    g
  end
  def prism(parent,name,outline,z0,z1,fuji={})
    g=parent.add_group;g.name=name;fuji.each { |k,v| g.set_attribute('fuji_dict',k,v) }
    pts=outline.map { |x,y| [mm(x),mm(y)] };a=mm(z0);b=mm(z1);e=g.entities
    e.add_face(pts.reverse.map { |x,y| [x,y,a] });e.add_face(pts.map { |x,y| [x,y,b] })
    pts.each_index { |i| p=pts[i];q=pts[(i+1)%pts.length];e.add_face([[p[0],p[1],a],[q[0],q[1],a],[q[0],q[1],b],[p[0],p[1],b]]) }
    g
  end
end
