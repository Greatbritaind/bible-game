# Mom says outright, at the start, that Herod's men took the player's father to build Tiberias
# (Britain, Dec 25). Replaces her "Your father would have liked that..." box in every branch of her
# opening scene (Player's House, map 76 ev5). Re-runnable.
require_relative "stubs"
f = "game/Data/Map076.rxdata"; m = Marshal.load(File.binread(f))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
BOXES = [["\\rYour father would have liked that.", "Ezra, taking an interest in you."],
         ["\\rI wish Herod's men hadn't taken him", "to build that new city, Tiberias."],
         ["\\rHe'll come home. I know he will."]]
n = 0
iv(iv(m, :events)[5], :pages).each do |pg|
  l = iv(pg, :list)
  while (i = l.index { |c| iv(c, :code) == 101 && u(iv(c, :parameters)[0]).include?("Your father would have liked that") && !l[i0 = l.index(c) + 1].then { |x| x && iv(x, :code) == 401 && u(iv(x, :parameters)[0]) == BOXES[0][1] } })
    j = i + 1; j += 1 while l[j] && iv(l[j], :code) == 401
    ind = iv(l[i], :indent); tmpl = l[i]
    mk = ->(code, text) { c = Marshal.load(Marshal.dump(tmpl)); c.instance_variable_set(:@code, code); c.instance_variable_set(:@indent, ind); c.instance_variable_set(:@parameters, [text]); c }
    new = BOXES.flat_map { |b| [mk.(101, b[0])] + b[1..].map { |t| mk.(401, t) } }
    l[i...j] = new; n += 1
  end
end
File.binwrite(f, Marshal.dump(m))
sf = "game/Data/System.rxdata"; s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1); File.binwrite(sf, Marshal.dump(s))
puts "Mom's father line: #{n} place(s)"
