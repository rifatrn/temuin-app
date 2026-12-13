/**
 * Error yang pesannya aman ditampilkan ke pengguna.
 * `status` dipakai nanti oleh REST API sebagai kode HTTP.
 */
export class AppError extends Error {
  constructor(status, message, code = 'error') {
    super(message);
    this.name = 'AppError';
    this.status = status;
    this.code = code;
  }

  static badRequest(message, code = 'bad_request') { return new AppError(400, message, code); }
  static unauthorized(message = 'Silakan masuk dulu.') { return new AppError(401, message, 'unauthorized'); }
  static forbidden(message = 'Kamu tidak punya akses untuk ini.') { return new AppError(403, message, 'forbidden'); }
  static notFound(message = 'Data tidak ditemukan.') { return new AppError(404, message, 'not_found'); }
  static conflict(message, code = 'conflict') { return new AppError(409, message, code); }
}
