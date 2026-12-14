export interface Pengaturan {
  id: number;
  nama_sekolah: string;
  logo_url: string | null;
  periode_pemilihan: string;
  judul_pemilihan: string;
  status_pemilihan: 'aktif' | 'nonaktif';
  updated_at?: string;
}

export interface AdminUser {
  id: string;
  username: string;
  nama_lengkap: string;
}

export interface Kelas {
  id: string;
  nama_kelas: string;
  tingkat: string;
  jumlah_siswa?: number;
  created_at?: string;
}

export interface Siswa {
  id: string;
  nomor_pemilihan: string;
  nama: string;
  tanggal_pemilihan: string;
  kelas_id: string;
  nama_kelas: string;
  sudah_memilih: boolean;
  waktu_memilih: string | null;
  created_at?: string;
}

export interface Kandidat {
  id: string;
  nomor_urut: number;
  nama_ketua: string;
  nama_wakil: string;
  foto_url: string | null;
  slogan: string;
  visi: string;
  misi: string;
  created_at?: string;
}

export interface KelasPartisipasi {
  id: string;
  nama_kelas: string;
  tingkat: string;
  total_siswa: number;
  sudah_memilih: number;
  belum_memilih: number;
  partisipasi_persen: number;
}

export interface DashboardStats {
  total_siswa: number;
  total_kelas: number;
  total_kandidat: number;
  sudah_memilih: number;
  belum_memilih: number;
  partisipasi_persen: number;
  per_kelas: KelasPartisipasi[];
}

export interface KandidatSuara {
  id: string;
  nomor_urut: number;
  nama_ketua: string;
  nama_wakil: string;
  foto_url: string | null;
  slogan: string;
  jumlah_suara: number;
  persentase: number;
}

export interface PerolehanSuaraResponse {
  total_suara: number;
  total_siswa: number;
  kandidat: KandidatSuara[];
}
