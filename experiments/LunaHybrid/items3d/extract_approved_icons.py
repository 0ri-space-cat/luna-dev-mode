from PIL import Image
import numpy as np
from scipy import ndimage as ndi
from pathlib import Path
import json,sys
out=Path(__file__).parent/'approved-icons';out.mkdir(exist_ok=True)
food_boxes={'donut':(33,96,424,468),'pizza':(426,88,790,480),'sushi':(796,135,1127,471),'cupcake':(1154,65,1479,480),'cake':(89,526,490,962),'burger':(517,512,966,968),'pollen':(1006,540,1451,981)}
pot_boxes={'vital':(0,0,385,512),'element':(385,0,770,512),'nature':(770,0,1153,512),'energy':(1153,0,1536,512),'time':(0,512,385,1024),'cosmic':(385,512,770,1024),'shadow':(770,512,1153,1024)}
palette={'vital':'fd465f','element':'0dd1d8','nature':'8bd623','energy':'fec830','time':'ad57e6','cosmic':'727ef3','shadow':'8631b5'}
def crop_save(im,name,mask=None):
    bbox=im.getchannel('A').point(lambda p:255 if p>18 else 0).getbbox()
    x0,y0,x1,y1=bbox
    bbox=(max(0,x0-2),max(0,y0-2),min(im.width,x1+2),min(im.height,y1+2))
    im=im.crop(bbox);w,h=im.size;s=232/max(w,h)
    size=(round(w*s),round(h*s)); offset=((256-size[0])//2,(256-size[1])//2)
    dst=Image.new('RGBA',(256,256));dst.paste(im.resize(size,Image.Resampling.LANCZOS),offset);dst.save(out/(name+'.png'))
    if mask is not None:
        dst=Image.new('L',(256,256));dst.paste(mask.crop(bbox).resize(size,Image.Resampling.LANCZOS),offset);dst.save(out/(name+'-liquid.png'))
food=Image.open(sys.argv[1]).convert('RGB');pot=Image.open(sys.argv[2]).convert('RGBA')
for name,box in food_boxes.items():
    a=np.asarray(food.crop(box)).astype('float32');bg=np.median(np.concatenate([a[:8].reshape(-1,3),a[-8:].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3)]),axis=0)
    dist=np.linalg.norm(a-bg,axis=2);solid=ndi.binary_closing(dist>29,iterations=1)
    labels,n=ndi.label(solid);keep=np.where(np.bincount(labels.ravel())>80)[0];solid=np.isin(labels,keep[keep!=0])
    if name!='donut':solid=ndi.binary_fill_holes(solid)
    else:
        holes=ndi.binary_fill_holes(solid)&~solid;labels,n=ndi.label(holes);keep=np.where(np.bincount(labels.ravel())<400)[0];solid|=np.isin(labels,keep[keep!=0])
    inside=ndi.binary_erosion(solid,iterations=1);outside=ndi.binary_dilation(solid,iterations=2);alpha=np.clip((dist-8)/28,0,1)*outside;alpha[inside]=1
    rgb=np.clip((a-(1-alpha[:,:,None])*bg)/np.maximum(alpha[:,:,None],.01),0,255);rgba=np.dstack([rgb,np.round(alpha*255)]).astype('uint8')
    crop_save(Image.fromarray(rgba),name)
for fam,box in pot_boxes.items():
    im=pot.crop(box);a=np.array(im);a[:,:,3][a[:,:,3]==254]=255;a[:,:,3][a[:,:,3]<4]=0;im=Image.fromarray(a)
    hsv=np.asarray(im.convert('RGB').convert('HSV')).astype(np.float32)/255;h,s,v=np.moveaxis(hsv,-1,0);H,W=h.shape;Y=np.arange(H)[:,None]/H
    region=(a[:,:,3]>180)&(s>.47)&(v>.48)&(Y>.50);hist,_=np.histogram(h[region],bins=64,range=(0,1));key=(int(np.argmax(hist))+.5)/64
    diff=np.minimum(abs(h-key),1-abs(h-key));m=(diff<.075)&(s>.37)&(v>.38)&(Y>(.34 if fam=='time' else .43))&(a[:,:,3]>10)
    labels,n=ndi.label(m);counts=np.bincount(labels.ravel());keep=np.where(counts>160)[0];m=np.isin(labels,keep[keep!=0])
    crop_save(im,fam,Image.fromarray((m*255).astype('uint8')))
(out/'palette.json').write_text(json.dumps(palette,indent=2)+'\n')
