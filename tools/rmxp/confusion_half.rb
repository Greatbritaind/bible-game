# A confused Pokémon hurts itself half the time (50%, like FireRed), not 1 in 3 (newer games).
# Changes one line in the game's own script section "Battler_UseMoveSuccessChecks". Re-runnable.
require "zlib"
f = "game/Data/Scripts.rxdata"
scripts = Marshal.load(File.binread(f))
OLD = "threshold = (Settings::MECHANICS_GENERATION >= 7) ? 33 : 50   # % chance"
NEW = "threshold = 50   # % chance (RTJ: half the time, like FireRed)"
done = false
scripts.each do |s|
  next unless s[1] == "Battler_UseMoveSuccessChecks"
  code = Zlib::Inflate.inflate(s[2]).force_encoding("UTF-8")
  if code.include?(OLD)
    s[2] = Zlib::Deflate.deflate(code.sub(OLD, NEW))
    done = true
  elsif code.include?(NEW)
    done = :already
  end
end
abort "confusion line not found" unless done
File.binwrite(f, Marshal.dump(scripts))
puts done == :already ? "confusion: already 50%" : "confusion: 50% now"
