/** Bungkus handler async agar error otomatis diteruskan ke penanganan error. */
export const wrap = (fn) => (req, res, next) =>
  Promise.resolve(fn(req, res, next)).catch(next);

/** Parameter query "true"/"false" -> boolean, atau undefined bila tidak dikirim. */
export function boolParam(value) {
  if (value === undefined) return undefined;
  const v = String(value).toLowerCase();
  return !(v === 'false' || v === '0');
}
