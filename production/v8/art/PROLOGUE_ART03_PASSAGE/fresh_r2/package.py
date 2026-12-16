from PIL import Image
from pathlib import Path
ROOT=Path(__file__).resolve().parents[5]
HERE=Path(__file__).resolve().parent
REVIEW=ROOT/'build/qa/ART03_PASSAGE_FRESH'
CANVAS=(1161,612)
def build(state):
    REVIEW.mkdir(parents=True,exist_ok=True)
    im=Image.open(HERE/('generated_'+state+'.png')).convert('RGBA')
    cutoff=8 if state=='closed' else 2
    im.putalpha(im.getchannel('A').point(lambda v:0 if v<cutoff else v))
    im=im.resize(CANVAS,Image.Resampling.LANCZOS)
    im.putalpha(im.getchannel('A').point(lambda v:0 if v<2 else v))
    im.save(HERE/(state+'.png'))
    bg=Image.new('RGBA',CANVAS,(232,227,217,255));bg.alpha_composite(im)
    bg.convert('RGB').save(REVIEW/('r2_'+state+'.jpg'),quality=85,subsampling=0)
    bg=Image.open(ROOT/'godot/assets/arena/prologue_training_bg.png').convert('RGBA').resize((1280,720),Image.Resampling.LANCZOS)
    # Clear corridor between gathered curtains is 400 source px; retain 80 world px.
    sprite=im.resize((232,122),Image.Resampling.LANCZOS)
    bg.alpha_composite(sprite,(524,-1))
    bg.convert('RGB').save(REVIEW/('r2_offline_training_'+state+'.jpg'),quality=85,subsampling=0)
    print(state,im.size,im.getchannel('A').getbbox())
if __name__=='__main__':
    for state in ['closed','open']:build(state)
