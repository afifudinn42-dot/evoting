import { reactive } from 'vue';
import type { AdminUser, Pengaturan, Siswa } from '@/types';

const DEFAULT_PENGATURAN: Pengaturan = {
  id: 1,
  nama_sekolah: 'SMP Negeri 2 Widodaren',
  logo_url: null,
  periode_pemilihan: '2026 / 2027',
  judul_pemilihan: 'Pemilihan Ketua & Wakil Ketua Dewan Ambalan Pramuka',
  status_pemilihan: 'aktif',
};

// Sesi disimpan strictly di memori JS (tidak di localStorage/sessionStorage)
// agar aman dari ekfiltrasi token dan tetap tervalidasi di server/database Supabase.
export const appStore = reactive({
  pengaturan: { ...DEFAULT_PENGATURAN } as Pengaturan,
  pengaturanLoaded: false,
  schemaMissing: false,

  adminToken: null as string | null,
  adminUser: null as AdminUser | null,

  voterToken: null as string | null,
  voterProfile: null as Siswa | null,
});

export function setPengaturan(data: Pengaturan) {
  appStore.pengaturan = { ...data };
  appStore.pengaturanLoaded = true;
}

export function setAdminSession(token: string, admin: AdminUser) {
  appStore.adminToken = token;
  appStore.adminUser = admin;
}

export function clearAdminSession() {
  appStore.adminToken = null;
  appStore.adminUser = null;
}

export function setVoterSession(token: string, siswa: Siswa) {
  appStore.voterToken = token;
  appStore.voterProfile = siswa;
}

export function clearVoterSession() {
  appStore.voterToken = null;
  appStore.voterProfile = null;
}
