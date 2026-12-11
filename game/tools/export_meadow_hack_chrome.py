"""Generate native-size, static chrome from the approved window recipe."""
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[2]
src = root / 'assets/approved/hud/references/hack-neon-v1/hack_reference.py'
recipe = src.read_text().split('def ease(', 1)[0]
# Skip the illustrative fox and its sample title/ID, not any decorative art.
a = recipe.index("fox=Image.open")
b = recipe.index("# Solid pixel grid", a)
recipe = recipe[:a] + recipe[b:]
env = {'__file__': str(src), '__name__': 'embedded_reference'}
exec(compile(recipe, str(src), 'exec'), env)
out = root / 'game/assets/meadows_slice/ui/hack'
crop = env['box']((724, 51, 1200, 664))
def master(im):
    return im.crop(crop).resize((318, 410), Image.Resampling.LANCZOS)
chrome = master(env['panel'])
chrome.save(out / 'chrome.png')
# Store alpha only over the original shell for interactive tab states; no sample fields.
sprites = Image.new('RGBA', (318, 64 * 6))
for active in range(6):
    im = env['imalpha']()
    for i in range(6):
        x = 767 + 65*i
        selected = i == active
        env['chip'](im, (x,182,x+55,233), env['violet' if selected else 'muted'], selected, 7)
        env['painted_icon'](im,i,x+27.5,207,37)
    sprites.paste(master(im).crop((0,72,318,136)),(0,active*64))
sprites.save(out / 'tabs.png')
switches = Image.new('RGBA',(95,71*2))
for state in range(2):
    im = env['imalpha']()
    env['paint_switch'](im,1089,353,state)
    switches.paste(master(im).crop((214,185,309,256)),(0,state*71))
switches.save(out / 'switches.png')

# Numeric slider and value capsule from the same drawing primitives.
row = env['imalpha']()
d = ImageDraw.Draw(row)
env['L']([(970,312),(1073,312)],'#9f87b6',4,d)
master(row).crop((160,171,234,178)).save(out/'slider-track.png')
row = env['imalpha']()
env['polyglow'](row,[(1016,306),(1026,306),(1026,316),(1016,316)],env['rgba']('#dd92ff',240),4,5,True)
env['E']((1015,305,1027,317),'#fff4ff','#dc9aef',1,ImageDraw.Draw(row))
master(row).crop((186,161,211,187)).save(out/'slider-knob.png')
row = env['imalpha']()
env['chip'](row,(1092,297,1151,326),env['muted'],False,4)
master(row).crop((245,163,286,185)).save(out/'number.png')
icons = Image.new('RGBA',(24*8,24))
for i, name in enumerate(('health','alive','sleep','scale','tint','mass','gravity','health')):
    row = env['imalpha']()
    env['detail'](row,'param_'+name,791,311,32)
    icons.paste(master(row).crop((33,162,57,186)),(i*24,0))
icons.save(out/'field-icons.png')
