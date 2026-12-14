import numpy as np, subprocess as sp, math
sr=44100
rng=np.random.default_rng(313)
pi=np.pi
for level,(bpm,key,roots,lead) in enumerate([
(114,50,[0,5,0,7,0,5,8,7],[0,3,7,10,7,5,3,2]),
(96,48,[0,9,5,7,4,9,2,7],[12,11,7,4,2,4,7,9]),
(104,53,[0,2,7,0,5,4,2,7],[4,7,9,7,4,2,0,2]),
(88,50,[5,0,3,10,5,8,3,10],[7,10,12,15,14,12,7,5]),
(132,48,[0,8,3,10,0,5,8,7],[0,7,3,10,12,10,7,2])]):
 beat=60/bpm
 length=round(beat*64*sr)
 mix=np.zeros((length,2))
 scale=[0,2,3,5,7,8,10] if level in (0,3,4) else [0,2,4,5,7,9,11]
 def play(at,note,dur,amp,mode,pan=0):
  n=int(sr*beat*dur);t=np.arange(n)/sr; f=440*2**((note-69)/12);x=2*pi*f*t
  env=(1-np.exp(-t*280))*np.minimum(1,(t[-1]-t)*35)
  if mode=='kick':y=np.sin(2*pi*(53*t+2.2*(1-np.exp(-40*t))))*np.exp(-13*t)
  elif mode=='snap':
   noise=rng.normal(size=n)
   y=(noise*.36+.36*np.sin(2*pi*186*t))*np.exp(-24*t)
  elif mode=='hat':
   noise=rng.normal(size=n+1)
   y=np.diff(noise)*np.exp(-53*t)*.33
  elif mode=='bass':y=(np.sin(x)+.26*np.sin(2*x)+.11*np.sin(3*x))*np.exp(-3*t)
  elif mode=='keys':y=(np.sin(x+.7*np.sin(x*2)*np.exp(-9*t))+.22*np.sin(x*2.003))*np.exp(-4*t)
  elif mode=='pad':y=(np.sin(x)+np.sin(1.004*x)+.36*np.sin(x*2.001))*.47*np.sin(pi*t/t[-1])**.55
  else:
   a=[2,3.01,1.005,2,1][level]
   y=(np.sin(x+[.5,1.4,1.9,.23,1.35][level]*np.sin(x*a)*np.exp(-7*t))+.18*np.sin(x*2.001)+.11*np.sin(x*[4,6,3,2,3][level]))*np.exp(-[6,2.5,5,2.1,4][level]*t)
  sig=amp*env*y
  for offset,g,p in [(0,1,pan)]+([(.75,.22,-pan), (1.5,.09,pan)] if mode in ['lead','keys'] else []):
   j=round((at+offset)*beat*sr)%length
   part=sig[:,None]*np.array([1-p,1+p])*g
   count=min(n,length-j)
   mix[j:j+count]+=part[:count]
   if n>count:mix[:n-count]+=part[count:]
 for bar in range(16):
  off=bar*4;root=roots[bar%8];k=key+root
  idx=scale.index(root)
  chord=[key+scale[(idx+i)%7]+12*((idx+i)//7) for i in [0,2,4,6]]
  for i,c in enumerate(chord):
   c=c+12 if c<57 else c
   play(off,c,4.13,.046,'pad',(-1)**i*.46)
   for b in [[.65,2.5],[1.5],[.5,1.75,3.5],[1.,2.66],[.75,2.5,3.5]][level]:
    play(off+b+i*.014,c,.62,.064,'keys',(-1)**i*.26)
  for b in [[0,1.5,2.75],[0,2.5],[0,1.5,2.5],[0,2.75],[0,1,2,3]][level]:
   play(off+b,40,.6,.41,'kick')
   play(off+b,k-12+(7 if b==2.5 else 0),.96,.23,'bass')
  for b in [1,3] if level not in [1,3] else [2]:play(off+b,40,.4,.17,'snap')
  for i in range(8):play(off+i*.5+(i%2)*(.06 if level in (0,2,3) else 0),40,.17,.058 if i%2 else .031,'hat',.24)
  for i,b in enumerate([[0,.75,1.5,2.5,3],[0,1.5,2,3.5],[.25,.75,1.5,2.25,3.5],[0,1.5,2.66],[0,.5,.75,1.5,2,2.75,3.5]][level]):
   if bar%4==3 and b>1.6 or bar in (6,14) and i%2:continue
   note=lead[(i+(bar%4)*2)%8]
   if bar>=8:note=scale[(scale.index(note%12)+2)%7]+12*((scale.index(note%12)+2)//7+note//12)
   if i==0:note=chord[bar%3]-key
   play(off+b,key+12+note,1.14,.128,'lead',.2*np.sin(off+b))
 mix=np.tanh(mix*1.45)
 mix=.88*mix/np.max(np.abs(mix))
 def save(file,signal):sp.run(['ffmpeg','-loglevel','error','-y','-f','f32le','-ar',str(sr),'-ac','2','-i','-','-c:a','libvorbis','-q:a','4',file],input=signal.astype('float32').tobytes(),check=True)
 save('assets/music/floor_%s.ogg'%(level+1),mix)
for i,name in enumerate(['pluck','crunch','pop']):
 t=np.arange(int(sr*(.16+i*.05)))/sr
 y=np.sin(2*pi*((660-160*i)*t+(5+i*4)*(1-np.exp(-28*t))))+.36*np.sin(2*pi*(880+120*i)*t)
 y+=rng.normal(size=len(t))*(.36 if i==1 else .06)
 y*=np.exp(-19*t)*np.minimum(1,t*550)*.48
 save('assets/music/'+name+'.ogg',np.column_stack([y,y]))
