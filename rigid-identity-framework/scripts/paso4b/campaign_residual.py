"""Archived input-port R1/R2/R3, differentiated over the complete free rollout."""
from functools import partial
import numpy as np
import jax
import jax.numpy as jnp
from campaign_recurrent import optimize
from trained_closed_loop_rivals import WIDTHS, initialized, objective as historical_objective


def layout(case,family,plant,seed):
    q,p = plant.channel_counts
    width = WIDTHS[case][("R1","R2","R3").index(family)]
    w = initialized(family,q,p,width,seed)
    shapes = tuple((k,w[k].shape) for k in sorted(w))
    return shapes,np.concatenate([w[k].ravel() for k,_ in shapes])


def unpack(shapes,v):
    weights = {}
    pos = 0
    for k,shape in shapes:
        end = pos+int(np.prod(shape))
        weights[k]=v[pos:end].reshape(shape)
        pos = end
    return weights


def matrices(plant):
    return plant.a,plant.b,plant.c,plant.d,plant.y_map,plant.u_map,plant.sy,plant.su


@partial(jax.jit,static_argnums=(0,1))
def forward(family,shapes,v,sys,u,prefix):
    a,b,c,d,ymap,umap,sy,su = sys
    w = unpack(shapes,v)
    batch = u.shape[1]
    width = len(w["V"])//(3 if family=="R3" else 1)
    def step(h,obs,drive):
        yn,un = obs/sy,drive/su
        inp = jnp.concatenate((yn,un),axis=-1)
        if family=="R2":
            z = jax.nn.sigmoid(inp@w["Wz"]+h@w["Uz"]+w["bz"])
            r = jax.nn.sigmoid(inp@w["Wr"]+h@w["Ur"]+w["br"])
            cand = jnp.tanh(inp@w["Wc"]+(h*r)@w["Uc"]+w["bc"])
            h = (1-z)*h+z*cand
        else:
            alpha = jax.nn.sigmoid(w["theta"])
            z = inp@w["W"]+w["b"]
            if family=="R3":
                z = z+h*w["k"]
            h = alpha*h+(1-alpha)*jnp.tanh(z)
        if family=="R3":
            phi = jnp.concatenate((h,h**3,h*jnp.mean(un,axis=-1,keepdims=True)),axis=-1)
            port = phi@w["V"]+yn@w["Ly"]+un*w["lu"]+w["bo"]
        else:
            port = h@w["V"]+inp@w["L"]+w["bo"]
        return h,drive+2*su*jnp.tanh(port)
    n = len(prefix)
    x0 = prefix.transpose(1,0,2).reshape(batch,-1)@ymap.T+u[0]@umap[0].T
    def warm(s,arg):
        x,h = s
        prior,drive,m = arg
        h,total = step(h,prior,drive)
        return (x+total@m.T,h),None
    (x,h),_ = jax.lax.scan(warm,(x0,jnp.zeros((batch,width))),(prefix[:-1],u[1:n],umap[1:]))
    def free(s,drive):
        x,h,y = s
        h,total = step(h,y,drive)
        y = x@c.T+total@d.T
        return (x@a.T+total@b.T,h,y),y
    return jax.lax.scan(free,(x,h,prefix[-1]),u[n:])[1]


@partial(jax.jit,static_argnums=(0,1))
def loss(family,shape,v,sys,u,prefix,target):
    return jnp.mean(((forward(family,shape,v,sys,u,prefix)-target)/sys[-2])**2)


gradient = jax.jit(jax.value_and_grad(loss,argnums=2),static_argnums=(0,1))


def check_gradient(family,shape,v,plant,train):
    u,prefix,y = train
    length = len(prefix)+8
    args = (u[:length,:1],prefix[:,:1],y[:8,:1])
    sys = matrices(plant)
    l,g = gradient(family,shape,v,sys,*args)
    nl,ng = historical_objective(plant,family,unpack(shape,v),*args,True)
    exact = np.concatenate([ng[k].ravel() for k,_ in shape])
    diff = float(np.max(np.abs(exact-np.asarray(g))))
    directions = np.eye(len(v))*1e-5
    fn = jax.jit(jax.vmap(lambda w:loss(family,shape,w,sys,*args)))
    # Fourth-order central differences reduce sensitivity to curvature around Ridge.
    nums=[]
    for indices in np.array_split(directions,max(1,len(v)//10)):
        deriv=(-np.asarray(fn(v+2*indices))+8*np.asarray(fn(v+indices))
               -8*np.asarray(fn(v-indices))+np.asarray(fn(v-2*indices)))/(12e-5)
        nums.extend(deriv)
    d = max(diff,abs(nl-float(l)),float(np.max(np.abs(g-np.array(nums)))))
    if not np.isfinite(d) or d>=2e-9:
        raise ValueError(f"BLOCKED_ADJOINT {family} {d}")
    return d


def cost(family, plant, width):
    nx = plant.a.shape[0]
    q, p = plant.channel_counts
    d = q + p
    plant_ops = (nx * (2 * nx - 1) + nx * (2 * q - 1) + nx
                 + p * (2 * nx - 1) + p * (2 * q - 1) + p)
    if family == "R2":
        mem_ops = 6 * d * width + 6 * width * width + 8 * width + q * (2 * (width + d) + 2)
    elif family == "R3":
        mem_ops = 2 * d * width + 6 * width + 4 * width + q * (2 * (3 * width + p) + 4)
    else:
        mem_ops = 2 * d * width + 4 * width + q * (2 * (width + d) + 2)
    return {"state_dim": int(nx + width + p), "ops_per_step": int(plant_ops + mem_ops + 3 * q)}


def seed_fit(case,family,plant,train,valid,seed,progress):
    shapes,v = layout(case,family,plant,seed)
    sys = matrices(plant)
    n = plant.prefix_count
    error = check_gradient(family,shapes,v,plant,train)
    # Linearize the training-only response with respect to the port readout.
    # At zero readout this is its exact Jacobian through the fixed plant.
    which = unpack(shapes,np.arange(len(v)))
    ids = np.concatenate([indices.ravel() for k,indices in which.items() if k in ("V","bo","L","Ly","lu")])
    v[ids] = 0.
    drive,prefix,target = train
    cut = min(len(drive),n+256)
    def predictions(w):
        vf = jnp.asarray(v).at[ids].set(w)
        return (forward(family,shapes,vf,sys,drive[:cut,:2],prefix[:,:2])/plant.sy).ravel()
    w0 = np.zeros(len(ids))
    phi = np.asarray(jax.jit(jax.jacfwd(predictions))(w0))
    obs = (target[:cut-n,:2]/plant.sy).ravel()-np.asarray(predictions(w0))
    v[ids] = np.linalg.solve(phi.T@phi+1e-4*len(phi)*np.eye(len(ids)),phi.T@obs)
    def objective(w):
        l,g = gradient(family,shapes,w,sys,*train)
        return float(l),np.asarray(g)
    row = optimize(v,objective,lambda w:float(loss(family,shapes,w,sys,*valid)),
                   seed,200,500,progress)
    return dict(row,adjoint_error=error)
