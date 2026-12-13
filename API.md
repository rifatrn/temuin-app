# TemuIn REST API

Alamat dasar (lokal): `http://localhost:3000`
Semua endpoint di bawah `/api`. Format data: JSON (kecuali unggah foto: multipart).

## Aturan umum
- **Login:** kirim header `Authorization: Bearer <token>` (token didapat dari register/login).
  Semua endpoint wajib login, kecuali `POST /api/auth/register` dan `POST /api/auth/login`.
- **Bentuk error seragam:**
  `{ "error": { "code": "forbidden", "message": "Hanya penemu yang bisa menyetujui klaim." } }`
- **Kode status:** 200 berhasil, 201 dibuat, 400 data tidak valid, 401 belum login/sesi habis,
  403 tidak punya hak, 404 tidak ditemukan, 409 bentrok dengan status saat ini,
  413 berkas terlalu besar, 429 terlalu banyak permintaan.
- **Daftar** dikembalikan sebagai `{ "items": [...] }`.
- **Foto** disimpan sebagai path relatif `uploads/<uuid>.jpg`. Alamat lengkap = alamat dasar + `/` + path.
- Waktu memakai format ISO 8601 (UTC). Tanggal kejadian: `YYYY-MM-DD`.

## Akun
| Metode | Alamat | Body | Hasil |
|---|---|---|---|
| POST | /api/auth/register | `{ name, email, password, preference? }` | 201 `{ user, token }` |
| POST | /api/auth/login | `{ email, password }` | 200 `{ user, token }` |
| GET | /api/me | - | `{ user }` |
| PATCH | /api/me | `{ preference }` (`searching`/`finding`/`both`) | `{ user }` |

Hanya email `@mhs.unesa.ac.id` yang diterima. Password minimal 8 karakter.
Register/login dibatasi 30 percobaan per 15 menit per alamat IP.

## Foto
| Metode | Alamat | Body | Hasil |
|---|---|---|---|
| POST | /api/uploads | multipart, field `file` (JPG/PNG/WebP, maks 5 MB) | 201 `{ path }` |
| GET | /uploads/<uuid>.<ext> | - | gambar |

## Laporan
| Metode | Alamat | Keterangan |
|---|---|---|
| GET | /api/reports | Query: `q, type, category, withinDays, onlyActive, newestFirst, limit, offset` |
| GET | /api/reports/mine | Laporan saya (termasuk `secretHints`) |
| POST | /api/reports | Buat laporan |
| GET | /api/reports/:id | Detail. `secretHints` hanya muncul untuk pelapor |
| POST | /api/reports/:id/close | Tutup laporan (khusus pelapor) |
| GET | /api/reports/:id/claims | Klaim yang masuk (khusus pelapor) |
| POST | /api/reports/:id/claims | Ajukan klaim (hanya laporan `found`) |

Body buat laporan:
```json
{
  "type": "found",
  "title": "Dompet kulit cokelat",
  "category": "wallet",
  "description": "Ditemukan di bangku dekat rak buku.",
  "location": "Perpustakaan",
  "eventDate": "2026-12-01",
  "keptAt": "Dititipkan di meja layanan",
  "secretHints": "Ada foto kucing oranye di dalam dompet",
  "photoPaths": ["uploads/<uuid>.jpg"]
}
```
`secretHints` wajib untuk `found`. `category`: wallet, phone, bag, keys, id_card, clothing, stationery, other.

Body ajukan klaim:
```json
{ "answers": "Ada foto kucing oranye dan kartu member", "whenWhere": "Selasa sore di perpustakaan", "evidencePaths": [] }
```

## Klaim dan chat
| Metode | Alamat | Body | Siapa |
|---|---|---|---|
| GET | /api/claims/mine | - | pengklaim |
| GET | /api/claims/incoming | - | penemu |
| GET | /api/claims/:id | - | peserta klaim |
| POST | /api/claims/:id/request-info | `{ message }` | penemu |
| POST | /api/claims/:id/extra-info | `{ text }` | pengklaim |
| POST | /api/claims/:id/approve | - | penemu |
| POST | /api/claims/:id/reject | `{ reason }` | penemu |
| POST | /api/claims/:id/cancel | - | pengklaim |
| POST | /api/claims/:id/confirm-handover | - | kedua pihak |
| GET | /api/claims/:id/messages | - | peserta. `{ archived, items }` |
| POST | /api/claims/:id/messages | `{ text?, imagePath? }` | peserta (hanya saat `approved`) |

Status klaim: `pending`, `need_more_info`, `approved`, `rejected`, `completed`, `cancelled`.
Status laporan: `active`, `under_claim`, `return_process`, `completed`, `closed`.

## Notifikasi
| Metode | Alamat | Hasil |
|---|---|---|
| GET | /api/notifications | `{ items, unread }` |
| POST | /api/notifications/read-all | `{ ok: true }` |

Setiap notifikasi punya `route` (mis. `/claims/<id>`) yang sama dengan rute di aplikasi Flutter.
