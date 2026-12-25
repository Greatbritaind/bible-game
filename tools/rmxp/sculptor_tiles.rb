# The sculptor's statues and marble (Britain, Dec 24), her 1x art doubled, in Outside rows 779-782:
#   cols 1-2 finished statue of Tiberius (arm raised), cols 3-4 half-carved block, cols 5-6 block with just
#   the head and arm out (each 2 tiles wide because of the raised arm, 3 tall: top two rows walk-behind,
#   base solid); row 782 cols 1-3 broken marble: big broken block (solid), small broken piece (solid),
#   chips on the ground (walkable). Rows 783-785: the backs of the two blocks (seen from behind), under
#   their fronts: cols 3-4 half-carved, cols 5-6 head and arm only (arm on the left, block in the right column);
#   cols 1-2 an untouched block. Also the back of the first statue at col 7 rows 690-692, under its front. Art: tools/rmxp/art/statue_*.png, marble_debris_*.png
#   (debris drawn by tools/sprites/marble_debris.py). Re-runnable.
require "open3"
require "json"
require_relative "stubs"
D = "game/Data"; PNG = "game/Graphics/Tilesets/Outside.png"
STATUES = [["statue_tiberius.png", 1], ["statue_block_half.png", 3], ["statue_block_full.png", 5]]; R0 = 779
BACKS = [["statue_block_half_back.png", 3], ["statue_block_full_back.png", 5]]; RB = 783
BLOCK = ["marble_block.png", 1]          # untouched block, rows 783-785 cols 1-2 (tools/sprites/marble_block.py)
OLDBACK = ["roman_statue_back.png", 7, 690]   # back of the first statue (Outside 687-689 col 7), right below it
DEBRIS = [["marble_debris_a.png", 1, true], ["marble_debris_b.png", 2, true], ["marble_debris_c.png", 3, false]]; RD = 782
py = "from PIL import Image\nim=Image.open('#{PNG}').convert('RGBA')\n"
STATUES.each { |f, c| py << "im.paste(Image.new('RGBA',(64,96)),(#{c * 32},#{R0 * 32}))\nim.alpha_composite(Image.open('tools/rmxp/art/#{f}').convert('RGBA').resize((44,96),Image.NEAREST),(#{c * 32},#{R0 * 32}))\n" }
BACKS.each { |f, c| py << "im.paste(Image.new('RGBA',(64,96)),(#{c * 32},#{RB * 32}))\nim.alpha_composite(Image.open('tools/rmxp/art/#{f}').convert('RGBA').resize((44,96),Image.NEAREST),(#{c * 32 + 20},#{RB * 32}))\n" }
py << "im.paste(Image.new('RGBA',(64,96)),(#{BLOCK[1] * 32},#{RB * 32}))\nim.alpha_composite(Image.open('tools/rmxp/art/#{BLOCK[0]}').convert('RGBA').resize((44,96),Image.NEAREST),(#{BLOCK[1] * 32},#{RB * 32}))\n"
py << "im.paste(Image.open('tools/rmxp/art/#{OLDBACK[0]}').convert('RGBA').resize((32,96),Image.NEAREST),(#{OLDBACK[1] * 32},#{OLDBACK[2] * 32}))\n"
DEBRIS.each { |f, c, _| py << "im.paste(Image.open('tools/rmxp/art/#{f}').convert('RGBA').resize((32,32),Image.NEAREST),(#{c * 32},#{RD * 32}))\n" }
py << "im.save('#{PNG}')\nimport json\nprint(json.dumps([[im.crop((x*32,y*32,x*32+32,y*32+32)).getextrema()[3][1]>0 for x in range(8)] for y in range(#{R0},#{RB + 3})]))"
out, st = Open3.capture2("python3", "-c", py); raise "python failed" unless st.success?
filled = JSON.parse(out) rescue (require "json"; JSON.parse(out))
f = File.join(D, "Tilesets.rxdata"); tss = Marshal.load(File.binread(f))
tss.each do |ts|
  next unless ts && iv(ts, :tileset_name) == "Outside"
  tb = {}; %i[passages priorities terrain_tags].each { |k| tb[k] = iv(ts, k).d[20..].unpack("s<*") }
  STATUES.each do |_, c0|
    3.times do |r|
      [c0, c0 + 1].each do |c|
        id = 384 + (R0 + r) * 8 + c
        tb[:passages][id], tb[:priorities][id] = !filled[r][c] ? [0, 0] : (r < 2 ? [0, 1] : [15, 0])
        tb[:terrain_tags][id] = 0
      end
    end
  end
  BACKS.each do |_, c0|
    3.times do |r|
      [c0, c0 + 1].each do |c|
        id = 384 + (RB + r) * 8 + c
        tb[:passages][id], tb[:priorities][id] = !filled[RB - R0 + r][c] ? [0, 0] : (r < 2 ? [0, 1] : [15, 0])
        tb[:terrain_tags][id] = 0
      end
    end
  end
  3.times do |r|
    [BLOCK[1], BLOCK[1] + 1].each do |c|
      id = 384 + (RB + r) * 8 + c
      tb[:passages][id], tb[:priorities][id] = !filled[RB - R0 + r][c] ? [0, 0] : (r < 2 ? [0, 1] : [15, 0])
      tb[:terrain_tags][id] = 0
    end
    id = 384 + (OLDBACK[2] + r) * 8 + OLDBACK[1]
    tb[:passages][id], tb[:priorities][id], tb[:terrain_tags][id] = r < 2 ? 0 : 15, r < 2 ? 1 : 0, 0
  end
  DEBRIS.each { |_, c, solid| id = 384 + RD * 8 + c; tb[:passages][id], tb[:priorities][id], tb[:terrain_tags][id] = solid ? 15 : 0, 0, 0 }
  tb.each { |k, a| iv(ts, k).d = [1, a.size, 1, 1, a.size].pack("l<5") + a.pack("s<*") }
end
File.binwrite(f, Marshal.dump(tss))
puts "sculptor tiles: Outside rows #{R0}-#{RB + 2}"
