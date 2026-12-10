"""Pure bounding-box layout for the offline UI proof, coordinates in screen pixels."""
def overlap(a,b):
 return max(0,min(a[2],b[2])-max(a[0],b[0]))*max(0,min(a[3],b[3])-max(a[1],b[1]))
def place(target,screen,size,avoid=(),preferred=None):
 sw,sh=screen;w,h=size;mx,my=15,14;gap=18
 assert w+2*mx<=sw and h+2*my<=sh
 x0,y0,x1,y1=target
 cy=(y0+y1)/2
 clamp=lambda n,lo,hi:max(lo,min(hi,n))
 choices=[]
 for side,nom in (('right',x1+gap),('left',x0-gap-w)):
  x=clamp(nom,mx,sw-w-mx)
  for raw in [cy-h*.47,y0-14,my,sh-h-my]+[k for o in avoid for k in (o[1]-h-6,o[3]+6)]:
   y=clamp(raw,my,sh-h-my)
   r=(x,y,x+w,y+h)
   hit=overlap(r,target)
   hud=sum(overlap(r,o) for o in avoid)
   cost=hit*100+hud*5+abs(nom-x)*15+abs(y+h*.47-cy)+(.0 if preferred in (None,side) else 18)
   choices.append((cost,side,int(x),int(y)))
 _,side,x,y=min(choices)
 return side,(x,y)
if __name__=='__main__':
 for t,side in (((8,240,83,340),'right'),((1195,240,1270,340),'left')):
  k,(x,y)=place(t,(1280,720),(330,420));assert k==side and 15<=x and x+330<=1265 and 14<=y and y+420<=706
