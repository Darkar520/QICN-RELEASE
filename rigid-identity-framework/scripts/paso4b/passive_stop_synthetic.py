"""Separately labelled synthetic oscillator and independent bisection oracle."""
from fractions import Fraction
import numpy as np
import jax
import jax.numpy as jnp

from passive_stop_models import FLAGS, PREFIX, STOP_COUNT, transition, certificate

LABEL = "synthetic_control_or_oscillator"
POLES = ("0.90","0.99","0.9985","0.9999")
RADII = (.05,.12,.22)
WEIGHTS = (.7,.45,.25)


def parameters(pole):
    rho = Fraction(pole)
    damp = 4*(1-rho*rho)/(1+rho*rho)
    gamma = (1+rho*rho)/(4*(1-rho*rho))
    return Fraction(4),damp,gamma


def drive(domain, count):
    phases = np.random.default_rng({"train":80101,"validation":80271,"test":80911}[domain]).uniform(0,2*np.pi,4)
    t = np.arange(count)
    return (.6*np.sin(.17*t+phases[0])+.27*np.sin(.47*t+phases[1])+
            .16*np.sin(.09*t+phases[2])+.4*np.where(np.sin(.013*t+phases[3])>=0.,1.,-1.)+
            .12*np.sin(np.pi/2*t+phases[0]))


def oracle(inputs, k, damping, gains, explicit=False):
    """Independent bracket-and-bisection with no sorting or active-set code."""
    radii = np.asarray(RADII)
    weights = np.asarray(gains)
    x = v = 0.
    memory = np.zeros(len(weights))
    a = 2+damping+k/2
    states = np.empty((len(inputs),2+len(weights)))
    for i,u in enumerate(inputs):
        b = 2*v-k*x+u
        if explicit:
            d = (b-float(weights@memory))/a
        else:
            bound = (abs(b)+float(weights@radii))/a+1.
            lo,hi = -bound,bound
            for _ in range(57):
                mid = (lo+hi)/2
                residual = a*mid+float(weights@np.clip(memory+mid,-radii,radii))-b
                if residual<0:
                    lo = mid
                else:
                    hi = mid
            d = (lo+hi)/2
        memory = np.clip(memory+d,-radii,radii)
        x,v = x+d,2*d-v
        states[i] = np.r_[x,v,memory]
    return states


@jax.jit
def production(inputs, k, damping, radii, weights):
    initial = jnp.asarray(0.),jnp.asarray(0.),jnp.zeros_like(radii)
    def step(state, force):
        out = transition(*state,force,k,damping,radii,weights)
        return out,jnp.concatenate((jnp.asarray(out[:2]),out[2]))
    return jax.lax.scan(step,initial,inputs)[1]


def load():
    pole = "0.9985"
    k,damp,_ = map(float,parameters(pole))
    def record(domain,count):
        u = drive(domain,count)
        y = oracle(u,k,damp,WEIGHTS)[:,0]
        return u[:,None],y[:,None]
    def held():
        yield "synthetic-test-80911",True,record("test",4096)
    ids = ["synthetic-train-80101","synthetic-validation-80271","synthetic-test-80911"]
    return record("train",8192),record("validation",2048),ids,held


def authority_study():
    inputs = drive("test",4096)
    denominator = float(np.sqrt(np.mean(inputs**2)))
    radii = np.asarray(RADII)
    weight = np.asarray(WEIGHTS)
    r = np.r_[radii,np.full(STOP_COUNT-len(radii),radii[-1])]
    full = np.r_[weight,np.zeros(STOP_COUNT-len(weight))]
    rows = []
    for pole in POLES:
        k,damp,gamma = parameters(pole)
        scale = Fraction(95,100)/(2*gamma*sum(map(lambda t:Fraction(str(t)),WEIGHTS)))
        limited = weight*float(scale)
        reference = oracle(inputs,float(k),float(damp),weight)
        score = np.asarray(production(inputs,float(k),float(damp),r,full))
        restricted = oracle(inputs,float(k),float(damp),limited,explicit=True)
        passive = score[:,:2+len(weight)]
        mem = passive[:,2:]
        force = mem@weight
        prev = np.concatenate((np.zeros((1,passive.shape[1])),passive[:-1]),axis=0)
        d = passive[:,0]-prev[:,0]
        energy = (passive[:,1]**2+float(k)*passive[:,0]**2+(mem**2)@weight)/2
        residual = np.diff(np.r_[0.,energy])-inputs*d+float(damp)*d*d+((mem-prev[:,2:])**2)@weight/2
        cert = certificate((np.asarray([float(k)]),np.asarray([float(damp)]),np.ones(1),np.zeros((1,2)),
                            r[None,:],full[None,:],-1,np.ones(1)))
        ratio = lambda q:float(np.sqrt(np.mean(q[PREFIX:]**2))/np.sqrt(np.mean(inputs[PREFIX:]**2)))
        geometry = dict(pole=pole,gamma_exact=str(gamma),sg_weight_scale_exact=str(scale),
                        sg_product_exact="19/20",rms_force_input=denominator,
                        passive_authority=ratio(force),small_gain_authority=ratio(restricted[:,2:]@limited),
                        passive_reference_error=float(np.max(np.abs(passive-reference))),
                        maximum_energy_residual=float(residual.max()),
                        saturation_counts=np.sum(np.abs(mem)==radii,axis=0).tolist(),
                        sg_model_nrmse=float(np.sqrt(np.mean((passive[PREFIX:,0]-restricted[PREFIX:,0])**2))
                                            /np.std(passive[PREFIX:,0])),
                        certificate=cert,evidence_label=LABEL,**FLAGS)
        rows.append(geometry)
    primary = next(row for row in rows if row["pole"]=="0.9985")
    supported = (primary["passive_authority"]>=.1 and primary["small_gain_authority"]<.01 and
                 primary["passive_reference_error"]<1e-9 and all(row["maximum_energy_residual"]<1e-9 for row in rows))
    return dict(rows=rows,verdict="SYNTHETIC_AUTHORITY_CRITERION_MET" if supported
                else "SYNTHETIC_AUTHORITY_CRITERION_NOT_MET",evidence_label=LABEL,**FLAGS)
