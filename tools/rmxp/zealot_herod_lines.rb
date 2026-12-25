# Two Zealot lines that tie Herod to Rome (Britain, Dec 24), on Hideout Cave 1F:
# Eleazar's challenge (was "I train here every day. / The day of battle is coming.") and Adah's
# after-battle line (was "Rome takes and takes. / Someone has to take back."). Re-runnable.
require_relative "stubs"
f = "game/Data/Map145.rxdata"; m = Marshal.load(File.binread(f))
def u(s) = s.to_s.dup.force_encoding("UTF-8")
CHANGES = { [28, 0] => { "I train here every day." => "Herod calls himself king.", "The day of battle is coming." => "But he bows to Caesar." },
            [25, 1] => { "Rome takes and takes." => "Herod's guards, Rome's orders.", "Someone has to take back." => "It's all the same chain." } }
CHANGES.each do |(id, pg), subs|
  iv(iv(iv(m, :events)[id], :pages)[pg], :list).each do |c|
    next unless iv(c, :code) == 101
    pr = iv(c, :parameters); subs.each { |a, b| pr[0] = u(pr[0]).sub(a, b) }
  end
end
File.binwrite(f, Marshal.dump(m))
sf = "game/Data/System.rxdata"; s = Marshal.load(File.binread(sf))
s.instance_variable_set(:@magic_number, iv(s, :magic_number) + 1); File.binwrite(sf, Marshal.dump(s))
puts "Zealot lines: Eleazar, Adah"
