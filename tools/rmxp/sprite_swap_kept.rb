# Sprite swap (Britain, Dec 28): everyone in the game world still wearing a sprite she cut in the NPC
# sprite sort gets one she kept (or an approved recolor), matched by man / woman / boy / girl / old,
# picking whichever kept sprite is least used nearby on the same map so look-alikes aren't bunched up.
# Named people seen in two places (Jonah, Anna) get the same new sprite in both. Re-runnable.
require "json"
require_relative "stubs"
D = "game/Data"
def u(s) = s.to_s.dup.force_encoding("UTF-8")
CUT = ["NPC 01", "NPC 03", "NPC 05", "NPC 07", "NPC 08", "NPC 09", "NPC 10", "NPC 11", "NPC 12", "NPC 14", "NPC 15", "NPC 16",
       "NPC 18", "NPC 19", "NPC 20", "NPC 23", "NPC 24", "NPC 25", "NPC 26", "NPC 27", "NPC 28", "NPC 29",
       "trainer_GENTLEMAN", "trainer_HIKER", "trainer_RUINMANIAC", "trainer_YOUNGSTER"]
POOL = {
  man: ["Man 2", "Man 6", "aMarket Vendor1", "NPC Gad", "NPC Stonecutter", "NPC_ProfBirch", "Trainer_BIG MAN", "Trainer_FISHERMAN",
        "Trainer_SHEPHERD", "Trainer_TENTMAKER", "aFarmer 2", "aFisherman2", "aJudean Trainer 1", "trainer_BAKER",
        "NPC 04", "NPC 06", "NPC 13", "NPC 17", "NPC 21", "trainer_ELITEFOUR_Bruno"],
  young: ["NPC Apprentice", "aJudean Trainer 1", "NPC 17", "NPC 13", "NPC 04"],
  boy: ["NPC 02", "trainer_TUBER_M", "trainer_BIRDKEEPER"],
  oldman: ["aOld Man 1", "Trainer_OLD FISHERMAN"],
  woman: ["Market Vendor2", "NPC Miriam", "NPC Stonecutter Woman", "NPC Tirzah", "Women 4", "aWoman 1", "aWoman 2",
          "trainer_SPICETRADER", "trainer_VENDOR_F", "trainer_WEAVER", "NPC 22", "trainer_CHANNELER", "trainer_LASS"],
  girl: ["trainer_LITTLEGIRL1", "trainer_LITTLEGIRL2"],
  oldwoman: ["trainer_ELDER_F"]
}
KIND = { "Runner" => :young, "Wrestler" => :man, "Bath keeper" => :oldman, "Old fan" => :oldman, "Scribe" => :man,
         "Official" => :man, "Daughter" => :girl, "Girl" => :girl, "Boy" => :boy, "Trainer(1) Avi" => :boy, "Apprentice" => :young }
real = ->(id) { [42, 43, 48].include?(id) || id >= 76 }
infos = Marshal.load(File.binread("#{D}/MapInfos.rxdata"))
maps = infos.keys.select { |id| real[id] && File.exist?(format("#{D}/Map%03d.rxdata", id)) }.to_h { |id| [id, Marshal.load(File.binread(format("#{D}/Map%03d.rxdata", id)))] }
def chars(e) = iv(e, :pages).map { |pg| u(iv(iv(pg, :graphic), :character_name)) }
def female?(e) = iv(e, :pages).any? { |pg| iv(pg, :list).any? { |c| iv(c, :code) == 101 && u(iv(c, :parameters)[0]) =~ /\\r/ } }
def kind(e)
  n = u(iv(e, :name)).sub(/\ACrowd: /, "")
  k = KIND.find { |key, _| n.include?(key) }&.last
  return k if k
  return :girl if female?(e) && n =~ /girl|daughter/i
  female?(e) ? :woman : :man
end
named = {}; log = []
maps.each do |mid, m|
  evs = iv(m, :events).values
  evs.each do |e|
    old = chars(e).find { |c| CUT.include?(c) } or next
    n = u(iv(e, :name)).sub(/\ACove: /, "")
    pick = { "Jonah" => "Man 6", "Anna" => "Market Vendor2" }[n]
    unless pick
      cands = POOL[kind(e)]
      near = ->(c) { evs.count { |o| o != e && chars(o).include?(c) && (iv(o, :x) - iv(e, :x)).abs + (iv(o, :y) - iv(e, :y)).abs <= 14 } }
      onmap = ->(c) { evs.count { |o| chars(o).include?(c) } }
      pick = cands.min_by { |c| [near.(c), onmap.(c), cands.index(c)] }
    end
    iv(e, :pages).each { |pg| g = iv(pg, :graphic); g.instance_variable_set(:@character_name, pick) if CUT.include?(u(iv(g, :character_name))) }
    log << "#{u(iv(infos[mid], :name))}: #{n} #{old} -> #{pick}"
  end
  File.binwrite(format("#{D}/Map%03d.rxdata", mid), Marshal.dump(m))
end
puts log
