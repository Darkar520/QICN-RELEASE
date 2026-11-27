"use strict";

const RIDGE = 1e-8;

// x[t] = a*x[t-1] + b*u[t]. Fit on centered trajectories with teacher forcing.
// Rollout at acquisition uses only the frozen drive and its own predicted state.
function fitScalarArx(blocks) {
  let xx = RIDGE;
  let uu = RIDGE;
  let xu = 0;
  let xy = 0;
  let uy = 0;
  for (const { serial, drive } of blocks) {
    if (serial.length !== drive.length || serial.length < 2) throw new RangeError("ARX calibration alignment");
    for (let t = 1; t < serial.length; t++) {
      const x = serial[t - 1] - 0.5;
      const y = serial[t] - 0.5;
      const u = drive[t];
      xx += x * x;
      uu += u * u;
      xu += x * u;
      xy += x * y;
      uy += u * y;
    }
  }
  const det = xx * uu - xu * xu;
  const a = (uu * xy - xu * uy) / det;
  const b = (xx * uy - xu * xy) / det;
  if (!Number.isFinite(a) || Math.abs(a) >= 1 || !Number.isFinite(b)) throw new RangeError("Unstable ARX calibration");
  return { a, b, ridge: RIDGE };
}

function forecastScalarArx({ a, b }, drive) {
  let state = 0;
  return drive.map(input => {
    state = a * state + b * input;
    return Math.max(0, Math.min(1, 0.5 + state));
  });
}

module.exports = { fitScalarArx, forecastScalarArx };
