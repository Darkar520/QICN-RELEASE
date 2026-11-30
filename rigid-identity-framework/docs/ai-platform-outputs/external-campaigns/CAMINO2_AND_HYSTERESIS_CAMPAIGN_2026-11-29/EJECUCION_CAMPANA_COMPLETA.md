# Ejecución completa de la campaña · Camino 2, Camino A2 e histéresis pública

Base local `09b8c9bc820b4ddfeb9a4c7abb9d952f4bd364b8`, rama `codex/camino2-camino1-hysteresis-campaign`, archivo 4A `0b8bb37ab6c726d59c28f4ab64b0b9d7b590167d`. Toda la campaña conserva estrictamente `external_support_certified=false` y `external_holdout_used=false`. Las tres subfases mantienen sus etiquetas de evidencia separadas (`synthetic_dry_run`, `retrospective_archived_hardware_uncertified`, `retrospective_external_benchmark_uncertified` y `third_party_simulator_uncertified`) y ningún resultado interno, retrospectivo o de simulador se promueve a certificación externa ni a cierre teórico público. [Prerregistro Etapa 0](PRERREGISTRO_ETAPA_0.md) · [Adenda previa a las reservas](ADENDA_PREVIA_A_LAS_RESERVAS.md) · [Inventario SHA-256 previo](SHA256_PRE.json)

---

## 1. Subfase A · `Camino 2` (`synthetic_dry_run`)

### 1.1 Certificado racional y geometría endógena desde estado cero

La planta civil de alta ganancia (`A=I/8`, `B=2I`, `C=I`, `H=I/32`, `W=[[1,−1],[−1,1]]/256`, `|u|≤1/5`, `|x|≤1/2`, `|y|≤17/32`, `r=1/8`) aprobó el certificado racional exacto antes de abrir reservas (`A-run-01/pre-reserve/plant.json` y `geometry.json`):

- `approved=true`, `reason=STRICT_MARGIN`, `gain_product_upper = 1260135/11730944` (`≈ 0,10742 < 1`), `margin_lower = 10470809/11730944` (`≈ 0,89258`), `linear_decay_lower = 1085865219516415/1125899906842624` (`≈ 0,96444`, alcance: `linear plant with frozen memory input`).
- Geometría desde estado inicial estrictamente nulo `[0,0,0,0,0,0]` (sin precarga artificial de memoria): pico endógeno mínimo `0,4100923 V ≥ 3r = 0,375 V`, brecha máxima entre velocidades `1x/4x` en extremos de `R2` `1,7347 × 10⁻¹⁸ V`, residuo de permanencia en `D2` `0,0 V` y holgura mínima del bucle menor `0,0723692 V`.

### 1.2 Ajuste uniforme, adjuntos y proyecciones instrumentales `[0,1] V`

Los cinco modelos (`QICN`, `R_leaky_bounded`, `R_gru_closed`, `R_gated_contractive`, `R_gated_homotopy`) y el diagnóstico `GRU_WITH_PREVIOUS_SENSOR` calificaron en los tres regímenes (`verdict=FIT_READY`) con nueve parámetros por familia, errores máximos de adjunto frente a diferencias centrales `≤ 6,73 × 10⁻¹¹` (`< 2 × 10⁻⁹`), refinamiento de región de confianza prerregistrado para la GRU en `S` y proyección uniforme de lectura final al canal instrumental `[0,1] V` (conservando los extremos previos en `readout-extrema.json`):

| Régimen | `n` congelado | `ε` instrumental | Adjunto máx. | Mejor base (val) | `R_gru_closed` (val, opt.) | Excursiones previas fuera de `[0,1] V` (reserva) |
| --- | ---: | ---: | ---: | ---: | --- | --- |
| `S` · *Stop* proyectivo | 768 | `3,6894 × 10⁻⁵` | `4,873 × 10⁻¹¹` | `0,222143` (`LINEAR`) | `0,077204` (`GRU_WITH_PREVIOUS_SENSOR`, TRF) | `1.536` muestras (`R_leaky_bounded` en `r_fast/r_slow`, `[−0,18288, 1,20342] V`) |
| `C1` · Retención `α=0,98` | 384 | `3,7685 × 10⁻⁵` | `3,522 × 10⁻¹¹` | `0,220923` (`LINEAR`) | `0,042149` (`GRU_WITH_PREVIOUS_SENSOR`, L-BFGS) | `0` muestras (`[0,16269, 0,84002] V`) |
| `C2` · GRU cerrada | 768 | `3,6888 × 10⁻⁵` | `6,732 × 10⁻¹¹` | `0,184459` (`LINEAR`) | `0,000020` (`R_gru_closed`, L-BFGS) | `17.640` muestras (`QICN`, `R_gated_*`, `R_leaky_bounded`, `[−0,28561, 1,31338] V`) |

### 1.3 Resultados de la corrida oficial primaria (`A-run-01`) y auditoría de reproducción (`A-audit-01`)

Huella del sellado previo a la reserva (`A-run-01/pre-reserve/freeze.json`): `8723145c20872518450835591c7a9678b78b5ecad5cb4ac9a085a05adbd591f0`. Los seis programas congelados (`camino2_custody.cjs`, `camino2_design.py`, `camino2_fit.py`, `camino2_models.py`, `camino2_protocol.py`, `verify_camino2.py`) permanecen inalterados byte a byte respecto a `freeze.json`.

| Régimen | `n` | Veredicto crudo oficial (`A-run-01`) | Ranking crudo | `QICN` NRMSE (`D2+R2`) | Mejor rival principal (`D2+R2`) | Ventaja `D2+R2` (EB bilateral) | Intervenciones causales (`5/5`) | Homotopía |
| --- | ---: | --- | --- | ---: | --- | --- | --- | --- |
| `S` · *Stop* | 768 | `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` | `QICN_LOWER_MEAN_NRMSE` | `0,0000115` | `R_gru_closed` (`0,046915`) | `+0,046903` `[+0,000806, +0,093001]` | **5/5 PASS** (`erasure +0,416`, `plast_off +0,425`, `transplant +0,416`, `sham +4,1e-7`, `off_target +1,2e-5`) | `HOMOTOPY_CRITERION_NOT_MET` (`α=[0,999999, 0,999999]`, `β=0,01259`, NRMSE `0,00824`) |
| `C1` · Retención | 384 | `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` | `RIVAL_MATCHES_OR_EXCEEDS_QICN` | `0,116306` | `R_gated_contractive` (`0,0000114`) | `−0,116295` `[−0,208765, −0,023825]` | 2/5 (no equivalencias ni trasplante en C1) | `HOMOTOPY_CRITERION_NOT_MET` (`α=[0,9800, 0,9800]`) |
| `C2` · GRU | 768 | `serial dependence alarm: D2` (`BLOCKED_SERIAL_DEPENDENCE`, `confirmatory_inference_admissible=false`) | Descriptivo (inadmisible): `R_gru_closed` `0,0000157` vs `QICN` `0,056859` | `0,056859` (desc.) | `R_gru_closed` (`0,0000157`, desc.) | Bloqueado por alarma serial (`p(D2)=0,004 ≤ 0,01`) | Bloqueado por alarma serial | Bloqueado por alarma serial |

Detalle individual en `S` (`n=768`, soporte `[−1,1]`, `α=1/480`, radio base Bernstein `≈ 0,04600`):
- Frente a `R_leaky_bounded`: **separación estricta** en `D2` (`+0,25123`, LB `+0,20516`), `R2` (`+0,16956`, LB `+0,12287`) y `D2+R2` (`+0,21040`, LB `+0,16401`).
- Frente a `R_gated_contractive`: **separación estricta** en `D2` (`+0,27230`, LB `+0,22623`), `R2` (`+0,06666`, LB `+0,02052`) y `D2+R2` (`+0,16948`, LB `+0,12337`).
- Frente a `R_gru_closed` (`GRU_WITH_PREVIOUS_SENSOR`): la ventaja media saltó **38× respecto a Opción 1** (`+0,04690` vs `+0,00122`). Alcanzó **separación estricta sobre el margen `0,004` en `R2`** (`+0,05935`, EB `[+0,01323, +0,10547]`), cota inferior positiva pero `< 0,004` en `D2+R2` (`+0,04690`, EB `[+0,00081, +0,09300]`) e inconclusa en `D2` (`+0,03446`, EB `[−0,01162, +0,08053]`) debido al término de rango de muestra finita de Empirical Bernstein (`7·2/(3·767)·ln(1920) ≈ 0,04600`), además del comparador libre `R_gated_homotopy` (`+0,00823`, sin activar `|β| ≤ 0,010`).

### 1.4 Diagnóstico forense de la alarma serial en `C2` (`A-audit-01` y diagnóstico secundario)

1. **Reproducción oficial (`camino2_replay.py`, salida `2`, `A-audit-01/audit.json` SHA-256 `90ba470f50aa7ebd5e251208402472619aa21356e6047aba2d14b5de2cc52235`)**: verificó las seis huellas de programas congelados, reprodujo byte a byte todos los archivos emitidos de `S`, `C1` y `C2` hasta la última fase firmada (`unblind` en `C2`), ejecutó los cinco controles negativos resolubles (`budget`, `horizon`, `weak`, `alpha`, `C1`, todos código `2`) y dejó `C2` marcado como `UNRESOLVED_BY_REGISTERED_SERIAL_ALARM` con veredicto global `BLOCKED_SERIAL_DEPENDENCE`.
2. **Causa raíz forense (`A-c2-serial-diagnostic.json`, SHA-256 `03709fdbc11e14afc129a83d9380b50230b037ec4dd3838e44412b61853dc61f`)**: en la serie independiente PCG64 de `C2` (`source("C2","reserve","waveform")`, `n=768`), el vector de amplitudes `scales ~ U[0,98, 1]` presentó por azar una autocorrelación lag-1 de `r = −0,0937` (`p = 0,0090`) y `signs` presentó `r = −0,0824` (`p = 0,0300`). Dado que los ocho contrastes dentro de un régimen comparten el mismo vector `scales` (y `signs`), con una correlación directa **`corr(scales, D2_delta) = −0,9825`** (`−0,982497`, verificada sobre `A-run-01/primary/C2/signed`), dicha fluctuación aleatoria arrastró a `D2` a `r = −0,1025` (`p = 0,0040 ≤ 0,01`). Como referencia ilustrativa, la expresión `1 − 0,99²⁴ = 21,4 %` corresponde únicamente a una cota de referencia bajo independencia exacta entre los 24 contrastes y **no** a la probabilidad real de alarma conjunta, ya que los 8 contrastes dentro de cada régimen están acoplados mediante el vector compartido `scales` (solo los flujos entre regímenes `S`, `C1` y `C2` son independientes).
3. **Control negativo AR(1) explícito**: una serie sintética AR(1) (`φ=0,6`, `n=768`) fue rechazada por `confirmatory_family` con `serial dependence alarm: synthetic_ar1` (`serial_p = 0,001`).
4. **Diagnóstico secundario independiente de `C2` (no sustituye a `A-run-01`)**: sobre un flujo independiente (`reserve-post-alarm-diag`, `n=768`), los ocho contrastes pasaron la compuerta serial (`min serial_p = 0,173`) y `C2` devolvió `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` (`RIVAL_MATCHES_OR_EXCEEDS_QICN`, media `D2+R2 = −0,05684`, cota superior EB `−0,01074`). La corrida oficial primaria `A-run-01` se conserva íntegra con `BLOCKED_SERIAL_DEPENDENCE` en `C2`.

---

## 2. Subfase B · `Camino A2` (`retrospective_archived_hardware_uncertified`)

Resuelve los defectos auditados de Camino A en Track 1 residual mediante adjunto analítico JAX 64-bit (`≤ 2,58 × 10⁻¹² < 2 × 10⁻⁹`), inicialización Ridge, 500 actualizaciones efectivas L-BFGS-B sobre dos ventanas largas por registro (`512` pasos libres cada una), doble vía (Track 1 residual sobre la misma planta lineal y Track 2 autónomo de presupuesto completo), sellado SHA-256 previo a la evaluación (`B-run/seal.json` SHA-256 `e37f90f6ef04616b91354e0ff3c3d1a9529e6b6c6eccf779f076cdf38b41e60c`) y reproducción determinista bit a bit. Los cinco ganchos `--control` originalmente embebidos en el runner congelado `verify_camino_a2.py` (`B-run/controls.json`, SHA-256 `4cc015a9bf95056473bce801f8d0e3b774fdb08e5d2d0eaa3e674e6d60136c46`) eran *stubs* tautológicos y **no** cuentan como evidencia de control negativo; se conservan sin modificar únicamente para preservar paridad SHA-256 `14/14` con `B-run/*/freeze.json` y han sido reemplazados por los 5 controles *end-to-end* reales de Subfase B en `verify_campaign_bc_controls.py` (véase § 5.1). De las 36 semillas entrenadas (`18` por plataforma), 35 completaron los 500 pasos y 1 (`cubespec R_narx_full` semilla `911`) se estancó tempranamente en 7 pasos y fue descartada por la compuerta (`seed 271` seleccionada con 500 pasos).

### 2.1 CubeSpec FSM (`9` bloques ciegos, presupuesto `≤ 1.612`, `freeze_sha256 = 516fe986a96bc04d...`)

Veredicto crudo: **`QICN_LOWER_MEAN_NRMSE_DESCRIPTIVE`** (`matches_trained = []`, `matches_all = []`).

| Modelo | Vía / rol | Parám. | Ops/paso | Dim. estado | NRMSE medio (9 bloques) | VR | `100 mV` | `200 mV` | `300 mV` | Contraste vs `QICN` (bloques QICN / `p_bilat` / IC exacto) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **`QICN`** | Referencia Lur'e | 1.612 | 3.240 | 55 | **0,09725** | **99,44 %** | 0,16304 | 0,06952 | **0,05920** | — |
| `R_R3_residual` | Track 1 (L-BFGS) | 1.610 | 3.202 | 43 | 0,10111 | 99,34 % | **0,15883** | 0,07606 | 0,06844 | `+0,00386` · 6/9 · `p=0,09766` · `[−0,00478, +0,00948]` |
| `R_R1_residual` | Track 1 (L-BFGS) | 1.610 | 3.186 | 45 | 0,10406 | 99,29 % | 0,16374 | 0,07518 | 0,07325 | `+0,00680` · 8/9 · `p=0,00781` · `[+0,00027, +0,01450]` |
| `M1` | Referencia 4B-1B | 1.612 | 3.240 | 55 | 0,12127 | 99,15 % | 0,21609 | 0,07769 | 0,07004 | — |
| `M2` | Referencia 4B-1B | 1.612 | 3.240 | 55 | 0,12180 | 99,14 % | 0,21741 | 0,07784 | 0,07013 | — |
| `R_R2_residual` | Track 1 (L-BFGS) | 1.604 | 3.178 | 41 | 0,13200 | 98,99 % | 0,23023 | 0,09021 | 0,07555 | `+0,03474` · 9/9 · `p=0,00391` · `[+0,01578, +0,06837]` |
| `RIVAL_LINEAR_BALANCED` | Planta lineal | 1.521 | 3.003 | 36 | 0,13561 | 97,86 % | 0,18275 | **0,06040** | 0,16368 | — |
| `RIVAL_LINEAR_POOLED` | Planta lineal | 1.521 | 3.003 | 36 | 0,14566 | 98,79 % | 0,26719 | 0,08862 | 0,08116 | — |
| `ARX` | Base lineal | 444 | 888 | 148 | 0,71650 | 49,14 % | 0,72049 | 0,71774 | 0,71126 | — |
| `R_gru_full` (`h=18`) | Track 2 autónomo *(débil, § 2.3)* | 1.580 | 3.192 | 27 | 0,77371 | 40,13 % | 0,78073 | 0,75859 | 0,78180 | `+0,67645` · 9/9 · `p=0,00391` · `[+0,61396, +0,72618]` |
| `R_narx_full` (`h=99`) | Track 2 autónomo *(débil, § 2.3)* | 1.598 | 3.093 | 108 | 0,83540 | 27,17 % | 0,80899 | 0,82831 | 0,86888 | `+0,73814` · 9/9 · `p=0,00391` · `[+0,64274, +0,81264]` |
| `R_leaky_full` (`h=34`) | Track 2 autónomo *(débil, § 2.3)* | 1.544 | 3.118 | 37 | 0,91149 | 17,26 % | 0,91181 | 0,91048 | 0,91217 | `+0,81424` · 9/9 · `p=0,00391` · `[+0,74727, +0,85438]` |
| `MEAN` | Constante | 3 | 0 | 0 | 1,00001 | 0,00 % | 1,00002 | 1,00001 | 1,00001 | — |

Sensibilidad al número de adquisiciones independientes en CubeSpec: con `n=9` bloques la resolución mínima bilateral de permutación de signos es `2⁻⁸ = 0,00391`; al colapsar a los `n=3` estratos de amplitud (`100/200/300 mV`), la resolución mínima cae a `0,25` (con `R_R3_residual`, `p_bilat=0,50` porque `R_R3_residual` vence en `100 mV`).

### 2.2 F-16 GVT (`6` bloques ciegos incl. `3` barridos zero-shot de `108k–116k`, presupuesto `≤ 226`, `freeze_sha256 = beeccea5358a92b7...`)

Veredicto crudo: **`QICN_LOWER_MEAN_NRMSE_DESCRIPTIVE`** (`matches_trained = []`, `matches_all = []`).

| Modelo | Vía / rol | Parám. | Ops/paso | Dim. estado | NRMSE medio (6 bloques) | VR | Multisine (3) | Sinesweep 108k–116k (3) | Contraste vs `QICN` (bloques QICN / `p_bilat`) |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **`QICN`** | Referencia Lur'e | 226 | 492 | 31 | **0,38303** | **86,19 %** | **0,38193** | **0,38412** | — |
| `R_R2_residual` | Track 1 (L-BFGS GRU) | 221 | 428 | 16 | 0,44286 | 80,85 % | 0,41489 | 0,47083 | `+0,05984` · 6/6 · `p_bilat=0,03125` (`p_greater=0,01563`) |
| `M1` | Referencia 4B-1B | 226 | 492 | 31 | 0,46803 | 79,27 % | 0,45711 | 0,47895 | — |
| `M2` | Referencia 4B-1B | 226 | 492 | 31 | 0,47248 | 79,31 % | 0,45979 | 0,48517 | — |
| `RIVAL_LINEAR_BALANCED` | Planta lineal | 195 | 375 | 12 | 0,47915 | 78,07 % | 0,46251 | 0,49580 | — |
| `R_R1_residual` | Track 1 (L-BFGS leaky) | 223 | 430 | 18 | 0,49970 | 79,77 % | 0,45115 | 0,54825 | `+0,11667` · 6/6 · `p_bilat=0,03125` |
| `RIVAL_LINEAR_POOLED` | Planta lineal | 195 | 375 | 12 | 0,49992 | 78,64 % | 0,50850 | 0,49133 | — |
| `R_R3_residual` | Track 1 (L-BFGS cúbico) | 222 | 436 | 17 | 0,70836 | 67,12 % | 0,54905 | 0,86767 | `+0,32534` · 6/6 · `p_bilat=0,03125` |
| `ARX` | Base lineal | 198 | 396 | 66 | 0,72860 | 45,22 % | 0,72477 | 0,73243 | — |
| `R_leaky_full` (`h=11`) | Track 2 autónomo *(débil, § 2.3)* | 206 | 419 | 12 | 0,80810 | 34,59 % | 0,79882 | 0,81739 | `+0,42508` · 6/6 · `p_bilat=0,03125` |
| `R_gru_full` (`h=5`) | Track 2 autónomo *(débil, § 2.3)* | 188 | 382 | 12 | 0,85918 | 29,45 % | 0,84846 | 0,86989 | `+0,47615` · 6/6 · `p_bilat=0,03125` |
| `R_narx_full` (`h=18`) | Track 2 autónomo *(débil, § 2.3)* | 224 | 426 | 25 | 0,86929 | 29,75 % | 0,84675 | 0,89184 | `+0,48627` · 6/6 · `p_bilat=0,03125` |
| `MEAN` | Constante | 3 | 0 | 0 | 1,00001 | 0,00 % | 1,00000 | 1,00002 | — |

Sensibilidad al número de adquisiciones en F-16 GVT: con `n=6` bloques la resolución mínima bilateral de permutación es `0,03125` (intervalo invertido a `α = 1/120` = `[null, null]`); colapsando a `n=3` niveles de amplitud (`low_mid, mid, high`) la resolución mínima es `0,25` (QICN gana `3/3`), y colapsando a `n=2` familias (`multisine, sinesweep`) es `0,50` (QICN gana `2/2`). En todos los casos `R_R2_residual` mejoró con L-BFGS por encima de las plantas lineales (`0,44286` vs `0,47915`), pero `QICN` retuvo `6/6` bloques y `+0,0867` de ventaja en los barridos zero-shot de `108k–116k`.

### 2.3 Limitaciones de Track 2 autónomo en Subfase B

Con transparencia metodológica, **Track 2 autónomo no constituyó un rival competitivo fuerte** en `CubeSpec` ni en `F-16 GVT` (NRMSE `0,77–0,91`, VR `17–40 %`, peor que `ARX` y muy lejos de las plantas lineales `0,136`/`0,479`), por cuatro limitaciones del diseño y entrenamiento congelados en `campaign_recurrent.py` y `verify_camino_a2.py`:

1. **`R_leaky_full` sin lectura de prefijo de salida**: por construcción (`campaign_recurrent.py:139–140`), la memoria `leaky` solo recibe entradas exógenas `[u_t, u_{t−1}]` y no observa `prev`/`obs` durante el prefijo de inicialización, careciendo de observador de estado inicial.
2. **`R_narx_full` limitado a 2 retardos saturados**: solo accede a `tanh(prev)` y `tanh(prev2)` (`campaign_recurrent.py:132,142`), sin memoria lineal de orden alto ni múltiples retardos necesarios para modos subamortiguados de `36`/`12` estados.
3. **Cobertura de entrenamiento del `12,5 %` frente al `100 %` frecuencial**: Track 2 se entrenó sobre `2` ventanas de `512` pasos libres por registro (`1.024 / 8.192 = 12,5 %` de cada registro de entrenamiento en CubeSpec y GVT), mientras la planta lineal base de `QICN` y Track 1 se identificó en dominio frecuencial sobre el `100 %` de los registros de entrenamiento.
4. **L-BFGS-B directo sin calentamiento Adam**: a diferencia de Subfase C, en Subfase B `fit_seed` pasó directamente de inicialización Ridge a L-BFGS-B sobre recorridos de `512` pasos sin fase previa de Adam con recorte de gradiente.

En consecuencia, **el contraste empírico serio de Subfase B recae exclusivamente en Track 1 residual** (`R_R1_residual`, `R_R2_residual`, `R_R3_residual`), donde los tres rivales comparten la misma planta lineal identificada al `100 %` que `QICN` y efectivamente mejoran a las plantas lineales en ambas plataformas.

---

## 3. Subfase C · Bancos públicos de histéresis y no linealidad (`Camino 1B`)

### 3.0 Procedencia, versiones y licencias publicadas

Inspección verificada directamente sobre los archivos `.zip`, sus `README`/PDF internos y los metadatos de repositorio (`metadata-api.figshare.com.json`, `metadata-data.4tu.nl.json`, `metadata-api.datacite.org.json`):

| Banco | Archivo real (SHA-256) | Etiqueta de evidencia | Origen y autores | Versión / fechas internas | Licencia publicada |
| --- | --- | --- | --- | --- | --- |
| **EMPS** | `EMPS.zip` (`f0e575c2aba2cb1e236516eefb17674b7e1e4a28de6bfcdc5b5ad68193ef9f59`) | `retrospective_external_benchmark_uncertified` | `nonlinearbenchmark.org/benchmarks/emps` · A. Janot, M. Gautier y M. Brunot (ONERA Toulouse / LS2N Nantes; `EMPS_Description.pdf`, `README.txt`) | Sin versión ni DOI explícito; marcas de fecha internas `2015-01-28` a `2018-12-10` | **Sin licencia explícita publicada** (ni `LICENSE` ni cláusula en `README.txt` o `EMPS_Description.pdf`) |
| **Silverbox** | **`Silverbox.zip`** *(carpeta interna `SilverboxFiles/`; aclara la errata `SilverboxFiles.zip` en la adenda, mismo SHA-256)* (`2398dda503ac4c30f46c7a1ba09d8a8864d001cc71bbeb59f207a054cc592d8c`) | `retrospective_external_benchmark_uncertified` | `nonlinearbenchmark.org/benchmarks/silverbox` · Nota técnica Uppsala `2013-006-nc.pdf` (T. Wigren y J. Schoukens, 2013; `SilverboxFiles/README.txt`, `README.m`) | Sin versión ni DOI explícito; marcas de fecha internas `1999-02-11` (`Schroeder80mV.mat`) y `1999-02-12` (`SNLS80mV.mat`) a `2018-04-30` (`Schroeder80mV.csv`/`README`) | **Sin licencia explícita publicada** (ni `LICENSE` ni cláusula en `README.txt` o `README.m`) |
| **Bouc-Wen** *(simulador de terceros)* | `BoucWenFiles.zip` (`de16610a9011d1c246690f35eeda0b977e5598d11abb03acfada5c2548433580`, MD5 `70ce8bd23f5796f9cfa72206ec622cf9`) | `third_party_simulator_uncertified` | 4TU.ResearchData (`doi:10.4121/12967592.v1`) · J.-P. Noël (U. Liège) y M. Schoukens (VUB / TU Eindhoven); acompaña `BoucWenBenchmark.pdf` | **`v1`** (publicado `2020-09-21`, DataCite actualizado `2024-11-01`; archivos internos `2015-08-21` a `2017-09-15`, incl. `BoucWen_NewmarkIntegration.p`) | **`CC BY-SA 4.0`** (`Creative Commons Attribution Share Alike 4.0 International`, SPDX `cc-by-sa-4.0`, confirmada en los 3 JSON de metadatos) |

### 3.1 Presupuesto, arquitectura implementada y asimetrías declaradas

Presupuesto común exacto para los cuatro protagonistas SISO: **128 parámetros entrenables** (más 4 escalares de normalización de entrenamiento contados aparte) y **`≤ 1.024` operaciones por paso**:

- **`QICN_stop`** (128 parám., dim. estado 57): planta lineal Schur-estable de 3 bloques `2×2` (`6` estados) + **`46` *stops* bilaterales en avance (*feedforward*)** de radios positivos (`z_t = C_z x_t` proyectado sin realimentación de `m_t` hacia `x_{t+1}`) + `taps=4` retardos de entrada. Desglose exacto de operaciones/paso: `30` (planta `3 × 2×2`) + `59` (proyección sensor + incrementos *stop* `2·6 + 1 + 46`) + `116` (lectura `2·58`) = **`205` operaciones aritméticas escalares** (`ops_per_step`), más **`92` comparaciones de `jnp.clip` (`2 × 46` *stops*)** = **`297` operaciones totales por paso** (aún `<< 1.024`).
- **Asimetría de `equalize=True` en los rivales recurrentes**: para igualar exactamente los `128` parámetros entrenables en `make_specs()`, `rec_design(..., equalize=True)` rellenó los parámetros residuales con retardos FIR de entrada `taps`: **`R_gru` recibió `taps=26`** (`width=4`, dim. estado `33`, `264` ops aritméticas/paso + llamadas `sigmoid`/`tanh`), frente a **`taps=0` en `R_leaky`** (`width=9`, dim. `10`, `265` ops aritméticas/paso) y **`taps=0` en `R_narx`** (`width=21`, dim. `24`, `235` ops aritméticas/paso) y **`taps=4` en `QICN_stop`**.
- **Bases de menor complejidad declaradas aparte**: `LINEAR_SS` (ablación lineal exacta de `QICN_stop` sin *stops*, 30 parám., 54 ops/paso, dim. 10), `ARX(8,8)` (18 parám., 36 ops/paso) y `MEAN` (1 parám.).

Prefijo común `N=32`, recorrido puramente libre para `t ≥ 32`, adjuntos analíticos `≤ 5,05 × 10⁻¹³`, sellado `C-run/seal.json` (`cfc2c1d87b7bfbf97dd76b1a014ef97025db954d7e1e700ed89fc2818eaa32d0`) y reproducción determinista bit a bit. Como en Subfase B, los 5 ganchos `--control` embebidos en el runner congelado `verify_hysteresis.py` (`C-run/controls.json`) eran *stubs* tautológicos que **no** cuentan como evidencia de control negativo y han sido reemplazados por los 5 controles *end-to-end* reales de Subfase C en `verify_campaign_bc_controls.py` (§ 5.1). Fórmula fijada en la adenda: `NRMSE = RMSE / sd(y_train)`, `VR = 1 − MSE / var(y_test)`. Con una adquisición independiente por registro de prueba, el test bilateral de signos tiene `p = 1,0` (`DESCRIPTIVE_ONLY_SINGLE_ACQUISITION`).

### 3.2 Tabla 1 — Hardware físico real (`retrospective_external_benchmark_uncertified`)

| Banco físico (archivo, SHA-256) | Registro de prueba sellado (`muestras`, nota) | `QICN_stop` NRMSE (VR) | `R_gru` NRMSE (VR) | `R_leaky` NRMSE (VR) | `R_narx` NRMSE (VR) | `LINEAR_SS` NRMSE (VR) | `ARX` NRMSE (VR) | `MEAN` NRMSE | Veredicto crudo |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **EMPS** (`EMPS.zip`, `f0e575c2...`, fricción en lazo cerrado) | `DATA_EMPS_PULSES` (`24.809`, cambio a pulsos) | 1,22983 (−49,40 %) | 1,27201 (−59,82 %) | 1,16735 (−34,60 %) | 1,04694 (−8,27 %) | 0,73271 (46,97 %) | **0,65536 (57,58 %)** | 1,00813 | `RIVAL_MATCHES_OR_EXCEEDS_QICN` |
| **Silverbox** (`Silverbox.zip`, `2398dda5...`, circuito no lineal) | **Primario**: `Schroeder80mV [10584,11608)` (`992`, cambio de fase) | 0,58830 (67,59 %) | **0,16719 (97,38 %)** | 0,71216 (52,50 %) | 0,66148 (59,02 %) | 0,72878 (50,26 %) | 0,73312 (49,67 %) | 1,03336 | `RIVAL_MATCHES_OR_EXCEEDS_QICN` |
| **Silverbox** (diagnóstico de amplitud separado) | **Diagnóstico**: `SNLS80mV [0,40000)` (`39.968`, comparte adquisición con train) | 0,20204 (95,66 %) | **0,14347 (97,81 %)** | 0,64010 (56,43 %) | 0,60233 (61,42 %) | 0,25108 (93,30 %) | 0,25541 (93,06 %) | 0,96971 | `RIVAL_MATCHES_OR_EXCEEDS_QICN` |

### 3.3 Tabla 2 — Simulador de terceros estrictamente separado (`third_party_simulator_uncertified`)

> Esta tabla corresponde a datos simulados publicados por terceros y **no se mezcla ni agrega con hardware físico real**.

| Simulador (archivo, SHA-256) | Registro de prueba sellado (`muestras`) | `QICN_stop` NRMSE (VR) | `R_gru` NRMSE (VR) | `R_leaky` NRMSE (VR) | `R_narx` NRMSE (VR) | `LINEAR_SS` NRMSE (VR) | `ARX` NRMSE (VR) | `MEAN` NRMSE | Veredicto crudo |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| **Bouc-Wen 4TU** (`BoucWenFiles.zip`, `de16610a...`) | `sinesweep` (`152.968` pasos en lazo libre) | 0,20685 (95,56 %) | **0,06830 (99,52 %)** | 0,56594 (66,75 %) | 0,68313 (51,56 %) | 0,25486 (93,26 %) | 0,25321 (93,34 %) | 0,98149 | `RIVAL_MATCHES_OR_EXCEEDS_QICN` |

### 3.4 Diagnóstico exacto de validación *in-distribution* (`C-run/*/freeze.json`)

Las métricas de selección interna (antes de abrir ningún registro de prueba) revelan un diagnóstico crítico sobre **EMPS**:

| Banco (segmento de validación *in-distribution*) | `QICN_stop` NRMSE (VR) | `R_gru` NRMSE (VR) | `R_leaky` NRMSE (VR) | `R_narx` NRMSE (VR) | `LINEAR_SS` NRMSE (VR) | `ARX` NRMSE (VR) | `MEAN` NRMSE (VR) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **EMPS** (`DATA_EMPS [18000,24841)`, **sin pulsos**) | 0,89177 (**25,40 %**) | 1,11897 (**−17,46 %**) | 1,28080 (**−53,89 %**) | 1,08899 (**−11,25 %**) | **0,32907 (89,84 %)** | 0,56786 (**69,75 %**) | 1,04832 (−3,10 %) |
| **Silverbox** (`SNLS80mV [110592,131072)`) | 0,09064 (98,99 %) | **0,04958 (99,70 %)** | 0,58149 (58,42 %) | 0,51497 (67,39 %) | 0,11842 (98,28 %) | 0,11703 (98,32 %) | 0,90178 (−0,00 %) |
| **Bouc-Wen** (`multisine` último 25 %) | 0,20463 (95,22 %) | **0,10265 (98,80 %)** | 0,57217 (62,66 %) | 0,63558 (53,93 %) | 0,20889 (95,02 %) | 0,21058 (94,94 %) | 0,93643 (−0,02 %) |

En **EMPS**, `R_gru` (`−17,46 %`), `R_leaky` (`−53,89 %`) y `R_narx` (`−11,25 %`) **ya tenían VR negativa en validación *in-distribution* sin pulsos**, y `QICN_stop` alcanzaba apenas `25,40 %` frente a `89,84 %` de `LINEAR_SS` y `69,75 %` de `ARX`. Por tanto, el fracaso de los cuatro modelos no lineales de 128 parámetros en `DATA_EMPS_PULSES` **no puede atribuirse solo al cambio de señal a pulsos**: ya existía una dificultad severa de ajuste/generalización en recorrido libre de horizonte largo sobre la dinámica cuasi-integradora adquirida en lazo cerrado antes de introducir los pulsos.

### 3.5 Lectura científica comparada de las tres subfases

1. **Dónde aporta el banco de *stops* y dónde pierde**: en `Silverbox` y `Bouc-Wen`, `QICN_stop` (planta lineal Schur-estable de 6 estados + 46 *stops* bilaterales en avance) superó de forma consistente a su ablación lineal exacta `LINEAR_SS` (`+17,33` pp VR en Schroeder, `+2,36` pp en rampa SNLS, `+2,30` pp en Bouc-Wen) y venció con claridad a `R_leaky` y `R_narx`. Sin embargo, perdió ampliamente frente a `R_gru` de igual presupuesto (`0,167` vs `0,588` en Silverbox Schroeder; `0,068` vs `0,207` en Bouc-Wen), porque tanto el oscilador de Duffing (Silverbox) como Bouc-Wen poseen **realimentación no lineal en lazo cerrado** sobre la planta (presente en `R_gru`, además de sus `26` retardos FIR por `equalize=True`, pero ausente en el banco *stop* en avance de Subfase C). En contraste, en `F-16 GVT` y `CubeSpec FSM` (Subfase B), donde `QICN` sí acopla su puerto de memoria en lazo cerrado de Lur'e sobre la planta lineal identificada, `QICN` retuvo el menor NRMSE medio frente a los rivales residuales L-BFGS de Track 1 (`0,38303` vs `0,44286` en GVT `6/6`; `0,09725` vs `0,10111` en CubeSpec `6/9`).
2. **Dinámica cuasi-integradora en lazo cerrado (`EMPS`)**: ya en validación *in-distribution* sin pulsos, `R_gru`, `R_leaky` y `R_narx` obtuvieron VR negativa y `QICN_stop` cayó a `25,40 %` frente a `89,84 %` de `LINEAR_SS` y `69,75 %` de `ARX`; al pasar a `DATA_EMPS_PULSES`, los cuatro modelos de 128 parámetros degradaron a VR entre `−8 %` y `−60 %`, mientras las bases lineales de baja dimensión conservaron VR positiva (`57,6 %` y `47,0 %`).
3. **Identificación en simulador de alta ganancia (`Camino 2`)**: el aumento de ganancia endógena desde estado cero multiplicó por `38×` la brecha media de QICN sobre la GRU (`+0,04690` vs `+0,00122` en Opción 1), aplastó a los rivales contractivos y separó a la GRU en `R2`, pero el término de rango de muestra finita de Empirical Bernstein a `n=768` (`0,0460`) y la cercanía de la familia homotópica libre dejaron la adjudicación confirmatoria en `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` en `S`, mientras `C2` activó la parada serial registrada.

---

## 4. Cronología de gobernanza y Regla de Superación Documentada

### 4.1 Cronología de gobernanza (Subfase A vs Subfases B y C)

Se deja constancia exacta de la secuencia temporal de registro de cambios para evitar cualquier confusión retrospectiva:

- **Subfase A (`Camino 2`)**: todos los cambios metodológicos respecto a `PRERREGISTRO_ETAPA_0.md` (refinamiento TRF en `S`, proyección uniforme al canal `[0,1] V` y piloto de reemplazo disjunto) se redactaron y comprometieron en [`ADENDA_PREVIA_A_LAS_RESERVAS.md`](ADENDA_PREVIA_A_LAS_RESERVAS.md) (commits `ffbe8ef` y `1db3319`) **antes de abrir ninguna reserva de `A-run-01`**.
- **Subfases B (`Camino A2`) y C (`Histéresis`)**: los ajustes arquitectónicos y de optimización implementados en el commit `a2aa43b` (criterio `effective_optimization_met` y 2 ventanas de `512` pasos en B; planta Schur-estable de 3 bloques `2×2` + 46 *stops* en avance + `LINEAR_SS`, lector CSV `V1/V2`, ventanas adaptadas por periodo en train y optimizador de dos etapas Adam→L-BFGS en C) **se sellaron criptográficamente en `B-run/*/freeze.json`, `B-run/seal.json`, `C-run/*/freeze.json` y `C-run/seal.json` antes de acceder o puntuar ningún registro de prueba (`held()`)**, pero **se documentaron a posteriori en la tabla de `Regla de Superación Documentada` siguiente sin una adenda previa comprometida antes del sellado**. Esta desviación procedimental queda registrada explícitamente y refuerza el alcance estrictamente descriptivo/retrospectivo (`retrospective_*_uncertified` y `third_party_simulator_uncertified`) de B y C.

### 4.2 Tabla de Regla de Superación Documentada

| Cambio aplicado | Justificación comprobable | Equidad conservada | Límite residual |
| --- | --- | --- | --- |
| Refinamiento TRF + proyección uniforme `[0,1] V` en Subfase A *(con adenda previa)* | Resolvió `BLOCKED_WEAK_MEMORY_RIVAL` de `GRU_WITH_PREVIOUS_SENSOR` en `S` y `BLOCKED_OUT_OF_FROZEN_SUPPORT` antes de abrir reservas, reduciendo o igualando el error de todo modelo sobre `y ∈ [0,1]`. | Mismo algoritmo y proyección para todas las familias; se conservan extremos y conteos originales previos a la proyección. | Mínimos locales de TRF; pérdida de información de excursión latente fuera de `[0,1]`. |
| L-BFGS-B de 500 pasos + 2 ventanas largas de 512 + criterio `effective_optimization_met` en Subfase B *(sellado pre-test, documentado a posteriori)* | Supera el estancamiento de 12 épocas Adam de Camino A en Track 1 residual y evita falsos rechazos si L-BFGS converge con `‖g‖ ≤ 10⁻⁷`. | Idéntica partición `train/val`, ventanas y presupuesto de pasos para los 6 rivales (Track 1 y Track 2); todo estancamiento (1/36) queda auditado. | Track 2 queda débil (`12,5 %` de datos, sin Adam previo, limitaciones en `leaky`/`narx`, § 2.3); pruebas retrospectivas `n=9` y `n=6`. |
| Planta Schur-estable de 3 bloques `2×2` (`6` estados) + `46` *stops* bilaterales en avance + ablación `LINEAR_SS` en Subfase C *(sellado pre-test, documentado a posteriori)* | Un polo real de orden 1 no representa resonancias subamortiguadas (Silverbox/Bouc-Wen) ni cuasi-integradores (EMPS); bloques de rotación con `ρ < 0,99995` certifican estabilidad Schur en norma euclídea. | Presupuesto idéntico `128/128` parám. y `≤ 297/1.024` ops totales/paso (`205` aritm. + `92` `clip` en `QICN_stop`); `LINEAR_SS` aísla el efecto de los *stops*. | Banco *stop* en avance (sin realimentación de `m` a `x`) pierde frente a `R_gru` en lazo cerrado; `equalize=True` asigna `taps=26` a `R_gru` vs `0` en `R_leaky`/`R_narx` y `4` en `QICN_stop`. |
| Lector CSV por nombre de columna `V1/V2`, ventanas adaptadas por ciclo en train y optimizador uniforme Adam-con-recorte → L-BFGS-B en Subfase C *(sellado pre-test, documentado a posteriori)* | Corrigió la falla de columnas `Ovld2/Ovld1` + comas finales en `Schroeder80mV.csv`, cubrió ciclos de ~5.833 muestras en `EMPS` (`horizon=2048`) y eliminó explosiones de gradiente `ABNORMAL` de `R_gru` antes de tocar cualquier test. | Mismo optimizador de dos etapas (`250` Adam + `300` L-BFGS) y mismas ventanas de entrenamiento para las 5 familias entrenadas. | En `EMPS`, los 4 modelos no lineales de 128 parám. fallan ya en validación *in-distribution* sin pulsos (§ 3.4) y en prueba con pulsos frente a `ARX` y `LINEAR_SS`. |
| Wrapper dedicado `verify_conservation_camino2.cjs` sin modificar `conservation.cjs` | `conservation.cjs` forma parte del inventario `SHA256_PRE.json` (`420` rutas); delegar en `verifyConservation(snapshot)` preserva intacta su huella histórica. | Conserva sin alteración `conservation.cjs` (`1B`, `--camino-a`, `--opcion1`) y valida las 420 rutas de esta campaña. | Requiere invocar el script dedicado (`npm run verify:conservation:camino2`). |
| Módulo dedicado `verify_campaign_bc_controls.py` (`npm run verify:camino2:controls`) + `requirements-camino2.txt` *(remediación de auditoría)* | Reemplaza los 10 *stubs* tautológicos de `verify_camino_a2.py` y `verify_hysteresis.py` por 10 controles *end-to-end* reales sobre las funciones de producción sin alterar un solo byte de los 32 programas sellados en `A-run-01`, `B-run` y `C-run`. | Ejecuta cada control en subproceso aislado con entradas perturbadas y verifica código `2` + veredicto crudo exacto; conserva `32/32` paridad SHA-256 histórica. | Los ganchos `--control` heredados dentro de `verify_camino_a2.py` y `verify_hysteresis.py` siguen siendo *stubs* inactivos de archivo; la suite autoritativa es `verify:camino2:controls`. |

---

## 5. Controles negativos *end-to-end* reales, portabilidad, verificación aislada y conservación SHA-256

### 5.1 Controles negativos *end-to-end* reales de Subfases B y C (corrección de cobertura ilusoria)

Durante `B-run` y `C-run`, los ganchos `--control` internos de `verify_camino_a2.py` (`882bbd2f...`, `B-run/controls.json`) y `verify_hysteresis.py` (`2398238a...`, `C-run/controls.json`) ejecutaban comprobaciones tautológicas (p. ej. `"a"*64 == "b"*64`, `"100mV_R1" == "200mV_R1"`, `1e-4 >= 2e-9`) y **no acreditan cobertura real de las compuertas de producción**. Para eliminar esa cobertura ilusoria manteniendo **100 % de paridad SHA-256 (`32/32`)** entre el repositorio y los `freeze.json` congelados de `A-run-01` (6), `B-run` (7×2) y `C-run` (4×3), se creó la suite dedicada **`scripts/paso4b/verify_campaign_bc_controls.py`** (SHA-256 `9a58b572b2d878b638efe8b7f5e82460fd2cfc6ff04f86be652eeec24872f82b`, invocada vía `npm run verify:camino2:controls -- --output <dir_aislado>`), que ejecuta cada uno de los 10 controles en su propio subproceso y directorio aislado sobre las funciones reales congeladas de producción:

| Control | Subfase | Funciones reales de producción invocadas | Perturbación inyectada | Código | Veredicto crudo exacto (`stderr`) |
| --- | :---: | --- | --- | ---: | --- |
| `a2_budget` | B | `campaign_recurrent.design` + `verify_camino_a2.prepare` (línea 170) | Presupuesto `24 < 50` en `design("gru",3,3,24,2)` y planta `nx=13` (`252 > 226` en `R_R1_residual`) | `2` | `BLOCKED_MEMORY_RIVAL_BUDGET {'model': 'R_R1_residual', 'params': 252}` |
| `a2_leak` | B | `assert_partition` vía `roster()` + `verify_camino_a2.score` completo (invarianza frente a mutación futura `y[n:]` en los 6 modelos Track 1 + Track 2) + `verify_camino_a2.score` (línea 293) | ID de entrenamiento inyectado en `BLIND_TEST_FILES`; mutación futura `-y[8:]+999` pasada dentro de `Block.y` a `score()` (0 bits fugados en `prediction_sha256` mientras NRMSE salta `>100×`); bloque `GVT_TAMPERED_ID ≠ GVT_EXPECTED_00` en `score()` | `2` | `BLOCKED_HOLDOUT_LEAK_OR_TEACHER_FORCING None` |
| `a2_steps` | B | `campaign_recurrent.fit_seed(..., minimum=200, maximum=12)` (3 semillas reales) + `verify_camino_a2.prepare` (línea 187) | 3 corridas L-BFGS-B reales cortadas en `≤ 12` pasos sin convergencia exacta (`effective_optimization_met=False`) | `2` | `BLOCKED_INSUFFICIENT_EFFECTIVE_OPTIMIZATION R_gru_full` |
| `a2_adjoint` | B (+C) | `campaign_recurrent.check_gradient` (`gru`/`leaky`/`narx`) + `campaign_hysteresis_models.check_stop_plant_gradient` (`QICN_stop`/`LINEAR_SS`) + `campaign_residual.check_gradient` (`R1`/`R2`/`R3`) | Verificación positiva `< 2e-9` en las 8 arquitecturas seguida de error `+1e-4` en coordenada `0` del gradiente analítico frente a diferencias finitas reales y `historical_objective` | `2` | `BLOCKED_ADJOINT R1 0.0001000000000000001` |
| `a2_replay` | B | `verify_camino_a2.prepare` (líneas 183–184) + `verify_camino_a2.score` (línea 318 `persist` y línea 290 `freeze_sha256`) | Semillas cacheadas con `inputs`, `spec` y `adjoint_error=1e-4` alterados; replay idéntico positivo seguido de alteración de `block-00.json` en `score()`; alteración de 1 peso en `freeze.json` tras sellado | `2` | `BLOCKED_CAMINO_A2_REPLAY None` |
| `hyst_budget` | C | `campaign_hysteresis_models.make_specs` + `verify_hysteresis.prepare` (línea 172, `TRAINABLE_BUDGET=128` intacto) | Techo reducido en `make_specs()`; en `prepare()` sin alterar constantes: `R_gru` (`width=5`, `142 > 128`) y `QICN_stop` (`stops=50`, `136 > 128`) | `2` | `BLOCKED_HYSTERESIS_BUDGET {... 'trainable_parameters': 136 ...}` |
| `hyst_ops` | C | `campaign_hysteresis_models.make_specs` + `verify_hysteresis.prepare` (línea 173, `TRAINABLE_BUDGET=128` y `OPS_BUDGET=1024` intactos) | Techo reducido en `make_specs()`; en `prepare()` sin alterar constantes: `OverOpsStopPlantSpec` (`128 ≤ 128` pasa línea 172 y `1025 > 1024` falla línea 173) | `2` | `BLOCKED_HYSTERESIS_OPS_BUDGET {... 'trainable_parameters': 128, ..., 'ops_per_step': 1025}` |
| `hyst_sha256` | C | `campaign_hysteresis_data.load` + `verify_hysteresis.prepare` (línea 111 `load_benchmark`) | Archivo `EMPS.zip` manipulado contra el SHA-256 congelado real `f0e575c2...` | `2` | `BLOCKED_EXTERNAL_DATA_SHA256` |
| `hyst_label` | C | `verify_hysteresis.main` completo (`make_specs` → `check_all_gradients` → `prepare` → `seal` → `score` → línea 364) | Inclusión ilegal del simulador `BoucWen` en `HARDWARE_CASES` junto a `SIMULATOR_CASES=("BoucWen",)`; verifica además que no se emite `scores.json` mezclado y que persisten etiquetas separadas en `scored-00.json` | `2` | `BLOCKED_SIMULATOR_MIXED_WITH_HARDWARE None` |
| `hyst_replay` | C | `verify_hysteresis.prepare` (línea 190) + `verify_hysteresis.score` (invarianza frente a mutación futura `y_te[32:]`, línea 279 `persist` y línea 234 `freeze_sha256`) | Semillas con `inputs`, `spec` y `adjoint_error=1e-4` alterados; replay idéntico positivo + mutación futura `-y_te[32:]+999` en `score()` (0 bits fugados en `prediction_sha256`); alteración de `scored-00.json` y de 1 peso en `EMPS/freeze.json` | `2` | `BLOCKED_HYSTERESIS_REPLAY None` |

Pruebas adicionales de frontera de CLI sobre `verify_campaign_bc_controls.py` (todas código `2`): omisión de `--output` → `BLOCKED_OUTPUT_REQUIRED`; ruta de salida dentro del repositorio o raíz del repositorio → `BLOCKED_OUTPUT_INSIDE_REPOSITORY` (sin crear carpeta); ruta de salida apuntando a un archivo existente → `BLOCKED_OUTPUT_NOT_DIRECTORY`; invocación con Python de sistema sin `scipy`/`jax` → `BLOCKED_PYTHON_ENV` referenciando `scripts/paso4b/requirements-camino2.txt`. Repetición determinista completa vía `npm run verify:camino2:controls -- --output <dir_aislado>` (`exit=0`, `controls-e2e-summary.json`, `controls-e2e-primary.log` y `controls-e2e-replay.log` idénticos bit a bit):

- `controls-e2e-audit/controls-e2e-summary.json` SHA-256: `b7e9be8f9f61517cbe309c846a3b58fe8fbb44b64c31bb0ab6489fb22ce7770c`
- `controls-e2e-audit/controls-e2e-primary.log` y `controls-e2e-replay.log` SHA-256 (idénticos): `bb4f1654eb13f0f630d2fa7e18a3c9cd44aea8bd087795c5c7ee2abb344f9e44`

### 5.2 Portabilidad y requisitos de entorno

- **Dependencias Python (`rigid-identity-framework/scripts/paso4b/requirements-camino2.txt`, SHA-256 `f303f471d35013709c884d70f9494901039a791f4486956593370dcb91343701`)**: declara de forma portable `numpy>=2.0.0`, `scipy>=1.13.0` y `jax>=0.4.30` (entorno verificado en Python 3.11 CPU 64-bit: `numpy==2.2.6`, `scipy==1.15.3`, `jax==0.10.2`, `jaxlib==0.10.2`). Los scripts `npm run verify:camino2`, `npm run verify:camino2:audit` (`numpy`+`scipy`), `npm run verify:camino-a2`, `npm run verify:hysteresis` y `npm run verify:camino2:controls` requieren ejecutarse con dicho entorno virtual activo en `PATH`, mientras el Python estándar con solo `numpy` sigue bastando para `verify:v1` (`verify:math`, `verify:prose`, `verify:lean:coverage`).
- **Fines de línea LF para `verify:opcion1`**: reproducir `npm run verify:opcion1` contra fits previamente preparados requiere un clon o checkout con fin de línea LF (`git clone -c core.autocrlf=false`), evitando discrepancias CRLF/LF en los SHA-256 de programas verificados.

### 5.3 Verificación aislada, Lean 4 `v2`, veredictos preservados y conservación SHA-256

Todas las compuertas se ejecutaron en copia aislada byte a byte fuera del repositorio con `QICN_GOVERNANCE_BLINDED=true`, `OPENBLAS_NUM_THREADS=1` y preservación intacta del árbol de trabajo:

| Compuerta | Código | Veredicto / alcance | SHA-256 del log |
| --- | ---: | --- | --- |
| `verify_conservation_camino2.cjs` (copia fresca post-remediación) | 0 | `PRESERVATION_SHA256_EXACT` (`420` rutas únicas, `13` evaluadores, `3` manifiestos 4A) | `c29af3de5a1a8e7ebac16e9cbb304008e38dbb79df3dfb28850466ea13e32694` |
| `npm run verify:camino2:controls` (10 controles *end-to-end* reales B+C + replay idéntico) | 0 | `PASS` (`10/10` controles reales código `2`, paridad `32/32` programas congelados) | `bb4f1654eb13f0f630d2fa7e18a3c9cd44aea8bd087795c5c7ee2abb344f9e44` |
| `scripts/verify-canonical-integrity.cjs` (aislada post-remediación) | 0 | PASS | `49a5120e3f67f02f562264acb89688214adf602bb6e9181459b8059bec4b95e6` |
| `scripts/verify-claim-registry.cjs` (aislada post-remediación) | 0 | PASS | `c1092fd86b83698f6378e9b3b9bfd0ebfaa895d7d5de00165d8dd15c0e1ec2c9` |
| `scripts/verify-canonical-release.cjs` (aislada post-remediación) | 0 | PASS | `11484a40dfa32eadf186ff891dbff9e5d551f383cb668592b04cccf689402031` |
| `npm run test:hygiene` (aislada post-remediación) | 0 | PASS (`3/3` controles negativos de higiene) | `0abbfcbf29a5721ef74b2800510b60d81e77bfa6d1db930af0d983dce83252ec` |
| `npm run verify:hygiene` (aislada post-remediación) | 0 | PASS (`205` archivos portables, `0` errores, cero rutas locales) | `6f6b7867667ffb3db05358a9bd4e601347d4b5058550b88764b90fb70cf7576b` |
| `npm run verify:v1` (aislada post-remediación: release 6/6, Node 9/9, math 38/38, prose, lean:coverage, hygiene) | 0 | PASS (`external_support_certified=false`) | `1c4ea44083d3d2e74c62848a82b2bf654853f8e8cdfa5b28509b4fbf21e6594d` |
| `npm run verify:v2` (banco v2 + Lean 4.31.0 WSL2, `c83d770`, sin cambios en `lean/` ni `v2/`) | 0 | `{"lean_audited":59,"extra_axioms":0,"external_support_certified":false}` | `511e43b0fd170413e88e89ebdf74076a098a388463bf9febf26ad328bea6ac04` |
| `npm run verify:paso4b` (`c83d770`, sin cambios en scripts 4B) | 0 | PASS (24/24 controles) | `d699a4c4afdcb04ef3cf26826439ad927f549ef10ac354b76be5732e5d97dec9` |
| `npm run verify:memory-rival` (`c83d770`, sin cambios en scripts 1B) | 0 | PASS (27/27 controles) | `840baad5630a5f3dfd5e59becf770627693d054695283e2541cc1f416d754607` |
| `npm run verify:camino-a` (`c83d770`, sin cambios en scripts Camino A) | 0 | PASS (5/5 controles) | `11f210469de7f250ea7a49c6bc445cb639661dd7af9db5750c86e8f7fccfa45d` |
| `npm run verify:opcion1` (clon LF `-c core.autocrlf=false` con fits preparados, `c83d770`) | 0 | PASS (`6/6` controles código `2`, `81` archivos reproducidos) | `c17ae7bd292e9dad896d61f8f997caa490f1529b3280e56fe90cf0800e669f13` |
| `camino2_replay.py` sobre `A-run-01` (`6/6` programas congelados inalterados) | 2 | `BLOCKED_SERIAL_DEPENDENCE` (reproducción byte a byte de `S/C1/C2` y alarma `D2` en `C2`; `5` controles código `2`) | `ca52868b0e1d5e7fac3e134324485897b2a401742c9604cb3da44c5b50d4af8b` |
| `verify_camino_a2.py` corrida `B-run` (`14/14` programas congelados inalterados) | 0 | `QICN_LOWER_MEAN_NRMSE_DESCRIPTIVE` (replay bit a bit en CubeSpec y GVT; controles reales en `verify:camino2:controls`; `--self-test` archivado `0ed9860a...` no acredita controles) | `B-run/scores.json` `dd9b94adefd890356fe1d668eaf1319467dd2e5f3f88e4d0c8a12c5eec6ed0cb` |
| `verify_hysteresis.py` corrida `C-run` (`12/12` programas congelados inalterados) | 0 | `RIVAL_MATCHES_OR_EXCEEDS_QICN` (replay bit a bit en EMPS, Silverbox y Bouc-Wen; controles reales en `verify:camino2:controls`; `--self-test` archivado `6bab368c...` no acredita controles) | `C-run/scores.json` `43980628e7bb976c862a07c48aaa60285d4ba0770a06753dd84700249e4e3b37` |

Veredictos históricos preservados sin alteración: `v25`/`v26` `INTERNAL_DIAGNOSTIC_PASS_SYNTHETIC_ONLY`, `v27`/`v28`/`v30` `BLOCKED_MULTIPLE_GATES`, `v31`/`v34` `BLOCKED_FOUNDATION_FIRST_GATES`; todos con `external_support_certified=false`.

### Huellas SHA-256 de artefactos principales de campaña y remediación

| Artefacto | SHA-256 |
| --- | --- |
| `A-run-01/pre-reserve/freeze.json` | `8723145c20872518450835591c7a9678b78b5ecad5cb4ac9a085a05adbd591f0` |
| `A-run-01/primary/S/result.json` | `150041b7d49dcf9fe51ceceda867c0ea1eb324b7bb3916599aabbafcf7965ca8` |
| `A-run-01/primary/C1/result.json` | `273e23ec2ed37fd40ca817f7af6d972271650b19f2dd1f92b5decfab782a14a6` |
| `A-audit-01/audit.json` | `90ba470f50aa7ebd5e251208402472619aa21356e6047aba2d14b5de2cc52235` |
| `A-c2-serial-diagnostic.json` | `03709fdbc11e14afc129a83d9380b50230b037ec4dd3838e44412b61853dc61f` |
| `B-run/seal.json` | `e37f90f6ef04616b91354e0ff3c3d1a9529e6b6c6eccf779f076cdf38b41e60c` |
| `B-run/scores.json` | `dd9b94adefd890356fe1d668eaf1319467dd2e5f3f88e4d0c8a12c5eec6ed0cb` |
| `B-run/controls.json` *(stubs históricos, reemplazados por § 5.1)* | `4cc015a9bf95056473bce801f8d0e3b774fdb08e5d2d0eaa3e674e6d60136c46` |
| `C-run/seal.json` | `cfc2c1d87b7bfbf97dd76b1a014ef97025db954d7e1e700ed89fc2818eaa32d0` |
| `C-run/scores.json` | `43980628e7bb976c862a07c48aaa60285d4ba0770a06753dd84700249e4e3b37` |
| `C-run/controls.json` *(stubs históricos, reemplazados por § 5.1)* | `696016bb7d3fdb138be602e0f8be4787e5fc837ee1085605acb57532d89637fc` |
| `C-run/adjoints.json` | `edcf2d4143a45c638e3e9343275765f70d27dd6049409b319f0ecc7c61f370a3` |
| `controls-e2e-audit/controls-e2e-summary.json` *(10 controles reales B+C)* | `b7e9be8f9f61517cbe309c846a3b58fe8fbb44b64c31bb0ab6489fb22ce7770c` |
| `scripts/paso4b/verify_campaign_bc_controls.py` | `9a58b572b2d878b638efe8b7f5e82460fd2cfc6ff04f86be652eeec24872f82b` |
| `scripts/paso4b/requirements-camino2.txt` | `f303f471d35013709c884d70f9494901039a791f4486956593370dcb91343701` |

## 6. Deuda y riesgos residuales

1. La validación prospectiva física independiente con adquisiciones múltiples, calibración instrumental y custodia por terceros sigue abierta (`external_support_certified=false`, `external_holdout_used=false`).
2. En Subfase A (`Camino 2`), la corrida oficial primaria `A-run-01` permanece bloqueada en `C2` por alarma serial aleatoria propagada vía `corr(scales, D2_delta) = −0,9825` (`p=0,004`), y `S` mantiene `NO_DISTINCTIVE_ADVANTAGE_OVER_TRAINED_CLOSED_LOOP_RIVAL` por el piso de rango de Bernstein en `n=768` y el comparador homotópico libre.
3. En Subfase B (`Camino A2`), las conclusiones son descriptivas y retrospectivas sobre muestras finitas (`n=9` en CubeSpec, `n=6` en F-16 GVT), sin separación estadística frente a `R_R3_residual` en CubeSpec (`p_bilat=0,0977`), y Track 2 autónomo no constituyó un rival fuerte (§ 2.3).
4. En Subfase C (`Camino 1B`), el banco *stop* bilateral en avance perdió frente a `R_gru` en `Silverbox` y `Bouc-Wen` (con `equalize=True` otorgando `taps=26` a `R_gru`) y falló ya en validación *in-distribution* de `EMPS` (`25,4 %` VR vs `89,8 %` `LINEAR_SS`, con VR negativa en los tres rivales recurrentes); extender QICN a un banco de *stops* con realimentación en lazo cerrado certificada por pequeña ganancia es un candidato natural para una campaña futura prerregistrada.
5. En gobernanza y licenciamiento: los ajustes de B y C se sellaron pre-test pero carecieron de adenda previa comprometida (§ 4.1); además `EMPS.zip` y `Silverbox.zip` carecen de licencia explícita publicada (§ 3.0), por lo que nunca se incorporan al repositorio (solo se referencian por origen y SHA-256).
