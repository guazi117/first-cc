import numpy as np
import scipy.sparse as sp
import scipy.sparse.linalg as spla
import matplotlib.pyplot as plt
plt.rcParams.update({'font.size':9})

L,H,D=30e-3,1e-3,1e-3; Q=1e-6/60; U=Q/(H*D)
rho,mu=1000,1e-3; nu=mu/rho; Re=U*2*H/nu
print(f'U={U*1e3:.3f}mm/s  Re={Re:.1f}')

nx,ny=250,45; dx,dy=L/nx,H/ny
X,Y=np.meshgrid(np.linspace(0,L,nx+1),np.linspace(0,H,ny+1))
N=(nx+1)*(ny+1); y=np.linspace(0,H,ny+1)
def ID(i,j): return i*(nx+1)+j

# 进口: 抛物线 psi, omega
psi_in=6*U*(y**2/(2*H)-y**3/(3*H**2)); psi_in-=psi_in[0]; psi_top=psi_in[-1]
omega_in=12*U*(y/H-0.5)/H

# Laplacian (不等距)
cx,cy=1/dx**2,1/dy**2
r,c,v=[],[],[]
for i in range(ny+1):
    for j in range(nx+1):
        n=ID(i,j); r+=[n];c+=[n];v+=[-2*cx-2*cy]
        if i>0:r+=[n];c+=[ID(i-1,j)];v+=[cy]
        if i<ny:r+=[n];c+=[ID(i+1,j)];v+=[cy]
        if j>0:r+=[n];c+=[ID(i,j-1)];v+=[cx]
        if j<nx:r+=[n];c+=[ID(i,j+1)];v+=[cx]
Lap=sp.csr_matrix((v,(r,c)),shape=(N,N))
bd=np.ones(N,bool)
for i in range(1,ny):
    for j in range(1,nx): bd[ID(i,j)]=False
L2=Lap.tolil();L2[bd,:]=0;L2[bd,bd]=1
lu=spla.splu(L2.tocsc())

# 初始化: 线性插值 (不是充分发展)
psi=np.zeros((ny+1,nx+1))
for j in range(nx+1): psi[:,j]=psi_in*(1-j/nx)+psi_top*(j/nx)
# 从psi算初始omega
omega=np.zeros_like(psi)
omega[1:-1,1:-1]=-(psi[:-2,1:-1]-2*psi[1:-1,1:-1]+psi[2:,1:-1])/dy**2 \
                 -(psi[1:-1,:-2]-2*psi[1:-1,1:-1]+psi[1:-1,2:])/dx**2

def set_omega_BC(w,p):
    """设置涡量边界条件。角点用壁面BC而非进口BC，驱动入口段发展"""
    w[0,:] =-2*(p[1,:]-p[0,:])/dy**2       # 底壁
    w[-1,:]=-2*(p[-2,:]-p[-1,:])/dy**2      # 顶壁
    w[1:-1,0]=omega_in[1:-1]                 # 进口(非角点)
    w[0,0]   =-2*(p[1,0]-p[0,0])/dy**2      # 左下角: 壁面BC
    w[-1,0]  =-2*(p[-2,0]-p[-1,0])/dy**2    # 左上角: 壁面BC
    w[:,-1]  =w[:,-2]                        # 出口 ∂ω/∂x=0

set_omega_BC(omega, psi)

# ========== Picard迭代: 直接解NS ==========
for it in range(20000):
    u=np.zeros_like(psi); v=np.zeros_like(psi)
    u[1:-1,1:-1]=(psi[2:,1:-1]-psi[:-2,1:-1])/(2*dy)
    v[1:-1,1:-1]=-(psi[1:-1,2:]-psi[1:-1,:-2])/(2*dx)

    # 迎风 u·∇ω
    w=omega;uu=u[1:-1,1:-1];vv=v[1:-1,1:-1]
    dox=np.where(uu>0,(w[1:-1,1:-1]-w[1:-1,:-2])/dx,(w[1:-1,2:]-w[1:-1,1:-1])/dx)
    doy=np.where(vv>0,(w[1:-1,1:-1]-w[:-2,1:-1])/dy,(w[2:,1:-1]-w[1:-1,1:-1])/dy)
    src=np.zeros_like(psi);src[1:-1,1:-1]=uu*dox+vv*doy

    # 解 ν∇²ω = u·∇ω
    wbc=omega.copy(); set_omega_BC(wbc,psi)
    b=(src/nu).ravel();b[bd]=wbc.ravel()[bd]
    wo=omega.copy(); omega=lu.solve(b).reshape(ny+1,nx+1)
    omega=0.15*omega+0.85*wo  # 强阻尼

    # 解 ∇²ψ = -ω
    b=-omega.ravel();b[bd]=psi.ravel()[bd]
    ps=psi.copy(); psi=lu.solve(b).reshape(ny+1,nx+1)
    psi[:,-1]=psi[:,-2]; psi=0.15*psi+0.85*ps

    diff=np.max(np.abs(psi-ps))
    if it%500==0:print(f'it{it:5d} Δψ={diff:.2e}')
    if diff<1e-10:print(f'收敛 {it}步');break

# 最终速度
u[1:-1,1:-1]=(psi[2:,1:-1]-psi[:-2,1:-1])/(2*dy)
v[1:-1,1:-1]=-(psi[1:-1,2:]-psi[1:-1,:-2])/(2*dx)
vel=np.sqrt(u**2+v**2)
umax=np.max(u)*1e3
print(f'Umax={umax:.2f}mm/s  (理论=25mm/s)')

fig,ax=plt.subplots(figsize=(11,2.8))
cf=ax.contourf(X*1e3,Y*1e3,vel*1e3,40,cmap='turbo')
plt.colorbar(cf,ax=ax,label='Velocity (mm/s)',pad=0.02)
ax.streamplot(X[::4,::4]*1e3,Y[::4,::4]*1e3,u[::4,::4]*1e3,v[::4,::4]*1e3,
              color='w',density=0.6,linewidth=0.5,arrowsize=0.5)
ax.set(xlabel='x (mm)',ylabel='y (mm)',title=f'Microchannel Re={Re:.1f}  1mL/min')
ax.set_aspect(6); plt.tight_layout()
plt.savefig('flow_contour.png',dpi=200,bbox_inches='tight')
print('已保存: flow_contour.png')
