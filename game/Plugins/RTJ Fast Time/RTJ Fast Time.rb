#===============================================================================
# Game time runs twice as fast as real time (Britain, Dec 30), so students see night during school:
# 48 game hours pass in 24 real hours. Game hour = local real hour x 2, so night (8 PM-5 AM game
# time) falls at about 10:00 AM-2:30 PM and 10:00 PM-2:30 AM real time, day the rest of the time.
# The game's calendar also runs twice as fast (two game days per real day). Everything that asks for
# the time (day/night shading, night Pokemon, berries, daily tickets) goes through pbGetTimeNow.
# The game's Ruby has no time zone, so the web player tells it the local offset (tz_offset_min).
#===============================================================================
module RTJFastTime
  SPEED = 2
  EPOCH = Time.utc(2026, 12, 30).to_i   # a local midnight (as wall-clock time); game and real match here

  def self.offset
    if @off_at.nil? || Time.now.to_i - @off_at > 600
      @off_at = Time.now.to_i
      @off = (defined?(RGSSRuntime) ? RGSSRuntime.call(:tz_offset_min).to_i * 60 : 0) rescue 0
    end
    @off
  end

  # the player's local wall-clock time, as a Time whose fields (hour, day...) read as local time
  def self.local_now = Time.at(Time.now.to_i + offset).utc
end

def pbGetTimeNow
  local = RTJFastTime.local_now.to_i
  return Time.at(RTJFastTime::EPOCH + (local - RTJFastTime::EPOCH) * RTJFastTime::SPEED).utc
end
