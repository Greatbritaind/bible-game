# ruby tools/saves/strong_team.rb IN.rxdata OUT.rxdata [level]
# Edits a save file directly: the party evolves to its final forms (where it can) at a high level,
# with stats worked out the way the game does and the four strongest moves it learns by that level; full health;
# Running Sandals (running shoes on). Use on top of all_badges.rb for every HM and seal.
require_relative "load"
s = load_save(ARGV[0]); LV = (ARGV[2] || 70).to_i
SP = load_save("game/Data/species.dat"); MV = load_save("game/Data/moves.dat")
g = ->(o, v) { o.instance_variable_get(:"@#{v}") }
st = ->(o, h) { h.each { |k, v| o.instance_variable_set(:"@#{k}", v) } }
EVOLVE = { WARTORTLE: :BLASTOISE, PIDGEY: :PIDGEOT, PIDGEOTTO: :PIDGEOT, SPEAROW: :FEAROW, PIKACHU: :RAICHU,
           NIDORANfE: :NIDOQUEEN, NIDORINA: :NIDOQUEEN, KAKUNA: :BEEDRILL, WEEDLE: :BEEDRILL }
EXP = { Medium: ->(n) { n**3 }, Parabolic: ->(n) { (1.2 * n**3 - 15 * n**2 + 100 * n - 140).floor },
        Fast: ->(n) { (4 * n**3) / 5 }, Slow: ->(n) { (5 * n**3) / 4 } }
UP = { LONELY: [:ATTACK, :DEFENSE], BRAVE: [:ATTACK, :SPEED], ADAMANT: [:ATTACK, :SPECIAL_ATTACK], NAUGHTY: [:ATTACK, :SPECIAL_DEFENSE],
       BOLD: [:DEFENSE, :ATTACK], RELAXED: [:DEFENSE, :SPEED], IMPISH: [:DEFENSE, :SPECIAL_ATTACK], LAX: [:DEFENSE, :SPECIAL_DEFENSE],
       TIMID: [:SPEED, :ATTACK], HASTY: [:SPEED, :DEFENSE], JOLLY: [:SPEED, :SPECIAL_ATTACK], NAIVE: [:SPEED, :SPECIAL_DEFENSE],
       MODEST: [:SPECIAL_ATTACK, :ATTACK], MILD: [:SPECIAL_ATTACK, :DEFENSE], QUIET: [:SPECIAL_ATTACK, :SPEED], RASH: [:SPECIAL_ATTACK, :SPECIAL_DEFENSE],
       CALM: [:SPECIAL_DEFENSE, :ATTACK], GENTLE: [:SPECIAL_DEFENSE, :DEFENSE], SASSY: [:SPECIAL_DEFENSE, :SPEED], CAREFUL: [:SPECIAL_DEFENSE, :SPECIAL_ATTACK] }
g.(s[:player], :party).each do |pk|
  sp = EVOLVE[g.(pk, :species)] || g.(pk, :species)
  d = SP[sp]; b = g.(d, :base_stats); iv = g.(pk, :iv); ev = g.(pk, :ev)
  up, down = UP[g.(pk, :nature_for_stats) || g.(pk, :nature)]
  stat = ->(k) { base = ((2 * b[k] + iv[k] + ev[k] / 4) * LV) / 100
                 k == :HP ? base + LV + 10 : ((base + 5) * (k == up ? 1.1 : k == down ? 0.9 : 1.0)).floor }
  learn = g.(d, :moves).select { |l, _| l <= LV }.map(&:last).uniq.sort_by { |m| -(g.(MV[m], :power) || 0) }.first(4)   # (its strongest)
  tmpl = g.(pk, :moves)[0]
  moves = learn.map { |m| o = Marshal.load(Marshal.dump(tmpl)); st.(o, id: m, ppup: 0, pp: g.(MV[m], :total_pp)); o }
  ab = g.(d, :abilities)[g.(pk, :ability_index) || 0] || g.(d, :abilities)[0]
  st.(pk, species: sp, form: 0, level: LV, exp: EXP.fetch(g.(d, :growth_rate)).(LV), ability: ab, moves: moves, status: :NONE,
          totalhp: stat.(:HP), hp: stat.(:HP), attack: stat.(:ATTACK), defense: stat.(:DEFENSE), spatk: stat.(:SPECIAL_ATTACK),
          spdef: stat.(:SPECIAL_DEFENSE), speed: stat.(:SPEED), ready_to_evolve: false)
  dex = g.(s[:player], :pokedex)        # (the new forms count as seen and caught in Ezra's Scroll)
  g.(dex, :seen)[sp] = true; g.(dex, :owned)[sp] = true
  gi = g.(pk, :gender) == 1 ? 1 : 0
  g.(dex, :seen_forms)[sp] ||= [[[], []], [[], []]]; g.(dex, :seen_forms)[sp][gi][0][0] = true
  g.(dex, :last_seen_forms)[sp] ||= [gi, 0, false]
  puts "#{g.(pk, :name) || sp}: #{sp} L#{LV} HP #{g.(pk, :totalhp)} #{learn.join(', ')}"
end
pl = s[:player]; st.(pl, has_running_shoes: true)
key = g.(s[:bag], :pockets)[8]; key << [:RUNNINGSANDALS, 1] unless key.any? { |a| a[0] == :RUNNINGSANDALS }
File.binwrite(ARGV[1], Marshal.dump(s))
puts "running shoes on; badges #{g.(pl, :badges).count(true)}"
