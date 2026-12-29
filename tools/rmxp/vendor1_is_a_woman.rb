# Sprite "aMarket Vendor1" is a woman in a head covering (Britain, Dec 29). The three men wearing it get men's
# sprites; the perfume seller keeps it and speaks in women's red, like every seller. Re-runnable.
require_relative "stubs"
D = "game/Data"
def u(s) = s.to_s.dup.force_encoding("UTF-8")
FIX = { [170, "Kiln Master"] => "NPC Stonecutter", [172, "Townsperson Townsman"] => "Em Man 3", [184, "Scribe"] => "NPC 13" }
[170, 172, 182, 184].each do |mid|
  f = format("#{D}/Map%03d.rxdata", mid); m = Marshal.load(File.binread(f))
  iv(m, :events).each_value do |e|
    n = u(iv(e, :name))
    if (new = FIX[[mid, n]])
      iv(e, :pages).each { |pg| g = iv(pg, :graphic); g.instance_variable_set(:@character_name, new) if u(iv(g, :character_name)) == "aMarket Vendor1" }
    elsif mid == 182 && n == "Perfume seller"
      iv(e, :pages).each { |pg| iv(pg, :list).each { |c| (pr = iv(c, :parameters); pr[0] = u(pr[0]).sub(/\A\\b/, "\\r")) if [101, 401].include?(iv(c, :code)) && u(iv(c, :parameters)[0]).start_with?("\\b") } }
    end
  end
  File.binwrite(f, Marshal.dump(m))
end
puts "done"
