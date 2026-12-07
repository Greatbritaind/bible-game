# The dock tiles from the Gyms interior tileset (tools/sprites/gym_docks.py, gym_boats.py) copied onto
# Outside.png, in 3 new rows at the very end (rows 656-658, ids 5632-5655), same order as on Gyms:
#   row 656: Gyms row 155 (walkways, landing corners...)   row 657: Gyms row 156 (landing, joins, shadows)
#   row 658: Gyms row 157, cols 5-6 (plain middle, left edge)
# (Outside already has the rowboats.) Then run tools/rmxp/outside_docks.rb for passage.
from PIL import Image
T = "game/Graphics/Tilesets/"
out = Image.open(T + "Outside.png").convert("RGBA")
gym = Image.open(T + "Gyms interior.png").convert("RGBA")
ROWS = 656
if out.height // 32 > ROWS:
    out = out.crop((0, 0, 256, ROWS * 32))   # (re-runnable: start again from the old size)
new = Image.new("RGBA", (256, (ROWS + 3) * 32), (0, 0, 0, 0))
new.paste(out, (0, 0))
new.paste(gym.crop((0, 155 * 32, 256, 157 * 32)), (0, ROWS * 32))
new.paste(gym.crop((5 * 32, 157 * 32, 7 * 32, 158 * 32)), (5 * 32, (ROWS + 2) * 32))
new.save(T + "Outside.png")
print("Outside.png: dock tiles in rows 656-658")
