# Independent fixed-step RK4 of the enzyme net's four rate equations (own code, not the engine).
import json
k1,km1,kc=0.01,0.1,0.5
def integrate(T=30.0,h=0.001,every=100,S0=100.0,E0=10.0):
    def f(s):
        S,E,C,P=s; b=k1*S*E; u=km1*C; c=kc*C
        return [-b+u, -b+u+c, b-u-c, c]
    s=[S0,E0,0.0,0.0]; out=[(0.0,s[:])]; n=int(round(T/h))
    for i in range(1,n+1):
        a=f(s); b=f([x+h/2*y for x,y in zip(s,a)]); c=f([x+h/2*y for x,y in zip(s,b)]); d=f([x+h*y for x,y in zip(s,c)])
        s=[x+h/6*(p+2*q+2*r+u) for x,p,q,r,u in zip(s,a,b,c,d)]
        if i%every==0: out.append((i*h,s[:]))
    return out
if __name__=="__main__":
    eng=json.load(open("engine-t30.json"))
    tr=integrate(every=1000)   # whole seconds
    mx=0
    for (t,s) in tr:
        i=int(round(t))
        for name,v in zip("SECP",s): mx=max(mx,abs(v-eng[name][i]))
    print("max |RK4 - engine| over 31 whole-second samples x 4 places: %.2e"%mx)
    fine=integrate(every=1)    # every 0.001 for time-to-half / peak
    tt=next(t for t,s in fine if s[0]<=50.0)
    peak=max(kc*s[2] for t,s in fine)
    print("time to S<=50: %.2f s ; peak d[P]/dt = k_cat*[ES]: %.3f at t=%.2f"%(tt,peak,max(fine,key=lambda x:x[1][2])[0]))
    s=fine[-1][1]; print("t=30: S=%.3f E=%.3f ES=%.3f P=%.3f yield=%.1f%%"%(s[0],s[1],s[2],s[3],s[3]))
    print("conservation drift at t=30: E+ES-10=%.1e S+ES+P-100=%.1e"%(s[1]+s[2]-10,s[0]+s[2]+s[3]-100))
    # finite-difference d[P]/dt at the dt=0.05 sampling of the retired demo, for comparison
    print("peak of finite-difference dP/dt on a 0.05 grid:", round(max((fine[i+50][1][3]-fine[i][1][3])/0.05 for i in range(0,len(fine)-50,50)),3))
