// Nilai-nilai ini HARUS sama dengan enum di aplikasi Flutter
// (lib/core/constants/enums.dart) dan CHECK di db/schema.sql.

export const REPORT_TYPES = ['lost', 'found'];

export const REPORT_STATUS = {
  ACTIVE: 'active',
  UNDER_CLAIM: 'under_claim',
  RETURN_PROCESS: 'return_process',
  COMPLETED: 'completed',
  CLOSED: 'closed',
};

export const CLAIM_STATUS = {
  PENDING: 'pending',
  NEED_MORE_INFO: 'need_more_info',
  APPROVED: 'approved',
  REJECTED: 'rejected',
  COMPLETED: 'completed',
  CANCELLED: 'cancelled',
};

export const PREFERENCES = ['searching', 'finding', 'both'];

// Label dipakai agar pencarian "dompet" juga menemukan kategori "Dompet & Kartu".
export const CATEGORIES = [
  { value: 'wallet', label: 'Dompet & Kartu' },
  { value: 'phone', label: 'HP & Gadget' },
  { value: 'bag', label: 'Tas' },
  { value: 'keys', label: 'Kunci' },
  { value: 'id_card', label: 'KTM & Dokumen' },
  { value: 'clothing', label: 'Pakaian & Aksesori' },
  { value: 'stationery', label: 'Buku & Alat Tulis' },
  { value: 'other', label: 'Lainnya' },
];
export const CATEGORY_VALUES = CATEGORIES.map((c) => c.value);
