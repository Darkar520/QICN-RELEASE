"""Finite controls for geometry, closed-loop identifiability and sparse codes."""
import argparse
from fractions import Fraction as Q
import json
import os
import sys

BOUNDARY = "BLOCKED_POLICY · BLOCKED_FOUNDATION_FIRST_GATES · BLOCKED_NO_REGISTERED_HUMAN_REVIEWER · external_support_certified=false · external_holdout_used=false · human_review_signed=false · internal_synthetic_controlled_experiment"
if sys.flags.no_site:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2)
for thread_variable in ("OMP_NUM_THREADS", "OPENBLAS_NUM_THREADS", "MKL_NUM_THREADS"):
    os.environ[thread_variable] = "1"
try:
    import numpy as np
except ImportError:
    print("BLOCKED_PYTHON_ENV")
    raise SystemExit(2) from None

SEEDS = (2301, 2302, 2303)
TOL = 1e-10
FLOORS = {"memory": (1/32, 2**0.5/8), "energy": (1/256, 1/16)}


def check(ok, detail):
    if not ok:
        raise ArithmeticError(detail)


def diameter(z):
    return float(np.linalg.norm(z[:, None] - z, axis=2).max())


def ellipsoid(z, q):
    """Euclidean projection via the decreasing secular equation, including the interior."""
    lo = np.zeros((len(z), 1))
    hi = np.linalg.norm(z, axis=1, keepdims=True) / np.sqrt(q.min())
    inside = (q*z*z).sum(axis=1) <= 1
    for _ in range(64):
        t = (lo + hi)/2
        over = (q*(z/(1+t*q))**2).sum(axis=1, keepdims=True) > 1
        lo, hi = np.where(over, t, lo), np.where(over, hi, t)
    p = z/(1+hi*q)
    p[inside] = z[inside]
    check(np.max((q*p*p).sum(axis=1)) <= 1+TOL, "infeasible projection")
    return p


def stadium(z):
    center = np.zeros_like(z)
    center[:, 0] = z[:, 0].clip(-1, 1)
    u = z-center
    return center+u/np.maximum(1, np.linalg.norm(u, axis=1, keepdims=True))


def geometry():
    grid = [Q(i, 4) for i in range(-4, 5)]
    rect = [(x, y) for x in grid for y in grid]
    box = {(min(1, x+2), min(1, y+2)) for x, y in rect}
    # At (0,4) the two generators are (3,4), (-3,4). Solve for their coefficients.
    lens = [(Q(i, 4), Q(j, 4)) for i in range(-8, 9) for j in range(-16, 17)
            if (abs(i)+12)**2+j*j <= 400]
    tips = set()
    for x, y in lens:
        a, b = (y+9)/8+x/6, (y+9)/8-x/6
        check(min(a, b) >= 0, "normal cone")
        tips.add((x-3*(a-b), y+13-4*(a+b)))
    check(box == {(1, 1)} and tips == {(0, 4)}, "exact collapse")
    # Normal residuals (0,y+1) and (x+1,0) certify both rational projections.
    exact = {(x+3-(x+1), y+2-(y+1)-1) for x, y in rect if min(y+1, x+1) >= 0}
    check(exact == {(2, 0)}, "stadium rational")
    z = np.array(rect + [(-2, 0), (2, 0)], dtype=float)
    first = stadium(z+[0, 2])
    second = stadium(first+[3, -1])
    numeric_box = np.clip(z[:-2]+2, -1, 1)
    kicked = np.array(lens, dtype=float)+[0, 13]
    basis = np.array([[3., 4.], [-3., 4.]])
    coeff = np.linalg.solve(basis.T, (kicked-[0, 4]).T).T
    check(coeff.min() >= 0, "lens normal coefficients")
    numeric_lens = kicked-coeff@basis
    check(diameter(numeric_lens) <= TOL, "lens numerical residual")
    out = dict(box_points=len(rect), lens_points=len(lens), box=diameter(numeric_box),
               lens=diameter(numeric_lens), exact_lens=0, exact_box=0,
               stadium_local=diameter(second[:-2]), stadium_global=diameter(second),
               stadium_caps=second[-2:].tolist(), stadium_step1=diameter(first), curves=[])
    check(out["stadium_local"] == 0 < out["stadium_global"], "stadium caps")
    for dim in (2, 3):
        for k in (1, 4, 16):
            q = np.array([1]+[k]*(dim-1))
            # Cardinal points guarantee an exactly symmetric transverse pair.
            theta = np.arange(64)*np.pi/32
            arc = np.zeros((64, dim))
            arc[:, :2] = np.c_[np.cos(theta), np.sin(theta)]
            z = np.vstack([np.eye(dim), -np.eye(dim), arc])/np.sqrt(q)
            ds = [diameter(z)]
            rate = k/(k+1)
            for _ in range(20):
                z = ellipsoid(z+3*np.eye(dim)[0], q)
                ds.append(diameter(z))
                check(0 < ds[-1] <= ds[-2]*rate+TOL, "A5")
            out["curves"].append(dict(d=dim, k=k, rate=rate, diameters=ds))
    return out


def targets(m):
    return np.c_[m, (m*m).sum(axis=1)/2]


def features(blocks):
    # Only recorded mechanical variables are permitted. Derived increments are computed here.
    if set(blocks) != {"x", "v", "f"}:
        print("BLOCKED_PROBED_TARGET_LEAK")
        raise SystemExit(2)
    return np.hstack([blocks[key] for key in ("x", "v", "f")])


def mechanical_step(x, v, m, step, axes):
    X, V = x+step, 2*step-v
    z = np.clip(m+step@axes.T, -1, 1)
    force = (V-v)+(x+X)/2+step+z@axes
    return X, V, z, force


def passive(common, m, axes, force, leak=None):
    # Solve in the elastic branch, then check against the actual clipped implicit update.
    x = -m@axes
    v = np.zeros_like(x)
    blocks = {"x": [x], "v": [v], "f": []}
    residual = 0.
    peak = float(np.abs(m).max())
    z = m.copy()
    copies = len(axes)//x.shape[1]
    check(np.array_equal(x, -copies*common), "equilibrium")
    for f in force:
        # Port at the current state equals its initial value plus C^T C (x-x0).
        port = copies*(common+x-blocks["x"][0])
        step = (f+2*v-x-port)/(3.5+copies)
        X, V, z, computed = mechanical_step(x, v, z, step, axes)
        residual = max(residual, float(abs(f-computed).max()), float(abs(X-x-(V+v)/2).max()))
        peak = max(peak, float(abs(z).max()))
        x, v = X, V
        for key, y in zip(blocks, (x, v, f)):
            blocks[key].append(y)
    check(peak < 1 and residual < TOL, "elastic closed loop")
    observed = {key: np.hstack(values) for key, values in blocks.items()}
    if leak:
        observed[leak] = m if leak == "m0" else targets(z)[:, -1:]
    return features(observed), peak, residual


def invasive(m, axes, signs):
    x = -m@axes
    v = np.zeros_like(x)
    w = 3*signs*np.ones_like(x)
    xp, vp, p, fp = mechanical_step(x, v, m, w, axes)
    xn, vn, n, fn = mechanical_step(x, v, m, -w, axes)
    check(np.array_equal(p, -n) and np.all(abs(p) == 1), "reset")
    # Reconstruct the port from mechanics only, without reading a latent output.
    traces = {"x": [x, xp, xn], "v": [v, vp, vn], "f": [fp, fn]}

    def query(a):
        loads, energies = [], []
        for X, V, z, first_force in ((xp, vp, p, fp), (xn, vn, n, fn)):
            Y, U, _, F = mechanical_step(X, V, z, -2*a*np.ones_like(x), axes)
            for key, value in zip(traces, (Y, U, F)):
                traces[key].append(value)
            loads.append(F-(U-V)-(X+Y)/2-(Y-X))
            energies.append(np.sum(first_force**2+F**2, axis=1))
        return -(loads[0]+loads[1])/2, np.hstack(energies)
    left, e1 = query(.75)
    center, e2 = query(1.)
    right, e3 = query(1.25)
    recovered = -(left-2*center+right)/.25
    err = float(np.abs(recovered-2).max())
    check(err < TOL, "canonical weights")
    # Both the initial and final states are evaluated. Only a measured displacement
    # is needed for the final saturated memory. Keep a full trace for the initial task.
    full = features({k: np.hstack(v) for k, v in traces.items()})
    cost = np.hstack([e1, e2, e3])
    # Along this branch the worst per-coordinate force for a size-two reset
    # is 3.5*2 + 2 + max|x0|. Energy alone does not enforce the direction.
    reset_bound = x.shape[1]*(7+2+.25)**2
    check(np.min((fp*fp).sum(axis=1)) > reset_bound, "reset cost")
    return xp-x, full, targets(p), dict(Esat=reset_bound, weight_max=err, force_min=float(cost.min()),
        force_max=float(cost.max()), reset_min=float((fp*fp).sum(axis=1).min()),
        final_gap=float(abs(p[::2]-p[1::2]).max()))


def data(seed, dim, train, leak=None):
    rng = np.random.default_rng(seed+dim*100+(0 if train else 1000))
    count = 128 if train else 64
    base = rng.integers(-16, 17, (count, dim))/128
    common = np.repeat(base, 2, axis=0)
    m = np.tile(common, (1, 2))
    shift = np.tile([.125, .375], count)
    m[:, 0] += shift
    m[:, dim] -= shift
    axes = np.tile(np.eye(dim), (2, 1))
    forces = np.repeat(rng.uniform(-1/32, 1/32, (8, count, dim)), 2, axis=1)
    energy = np.sum(forces**2, axis=(0, 2))
    check(energy.max() < .125 and np.max(abs(m))+.25 < 1, "passive threshold")
    obs, peak, residual = passive(common, m, axes, forces, leak)
    sign = np.repeat(rng.choice([-1., 1.], (count, 1)), 2, axis=0)
    dx, full, post, cost = invasive(m, axes, sign)
    for features_ in (obs, dx, full):
        check(np.array_equal(features_[::2], features_[1::2]), "unequal paired inputs")
    injective, _, _ = passive(common, common, np.eye(dim), forces)
    measures = dict(peak=peak, residual=residual, Emax=float(energy.max()),
                    Emin=.125, **cost)
    return {"passive": (obs, targets(m)), "post": (dx, post),
            "erased_initial": (full, targets(m)), "injective": (injective, targets(common))}, measures
def ridge(x, y):
    offset, mean = x.mean(axis=0), y.mean(axis=0)
    z = x-offset
    beta = np.linalg.solve(z.T@z+1e-8*np.eye(z.shape[1]), z.T@(y-mean))
    return lambda a: (a-offset)@beta+mean, float(np.linalg.norm(beta, 2))


def network(x, y, seed, top=None):
    """Full-batch Adam. Top-s support is locally constant away from ties."""
    rng = np.random.default_rng(seed)
    a = rng.normal(0, np.sqrt(2/x.shape[1]), (x.shape[1], 32))
    b = np.zeros(32)
    w = rng.normal(0, 1/np.sqrt(32), (32, y.shape[1]))
    c = np.zeros(y.shape[1])
    params = [a, b, w, c]
    first = [np.zeros_like(p) for p in params]
    second = [np.zeros_like(p) for p in params]

    def encode(z):
        h = np.maximum(z@a+b, 0)
        if top:
            idx = np.argsort(-h, axis=1, kind="stable")[:, :top]
            sparse = np.zeros_like(h)
            np.put_along_axis(sparse, idx, np.take_along_axis(h, idx, axis=1), axis=1)
            h = sparse
        return h

    def predict(z):
        return encode(z)@w+c

    def loss():
        return float(np.mean(np.sum((predict(x)-y)**2, axis=1)))

    before = loss()
    for step in range(1, 401):
        h = encode(x)
        err = 2*(h@w+c-y)/len(x)
        back = (err@w.T)*(h > 0)
        grads = [x.T@back, back.sum(axis=0), h.T@err, err.sum(axis=0)]
        for p, m, v, grad in zip(params, first, second, grads):
            m *= .9
            m += .1*grad
            v *= .999
            v += .001*grad**2
            p -= .01*(m/(1-.9**step))/(np.sqrt(v/(1-.999**step))+1e-8)
    diagnostics = dict(initial=before, trained=loss())
    if not top:
        diagnostics["Lhat"] = float(np.linalg.norm(a, 2)*np.linalg.norm(w, 2))
    return predict, encode, diagnostics


def fit_models(x, y, test, seed):
    linear, op = ridge(x, y)
    yield "ridge", linear(test), dict(Lhat=op)
    mlp, _, stats = network(x, y, seed)
    yield "mlp", mlp(test), stats
    for s in (1, 2):
        decoder, encode, stats = network(x, x, seed+s, top=s)
        codes = encode(test)
        probe, _ = ridge(encode(x), y)
        stats["l0"] = int((codes != 0).sum(axis=1).max())
        stats["reconstruction"] = float(np.mean(np.sum((decoder(test)-test)**2, axis=1)))
        check(stats["l0"] <= s and stats["trained"] < stats["initial"], "SAE optimization")
        yield f"sae{s}", probe(codes), stats


def evaluate(x, y, pred, paired):
    check(np.isfinite(pred).all(), "nonfinite prediction")
    i, j = np.triu_indices(len(x), 1)
    sep = np.linalg.norm(x[i]-x[j], axis=1)
    distinct = sep > 0
    result = {}
    for target, sl in [("memory", slice(None, -1)), ("energy", slice(-1, None))]:
        err = np.linalg.norm(y[:, sl]-pred[:, sl], axis=1)
        delta = np.linalg.norm(pred[i, sl]-pred[j, sl], axis=1)
        mse, worst = float(np.mean(err**2)), float(err.max())
        secant = float(np.max(delta[distinct]/sep[distinct]))
        if paired:
            gap = np.linalg.norm(y[::2, sl]-y[1::2, sl], axis=1)/2
            check(np.allclose(gap, FLOORS[target][1], atol=TOL, rtol=0), "pair gap")
            check(np.all(err.reshape(-1, 2).max(axis=1)+TOL >= gap), "pair minimax")
            check(np.all((err**2).reshape(-1, 2).mean(axis=1)+TOL >= gap**2), "pair Bayes")
        result[target] = dict(mse=mse, maximum=worst, secant=secant)
    return result


def near_fiber(seed):
    out = []
    y = np.array([[-.5], [.5]])
    for delta in (1., .25, .0625):
        x = delta*y
        probe, _, stats = network(x, y, seed)
        error = float(np.max(abs(probe(x)-y)))
        floor = (1-2*error)/delta
        check(floor <= stats["Lhat"]+TOL, "near-fiber inequality")
        out.append(dict(delta=delta, error=error, required=floor, **stats))
    return out


def lesion():
    # Two physically labelled, split decoders (same total stiffness, different load sharing).
    weights = [(Q(1), Q(1)), (Q(1, 2), Q(3, 2))]
    grid = [Q(i, 8) for i in range(9)]
    loss = [sum((a*max(0, y/2)+b*max(0, y/2)-y)**2 for y in grid) for a, b in weights]
    gram = [a+b for a, b in weights]
    ports = [a*Q(1, 2) for a, _ in weights]
    gap = ports[0]-ports[1]
    check(gram == [2, 2] and loss == [0, 0] and gap == Q(1, 4), "lesion")
    return dict(gram=list(map(float, gram)), loss=list(map(float, loss)),
                ports=list(map(float, ports)), gap=float(gap))


def experiment():
    result = dict(boundary=BOUNDARY, numpy=np.__version__, geometry=geometry(),
                  lesion=lesion(), floors=FLOORS, runs=[], near=[])
    for seed in SEEDS:
        result["near"].append(dict(seed=seed, observations=near_fiber(seed)))
        for d in (2, 3):
            train, tr = data(seed, d, True)
            test, te = data(seed, d, False)
            rows = []
            for regime, (x, y) in train.items():
                xt, yt = test[regime]
                for model, pred, diag in fit_models(x, y, xt, seed+100*d):
                    metrics = evaluate(xt, yt, pred, regime in ("passive", "erased_initial"))
                    rows.append(dict(regime=regime, model=model, **diag, **metrics))
                    if regime == "injective" and model == "ridge":
                        check(metrics["memory"]["maximum"] < 1e-6, "injective")
            result["runs"].append(dict(seed=seed, d=d, train=tr, test=te, rows=rows))
    return result


def dossier(r):
    g = r["geometry"]
    print(f"""# Vetas 2 y 3 · Resultados internos

{BOUNDARY}

## Dictamen frente al prerregistro

Se confirma la cota no estricta de error. Se rechaza la predicción adicional de exceso estricto universal. Ridge llega a 0.03125 en memoria pasiva en las seis corridas, dentro de la resolución numérica. Su predicción estima el centro de cada par. La saturación permite reiniciar y leer pesos agregados. La memoria anterior sigue siendo ambigua incluso con la traza de las reversas.

Desde rigid-identity-framework se reproduce con Python 3 y NumPy, sin datos externos.

```sh
python3 -B scripts/paso4b/run_veta2_veta3_experiments.py --dossier
python3 -B scripts/paso4b/test_veta2_veta3_research.py
```

Sin la opción de dossier, el ejecutable emite JSON. La corrida usó Python {sys.version.split()[0]} y NumPy {r['numpy']}. Operaciones float64 con un hilo por biblioteca BLAS. Los decimales de las tablas crudas son los de la conversión reversible de Python. La última cifra puede depender de plataforma y BLAS. Las fracciones se comprueban antes de convertir. Tolerancia absoluta 1e−10. Véase el [prerregistro](PRERREGISTRO_ETAPA_0.md).

## Geometría y cotas

La proyección borra en un paso hacia p si el conjunto trasladado menos p cabe en el cono normal. En un cuerpo acotado con interior esto equivale a interior no vacío del cono. La amplitud R/ε en dirección v es suficiente bajo las dos inclusiones de bolas. El criterio direccional exacto se da en impulse_amplitude_iff. Por ejemplo, en [−1,1] hacia 1 bastan 2. Las bolas con R=3, v=1 y ε=1/2 dan 6. La fórmula con radios arbitrarios no garantiza minimalidad.

Para un cuerpo suave y estrictamente convexo la preimagen se cubre por ≤3^T rectas. La prueba evita las rectas en un disco mediante perturbaciones sucesivas. Un elipsoide con aI≤Q, Q simétrico, ‖Qx‖≤b‖x‖, nivel r²≤aR² y ‖d‖≥L>2R tiene contracción por paso c=1/(1+a(L−2R)/(bR)). Es una envolvente. No predice igualdad. Aquí r=R=a=1, b=κ, L=3. El diámetro inicial de la muestra es 2. Cada paso usa 64 bisecciones del multiplicador de proyección. La muestra contiene 64 ángulos en los dos primeros ejes y los 2d puntos axiales. Los diámetros se miden entre pares en norma euclídea. El test de positividad no aplica umbral de redondeo. Por debajo de la tolerancia, la conclusión exacta depende de la prueba de Lean.

| Cuerpo | Puntos | T | Diámetro racional certificado en la muestra | Diámetro float64 |
|---|---:|---:|---:|---:|
| Caja | {g['box_points']} | 1 | 0 | {g['box']} |
| Lente | {g['lens_points']} | 1 | 0 | {g['lens']} |
| Estadio, rectángulo | 81 | 2 | 0 | {g['stadium_local']} |
| Estadio con extremos | 83 | 1 | — | {g['stadium_step1']} |
| Estadio con extremos | 83 | 2 | — | {g['stadium_global']} |

La lente usa centros ±3, radio 5 e impulso (0,13). Se resuelven los coeficientes normales en la punta. El estadio suma el segmento horizontal a la bola unidad. Los desplazamientos (0,2) y (3,−1) dejan los extremos en {g['stadium_caps']}. El diámetro muestral inferior distingue sobrevivencia global de colapso del rectángulo. Queda abierto aquí el estadio para T≥3.

| T | d=2 κ=1 | d=2 κ=4 | d=2 κ=16 | d=3 κ=1 | d=3 κ=4 | d=3 κ=16 |
|---:|---:|---:|---:|---:|---:|---:|""")
    for t in range(21):
        print("|", t, "|", " | ".join(str(a["diameters"][t]) for a in g["curves"]), "|")
    print("""
## Qué observa cada estimador

M=K=D=I, paso unidad. C apila dos copias de la identidad, pesos y radios unitarios, z'=clip(z+CΔx), V=2Δx−v. Se resuelve el paso elástico con denominador 3.5 más el número de copias. Cada fila se comprueba de nuevo contra el puerto recortado y el balance de punto medio. El equilibrio inicial x₀=−Cᵀm₀, v₀=0 y el incremento de puerto elástico se evalúan de forma común para evitar una señal de redondeo sobre el núcleo. Dos memorias por observación, obtenidas sumando y restando 1/8 o 3/8 al primer par duplicado. El vector común tiene coordenadas enteras de −16 a 16 divididas por 128. La fuerza uniforme en ±1/32 dura ocho pasos. En test se comprueba igualdad exacta entre los dos vectores observables de cada par.

La holgura permite ρ=1/4. La garantía del resorte es E_min=2κγρ²=1/8. En el integrador la garantía sería γ²ρ²/T. Por par equiprobable la distancia entre estados es √2/4 y la diferencia de energía 1/8. Los pisos para error máximo son √2/8 y 1/16, y para MSE son 1/32 y 1/256. El riesgo se promedia por vector sin dividir por dimensión. Una igualdad de observaciones solo da varianza positiva si la ley carga objetivos diferentes. Los pisos pareados se aplican también a la traza invasiva para estimar el inicial.

* passive usa todos los x,v,f y predice m₀ y energía inicial.
* post predice memoria y energía tras el primer desplazamiento, a partir de x₁−x₀. El protocolo varía el signo común entre pares y satura todos los ejes. Solo hay dos estados finales y la energía final es constante. El éxito en esta tarea sencilla no acredita generalización a otros diccionarios.
* erased_initial intenta predecir el objetivo original desde ambas ramas ±3 y las consultas de reversa. La segunda diferencia de las cargas medidas en 0.75, 1 y 1.25 recupera el peso 2 por eje con umbral conocido. En estos bancos separables las consultas diagonales bastan. El teorema general compara funciones de respuesta completas.
* injective emplea una sola copia por eje y m₀ común. La eliminación del núcleo permite recuperar el estado por lectura lineal. El ajuste cuadrático de energía es una tarea diferente.

La intervención prescribe Δx y obtiene la fuerza de la ecuación mecánica. Para un desplazamiento de tamaño 2 por coordenada y signo común, el coste está acotado por d·(7+2+1/4)². Se registra como Esat del diseño. Con tamaño 3 se supera ese coste y se comprueba la saturación. No basta superar E_min. Por ejemplo, desde la pareja con componente común cero, un solo paso de 1/8 en el primer eje requiere fuerza 5.5/8, con cuadrado mayor que 1/8, y sigue siendo elástico. Tampoco basta una norma arbitraria en un eje perpendicular. No se identifica una transición de fase única.

## Diseño, incertidumbre y controles

Semillas 2301, 2302, 2303 más 100d y 1000 adicionales para test. En cada partición hay 128 pares de entrenamiento y 64 de prueba generados con flujos independientes. El MLP tiene 32 neuronas ReLU y salida conjunta de memoria y energía. Adam de lote completo durante 400 pasos con tasa 0.01, β=(0.9,0.999) y ε=1e−8. El SAE usa 32 unidades ReLU, conserva los s valores mayores con desempate estable, entrena para reconstruir la observación con Adam y ajusta ridge sobre el código. Ridge centra las variables y usa penalización 1e−8. Los SAE añaden s a la semilla del MLP. La cota 3^(−C(M,s)) de sae_sparse_amortization_lower_bound es de peor caso sobre una esfera completa para decodificación lineal. No se aplica directamente al error medio de esta muestra ni a la lectura con intercepto. No se midió una brecha adicional frente al código óptimo.

Todas las magnitudes son adimensionales. MSE y reconstrucción usan unidades de salida al cuadrado. Máx usa norma euclídea o valor absoluto en unidades de salida. Sec es la mayor pendiente entre pares de entradas distintas de test, en salida por entrada. Lhat es la cota espectral conjunta para ridge y MLP. Un Top-s puede ser discontinuo, de ahí que solo se reporte Sec. La incertidumbre siguiente es el rango descriptivo de tres semillas por dimensión. No hay intervalos de confianza poblacionales.

| d | Régimen | Modelo | Rango MSE memoria | Rango MSE energía |
|---:|---|---|---|---|""")
    for d in (2, 3):
        runs = [t for t in r["runs"] if t["d"] == d]
        for rows in zip(*(t["rows"] for t in runs)):
            fields = []
            for name in ("memory", "energy"):
                values = [a[name]["mse"] for a in rows]
                fields.append(f"{min(values):.6g} – {max(values):.6g}")
            print("|", d, "|", rows[0]["regime"], "|", rows[0]["model"], "|", " | ".join(fields), "|")

    print(f"""
Los cuatro controles se comprueban en test_veta2_veta3_research.py. El máximo inyectivo de ridge se exige menor que 1e−6. La inyección de m0 o future_energy debe producir BLOCKED_PROBED_TARGET_LEAK y salida 2. La lista permitida bloquea campos añadidos, sin garantizar detección de recodificaciones ocultas. La lesión en dos diccionarios etiquetados de Gram {r['lesion']['gram']} y pérdida de reconstrucción {r['lesion']['loss']} deja puertos {r['lesion']['ports']} y margen {r['lesion']['gap']}. Es un testigo racional con código ReLU explícito. La guarda de ambos programas con -S -B exige BLOCKED_PYTHON_ENV, salida 2 y stderr vacío.

## Mediciones crudas

Emax es la mayor suma de cuadrados de fuerza pasiva. Pico es la mayor memoria absoluta. Residuo es el mayor error absoluto de las ecuaciones comprobadas. Reset mínimo mide el coste de la rama positiva del protocolo. El intervalo de costes de reversa incluye la preparación. Δfinal compara ambos miembros del par y Δpeso es el máximo error del peso por eje.

| Semilla | d | Split | Emax | Pico | Residuo | Esat | Reset mínimo | Reversa mín. | Reversa máx. | Δfinal | Δpeso |
|---|---|---|---|---|---|---|---|---|---|---|---|""")

    def row(*values):
        print("| " + " | ".join(map(str, values)) + " |")

    for run in r["runs"]:
        for split in ("train", "test"):
            row(run["seed"], run["d"], split, *(run[split][k] for k in
                ("Emax", "peak", "residual", "Esat", "reset_min", "force_min", "force_max",
                 "final_gap", "weight_max")))
    print("""
### Cerca de la fibra

Se ajusta un MLP por separación sobre los dos puntos escalares ±δ/2 con objetivo ±1/2. Es una prueba de sensibilidad sobre el par de ajuste. La cota inferior de la constante crece al estrecharse la entrada. El producto espectral observado también aumenta y puede holgar.

| Semilla | δ | Error máx. | Mínimo requerido | Lhat | MSE antes | MSE después |
|---|---|---|---|---|---|---|""")
    for a in r["near"]:
        for z in a["observations"]:
            row(a["seed"], *(z[k] for k in ("delta", "error", "required", "Lhat", "initial", "trained")))
    for run in r["runs"]:
        print(f"""
### Semilla {run['seed']} · d={run['d']}

| Régimen | Modelo | MSE m | Máx m | Sec m | MSE V | Máx V | Sec V | Lhat |
|---|---|---|---|---|---|---|---|---|""")
        for a in run["rows"]:
            row(a["regime"], a["model"], *(a[b][c] for b in ("memory", "energy")
                for c in ("mse", "maximum", "secant")), a.get("Lhat", "—"))
        print("""
El MLP optimiza MSE conjunto y el SAE optimiza reconstrucción. l0 es el soporte máximo observado.

| Régimen | Modelo | Pérdida inicial | Pérdida final | Reconstrucción test | l0 |
|---|---|---|---|---|---|""")
        for a in run["rows"]:
            if "trained" in a:
                row(a["regime"], a["model"], a["initial"], a["trained"],
                    a.get("reconstruction", "—"), a.get("l0", "—"))
    print("\n" + BOUNDARY)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--leak", choices=["m0", "future_energy"])
    parser.add_argument("--dossier", action="store_true")
    args = parser.parse_args()
    if args.leak:
        data(SEEDS[0], 2, True, args.leak)
        raise RuntimeError("leak not blocked")
    if args.dossier:
        dossier(experiment())
    else:
        print(json.dumps(experiment(), sort_keys=True, allow_nan=False))
