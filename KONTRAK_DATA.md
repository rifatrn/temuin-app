# Kontrak Data TemuIn (hasil Fase 0)

Satu sumber kebenaran untuk nama field, status, dan aturan akses.
Ubah dokumen ini SEBELUM mengubah kode.

## Enum (string di Firestore, lihat lib/core/constants/enums.dart)
- type: `lost` | `found`
- reportStatus: `active` | `under_claim` | `return_process` | `completed` | `closed`
- claimStatus: `pending` | `need_more_info` | `approved` | `rejected` | `completed` | `cancelled`
- verificationStatus: `unverified` | `verified`
- preference: `searching` | `finding` | `both`
- category: `wallet` `phone` `bag` `keys` `id_card` `clothing` `stationery` `other`

## Koleksi

### users/{uid}  (Fase 1, sudah dibuat)
uid, displayName, email, faculty?, preference, verificationStatus, createdAt

### reports/{reportId}  (Fase 2)
type, reporterId, reporterName, title, category, description (PUBLIK, tanpa ciri unik),
locationText, eventDate, photoUrls[], status, claimCount, searchKeywords[],
createdAt, updatedAt

### reports/{reportId}/private/verification  (Fase 2)  -- hanya pelapor yang boleh baca
secretHints (ciri khusus yang hanya diketahui pemilik asli), notes?

### claims/{claimId}  (Fase 4)
reportId, reportOwnerId (penemu), claimantId, claimantName, status,
answers (jawaban ciri khusus), evidencePhotoUrls[], rejectReason?,
ownerConfirmedAt?, finderConfirmedAt?, createdAt, updatedAt

### chats/{claimId}/messages/{messageId}  (Fase 5)
senderId, text?, imageUrl?, createdAt
chats/{claimId}: participantIds[2], lastMessage, lastMessageAt, archived

### notifications/{id}  (Fase 6)
userId, type, refId, read, createdAt

## Aturan akses ringkas
| Aksi | Siapa |
|---|---|
| Baca laporan publik | semua user login |
| Buat laporan / klaim | user login + terverifikasi |
| Baca private/verification | hanya reporterId |
| Setujui / tolak klaim | hanya reportOwnerId |
| Baca / kirim chat | hanya 2 peserta klaim |
| Klaim -> completed | hanya setelah ownerConfirmedAt DAN finderConfirmedAt terisi |
| Klaim pada laporan `lost` / `closed` | ditolak |

## Keputusan yang masih terbuka
- Domain email / metode verifikasi mahasiswa UNESA (isi `AppConfig.allowedEmailDomains` setelah dikonfirmasi).
- Kebijakan user belum terverifikasi: saat ini hanya boleh melihat, tidak boleh membuat laporan / klaim.
