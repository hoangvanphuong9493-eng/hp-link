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
