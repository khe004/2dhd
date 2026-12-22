import re
s=open('art.py').read()
head=s[:s.index("bg('bg.webp'")]
body=s[s.index("# portrait"):s.index("B=Image.open")]
body=body.replace("fg=lb==sz.argmax()","fg=lb==sz.argmax()\nbl=(im[...,2]>im[...,0]+3)&(df<30); bl=binary_erosion(bl); l2,k2=label(bl); s2=np.bincount(l2.ravel()); s2[0]=0; from_=np.isin(l2,np.where(s2>120)[0]); from scipy.ndimage import binary_dilation; fg&=~binary_dilation(from_,iterations=3)")
body=body.replace("al*=ss(960,800,yy+(nz-.5)*190)","lim=985-215*np.clip(np.abs(xx-500)/366,0,1.2)**1.4; al*=ss(lim,lim-170,yy+(nz-.5)*170)")
exec(head+body)
