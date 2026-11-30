/// Remove binary arithmetic residue while preserving two monetary decimals.
/// Business rounding (e.g. to Rp500) must be applied separately afterwards.
double normalizeMoney(num value) => (value * 100).round() / 100;
