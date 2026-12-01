# encoding: UTF-8
require 'sketchup.rb'
require 'extensions.rb'
module HPLink3
  unless file_loaded?(__FILE__)
    extension = SketchupExtension.new('HP LINK 3 — liên kết gỗ', 'hp_link3/main')
    extension.creator = 'HP LINK'
    extension.version = '3.36.0'
    extension.description = 'HP LINK 3: liên kết gỗ tự động theo OneClick (cam, chốt, rãnh, bản lề A/B/C, dán cạnh, nhãn tấm), tự đi theo tủ khi sửa. Bộ dữ liệu riêng (HP_LINK3), không dùng chung với các bản HP LINK cũ.'
    Sketchup.register_extension(extension, true)
    file_loaded(__FILE__)
  end
end
