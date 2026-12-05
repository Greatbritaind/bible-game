# encoding: utf-8
# The "where you are" sign in the top left when you walk into a map: turn it on for the story's routes,
# towns and caves that were missing it. The hideout floors get their own names (1F, B1F, B2F) so the sign
# also shows each time you take a ladder. Usage: ruby tools/rmxp/show_area.rb
require_relative "stubs.rb"
require_relative "lib.rb"
module GameData; class MapMetadata; end; end
NAMES = { 85 => nil, 111 => nil, 112 => nil, 120 => nil,
          145 => "Hideout Cave 1F", 146 => "Hideout Cave B1F", 147 => "Hideout Cave B2F" }
f = "game/Data/map_metadata.dat"; md = Marshal.load(File.binread(f))
pbs = "game/PBS/map_metadata.txt"; txt = File.read(pbs, encoding: "bom|utf-8")
NAMES.each do |id, name|
  setv(md[id], announce_location: true); setv(md[id], real_name: name) if name
  txt = txt.sub(/(\[#{format('%03d', id)}\][^\n]*\n)((?:(?!#-|\[).*\n?)*)/) do
    head, body = $1, $2
    body = body.sub(/^Name = .*$/, "Name = #{name}") if name
    body = body.sub(/\A(Name = .*\n)/) { "#{$1}ShowArea = true\n" } unless body =~ /^ShowArea/
    head + body
  end
end
File.binwrite(f, Marshal.dump(md))
File.write(pbs, "﻿" + txt)
s = Marshal.load(File.binread("game/Data/System.rxdata"))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1)
File.binwrite("game/Data/System.rxdata", Marshal.dump(s))
puts "area sign on for #{NAMES.keys.join(', ')}"
