import { isSchemaMissingError, supabase } from '@/lib/supabase';
import { appStore, setPengaturan } from '@/stores/appStore';
import type {
  AdminUser,
  DashboardStats,
  Kandidat,
  Kelas,
  Pengaturan,
  PerolehanSuaraResponse,
  Siswa,
} from '@/types';

async function callRpc<T>(fnName: string, params: Record<string, unknown> = {}): Promise<T> {
  const { data, error } = await supabase.rpc(fnName, params);
  if (error) {
    if (isSchemaMissingError(error)) {
      appStore.schemaMissing = true;
    }
    throw error;
  }
  return data as T;
}

export const epramukaApi = {
  // Public Settings & Candidates
  async fetchPengaturan(): Promise<Pengaturan> {
    const { data, error } = await supabase
      .from('pengaturan')
      .select('*')
      .eq('id', 1)
      .maybeSingle();

    if (error) {
      if (isSchemaMissingError(error)) {
        appStore.schemaMissing = true;
      }
      throw error;
    }
    if (data) {
      setPengaturan(data as Pengaturan);
      appStore.schemaMissing = false;
      return data as Pengaturan;
    }
    return appStore.pengaturan;
  },

  async fetchPublicKandidat(): Promise<Kandidat[]> {
    const { data, error } = await supabase
      .from('kandidat')
      .select('*')
      .order('nomor_urut', { ascending: true });

    if (error) {
      if (isSchemaMissingError(error)) {
        appStore.schemaMissing = true;
      }
      throw error;
    }
    return (data || []) as Kandidat[];
  },

  // Admin Auth & Bootstrap
  async adminBootstrapStatus(): Promise<{ needs_setup: boolean }> {
    return callRpc<{ needs_setup: boolean }>('admin_bootstrap_status');
  },

  async adminBootstrapSetup(
    username: string,
    password: string,
    namaLengkap: string
  ): Promise<{ token: string; admin: AdminUser }> {
    return callRpc('admin_bootstrap_setup', {
      p_username: username,
      p_password: password,
      p_nama_lengkap: namaLengkap,
    });
  },

  async adminLogin(username: string, password: string): Promise<{ token: string; admin: AdminUser }> {
    return callRpc('admin_login', {
      p_username: username,
      p_password: password,
    });
  },

  async adminVerifySession(token: string): Promise<AdminUser> {
    return callRpc('admin_verify_session', { p_admin_token: token });
  },

  async adminLogout(token: string): Promise<void> {
    await callRpc('admin_logout', { p_admin_token: token });
  },

  // Admin Dashboard & Results
  async getDashboardStats(token: string): Promise<DashboardStats> {
    return callRpc('admin_get_dashboard_stats', { p_admin_token: token });
  },

  async getPerolehanSuara(token: string): Promise<PerolehanSuaraResponse> {
    return callRpc('admin_get_perolehan_suara', { p_admin_token: token });
  },

  // Admin Kelas CRUD
  async listKelas(token: string): Promise<Kelas[]> {
    return callRpc('admin_list_kelas', { p_admin_token: token });
  },

  async createKelas(token: string, namaKelas: string, tingkat: string): Promise<Kelas> {
    return callRpc('admin_create_kelas', {
      p_admin_token: token,
      p_nama_kelas: namaKelas,
      p_tingkat: tingkat,
    });
  },

  async updateKelas(token: string, id: string, namaKelas: string, tingkat: string): Promise<Kelas> {
    return callRpc('admin_update_kelas', {
      p_admin_token: token,
      p_id: id,
      p_nama_kelas: namaKelas,
      p_tingkat: tingkat,
    });
  },

  async deleteKelas(token: string, id: string): Promise<void> {
    await callRpc('admin_delete_kelas', { p_admin_token: token, p_id: id });
  },

  // Admin Siswa CRUD
  async listSiswa(token: string): Promise<Siswa[]> {
    return callRpc('admin_list_siswa', { p_admin_token: token });
  },

  async createSiswa(
    token: string,
    payload: {
      nomor_pemilihan: string;
      nama: string;
      tanggal_pemilihan: string;
      kelas_id: string;
    }
  ): Promise<Siswa> {
    return callRpc('admin_create_siswa', {
      p_admin_token: token,
      p_nomor_pemilihan: payload.nomor_pemilihan,
      p_nama: payload.nama,
      p_tanggal_pemilihan: payload.tanggal_pemilihan,
      p_kelas_id: payload.kelas_id,
    });
  },

  async bulkCreateSiswa(
    token: string,
    items: Array<{
      nomor_pemilihan: string;
      nama: string;
      tanggal_pemilihan: string;
      kelas_id: string;
    }>
  ): Promise<{ inserted: number; skipped: number }> {
    const { data, error } = await supabase.rpc('admin_bulk_create_siswa', {
      p_admin_token: token,
      p_items: items,
    });

    if (!error) {
      return data as { inserted: number; skipped: number };
    }

    if (!isSchemaMissingError(error)) {
      throw error;
    }

    // Fallback aman jika schema lama belum memuat admin_bulk_create_siswa
    let inserted = 0;
    let skipped = 0;
    for (const item of items) {
      try {
        await epramukaApi.createSiswa(token, item);
        inserted += 1;
      } catch {
        skipped += 1;
      }
    }
    return { inserted, skipped };
  },

  async updateSiswa(
    token: string,
    id: string,
    payload: {
      nomor_pemilihan: string;
      nama: string;
      tanggal_pemilihan: string;
      kelas_id: string;
    }
  ): Promise<Siswa> {
    return callRpc('admin_update_siswa', {
      p_admin_token: token,
      p_id: id,
      p_nomor_pemilihan: payload.nomor_pemilihan,
      p_nama: payload.nama,
      p_tanggal_pemilihan: payload.tanggal_pemilihan,
      p_kelas_id: payload.kelas_id,
    });
  },

  async deleteSiswa(token: string, id: string): Promise<void> {
    await callRpc('admin_delete_siswa', { p_admin_token: token, p_id: id });
  },

  // Admin Kandidat CRUD
  async listKandidat(token: string): Promise<Kandidat[]> {
    return callRpc('admin_list_kandidat', { p_admin_token: token });
  },

  async createKandidat(
    token: string,
    payload: {
      nomor_urut: number;
      nama_ketua: string;
      nama_wakil: string;
      foto_url: string | null;
      slogan: string;
      visi: string;
      misi: string;
    }
  ): Promise<Kandidat> {
    return callRpc('admin_create_kandidat', {
      p_admin_token: token,
      p_nomor_urut: payload.nomor_urut,
      p_nama_ketua: payload.nama_ketua,
      p_nama_wakil: payload.nama_wakil,
      p_foto_url: payload.foto_url || '',
      p_slogan: payload.slogan,
      p_visi: payload.visi,
      p_misi: payload.misi,
    });
  },

  async updateKandidat(
    token: string,
    id: string,
    payload: {
      nomor_urut: number;
      nama_ketua: string;
      nama_wakil: string;
      foto_url: string | null;
      slogan: string;
      visi: string;
      misi: string;
    }
  ): Promise<Kandidat> {
    return callRpc('admin_update_kandidat', {
      p_admin_token: token,
      p_id: id,
      p_nomor_urut: payload.nomor_urut,
      p_nama_ketua: payload.nama_ketua,
      p_nama_wakil: payload.nama_wakil,
      p_foto_url: payload.foto_url || '',
      p_slogan: payload.slogan,
      p_visi: payload.visi,
      p_misi: payload.misi,
    });
  },

  async deleteKandidat(token: string, id: string): Promise<void> {
    await callRpc('admin_delete_kandidat', { p_admin_token: token, p_id: id });
  },

  // Admin Pengaturan & Credentials
  async updatePengaturan(
    token: string,
    payload: {
      nama_sekolah: string;
      logo_url: string | null;
      periode_pemilihan: string;
      judul_pemilihan: string;
      status_pemilihan: 'aktif' | 'nonaktif';
    }
  ): Promise<Pengaturan> {
    const updated = await callRpc<Pengaturan>('admin_update_pengaturan', {
      p_admin_token: token,
      p_nama_sekolah: payload.nama_sekolah,
      p_logo_url: payload.logo_url || '',
      p_periode_pemilihan: payload.periode_pemilihan,
      p_judul_pemilihan: payload.judul_pemilihan,
      p_status_pemilihan: payload.status_pemilihan,
    });
    setPengaturan(updated);
    return updated;
  },

  async changeAdminCredentials(
    token: string,
    payload: {
      current_password: string;
      new_username: string;
      new_password?: string;
      nama_lengkap: string;
    }
  ): Promise<AdminUser> {
    return callRpc('admin_change_credentials', {
      p_admin_token: token,
      p_current_password: payload.current_password,
      p_new_username: payload.new_username,
      p_new_password: payload.new_password || null,
      p_nama_lengkap: payload.nama_lengkap,
    });
  },

  // Student (Siswa) Auth & Voting
  async siswaLogin(nomorPemilihan: string, tanggalPemilihan: string): Promise<{ token: string; siswa: Siswa }> {
    return callRpc('siswa_login', {
      p_nomor_pemilihan: nomorPemilihan,
      p_tanggal_pemilihan: tanggalPemilihan,
    });
  },

  async siswaGetProfile(voterToken: string): Promise<Siswa> {
    return callRpc('siswa_get_profile', { p_voter_token: voterToken });
  },

  async siswaSubmitVote(
    voterToken: string,
    kandidatId: string
  ): Promise<{ success: boolean; message: string }> {
    return callRpc('siswa_submit_vote', {
      p_voter_token: voterToken,
      p_kandidat_id: kandidatId,
    });
  },

  async siswaLogout(voterToken: string): Promise<void> {
    await callRpc('siswa_logout', { p_voter_token: voterToken });
  },
};
