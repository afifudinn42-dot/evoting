<script setup lang="ts">
import { onMounted, ref } from 'vue';
import SchoolBrandLogo from '@/components/SchoolBrandLogo.vue';
import { extractErrorMessage, uploadImageAsset } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore, setAdminSession } from '@/stores/appStore';

// Identitas Sekolah & Pemilihan
const namaSekolah = ref('');
const judulPemilihan = ref('');
const periodePemilihan = ref('');
const statusPemilihan = ref<'aktif' | 'nonaktif'>('aktif');
const logoUrl = ref<string | null>(null);
const selectedLogoFile = ref<File | null>(null);
const logoPreviewUrl = ref<string | null>(null);
const savingSettings = ref(false);
const settingsSuccess = ref('');
const settingsError = ref('');

// Kredensial Admin
const adminNama = ref('');
const newUsername = ref('');
const currentPassword = ref('');
const newPassword = ref('');
const confirmNewPassword = ref('');
const savingCreds = ref(false);
const credsSuccess = ref('');
const credsError = ref('');

onMounted(async () => {
  try {
    await epramukaApi.fetchPengaturan();
  } catch {
    // Use existing store values if offline
  }
  namaSekolah.value = appStore.pengaturan.nama_sekolah;
  judulPemilihan.value = appStore.pengaturan.judul_pemilihan;
  periodePemilihan.value = appStore.pengaturan.periode_pemilihan;
  statusPemilihan.value = appStore.pengaturan.status_pemilihan;
  logoUrl.value = appStore.pengaturan.logo_url;
  logoPreviewUrl.value = appStore.pengaturan.logo_url;

  adminNama.value = appStore.adminUser?.nama_lengkap || '';
  newUsername.value = appStore.adminUser?.username || '';
});

function onLogoSelected(event: Event) {
  const input = event.target as HTMLInputElement;
  const file = input.files?.[0];
  if (!file) return;
  if (file.size > 2 * 1024 * 1024) {
    settingsError.value = 'Ukuran logo maksimal 2 MB.';
    return;
  }
  settingsError.value = '';
  selectedLogoFile.value = file;
  logoPreviewUrl.value = URL.createObjectURL(file);
}

async function handleSaveSettings() {
  if (!appStore.adminToken) return;
  if (!namaSekolah.value.trim() || !periodePemilihan.value.trim()) {
    settingsError.value = 'Nama sekolah dan periode pemilihan wajib diisi.';
    return;
  }

  savingSettings.value = true;
  settingsError.value = '';
  settingsSuccess.value = '';
  try {
    let finalLogoUrl = logoUrl.value;
    if (selectedLogoFile.value) {
      finalLogoUrl = await uploadImageAsset(selectedLogoFile.value, 'logos');
      logoUrl.value = finalLogoUrl;
      selectedLogoFile.value = null;
    }

    await epramukaApi.updatePengaturan(appStore.adminToken, {
      nama_sekolah: namaSekolah.value.trim(),
      logo_url: finalLogoUrl,
      periode_pemilihan: periodePemilihan.value.trim(),
      judul_pemilihan: judulPemilihan.value.trim(),
      status_pemilihan: statusPemilihan.value,
    });
    settingsSuccess.value = 'Pengaturan sekolah dan periode pemilihan berhasil disimpan.';
  } catch (err) {
    settingsError.value = extractErrorMessage(err, 'Gagal menyimpan pengaturan.');
  } finally {
    savingSettings.value = false;
  }
}

async function handleSaveCredentials() {
  if (!appStore.adminToken) return;
  credsError.value = '';
  credsSuccess.value = '';

  if (!currentPassword.value) {
    credsError.value = 'Masukkan password saat ini untuk verifikasi.';
    return;
  }
  if (!newUsername.value.trim() || newUsername.value.trim().length < 3) {
    credsError.value = 'Username minimal 3 karakter.';
    return;
  }
  if (newPassword.value) {
    if (newPassword.value.length < 6) {
      credsError.value = 'Password baru minimal 6 karakter.';
      return;
    }
    if (newPassword.value !== confirmNewPassword.value) {
      credsError.value = 'Konfirmasi password baru tidak sama.';
      return;
    }
  }

  savingCreds.value = true;
  try {
    const updatedAdmin = await epramukaApi.changeAdminCredentials(appStore.adminToken, {
      current_password: currentPassword.value,
      new_username: newUsername.value.trim(),
      new_password: newPassword.value || undefined,
      nama_lengkap: adminNama.value.trim(),
    });
    setAdminSession(appStore.adminToken, updatedAdmin);
    currentPassword.value = '';
    newPassword.value = '';
    confirmNewPassword.value = '';
    credsSuccess.value = 'Username dan kredensial admin berhasil diperbarui.';
  } catch (err) {
    credsError.value = extractErrorMessage(err, 'Gagal memperbarui kredensial admin.');
  } finally {
    savingCreds.value = false;
  }
}
</script>

<template>
  <div class="row g-4">
    <!-- Pengaturan Sekolah & Periode Pemilihan -->
    <div class="col-12 col-xl-7">
      <div class="ep-card p-4">
        <h2 class="h5 fw-bold mb-1">Identitas Sekolah &amp; Periode Pemilihan</h2>
        <p class="text-secondary small mb-4">
          Perubahan akan langsung ditampilkan pada halaman login siswa, portal pemilih, dan panel admin.
        </p>

        <div v-if="settingsSuccess" class="alert alert-success small py-2">
          <i class="bi bi-check-circle me-2"></i>{{ settingsSuccess }}
        </div>
        <div v-if="settingsError" class="alert alert-danger small py-2">
          <i class="bi bi-exclamation-triangle me-2"></i>{{ settingsError }}
        </div>

        <form @submit.prevent="handleSaveSettings">
          <div class="d-flex align-items-center gap-3 mb-4 pb-3 border-bottom">
            <SchoolBrandLogo :logo-url="logoPreviewUrl" :size="68" />
            <div class="flex-grow-1">
              <label for="logoUpload" class="form-label small fw-semibold mb-1">Logo Sekolah</label>
              <input
                id="logoUpload"
                type="file"
                accept="image/jpeg,image/png,image/webp,image/svg+xml"
                class="form-control form-control-sm"
                @change="onLogoSelected"
              />
              <div class="form-text">Disimpan di Supabase Storage (JPG, PNG, WebP, SVG &le; 2 MB).</div>
            </div>
          </div>

          <div class="mb-3">
            <label for="namaSekolah" class="form-label small fw-semibold">Nama Sekolah / Gugus Depan</label>
            <input
              id="namaSekolah"
              v-model="namaSekolah"
              type="text"
              class="form-control"
              required
            />
          </div>

          <div class="mb-3">
            <label for="judulPemilihan" class="form-label small fw-semibold">Judul Pemilihan</label>
            <input
              id="judulPemilihan"
              v-model="judulPemilihan"
              type="text"
              class="form-control"
              required
            />
          </div>

          <div class="row g-3 mb-4">
            <div class="col-sm-6">
              <label for="periodePemilihan" class="form-label small fw-semibold">Periode Pemilihan</label>
              <input
                id="periodePemilihan"
                v-model="periodePemilihan"
                type="text"
                class="form-control"
                placeholder="Contoh: 2026 / 2027"
                required
              />
            </div>
            <div class="col-sm-6">
              <label for="statusPemilihan" class="form-label small fw-semibold">Status Bilik Suara</label>
              <select id="statusPemilihan" v-model="statusPemilihan" class="form-select">
                <option value="aktif">Aktif (Siswa dapat memilih)</option>
                <option value="nonaktif">Nonaktif (Pemilihan ditutup)</option>
              </select>
            </div>
          </div>

          <button type="submit" class="btn ep-btn-primary px-4" :disabled="savingSettings">
            <span v-if="savingSettings" class="spinner-border spinner-border-sm me-1"></span>
            Simpan Pengaturan Sekolah
          </button>
        </form>
      </div>
    </div>

    <!-- Pengaturan Akun Admin -->
    <div class="col-12 col-xl-5">
      <div class="ep-card p-4">
        <h2 class="h5 fw-bold mb-1">Keamanan Akun Admin</h2>
        <p class="text-secondary small mb-4">
          Ganti username atau password administrator. Password disimpan dalam bentuk hash terenkripsi.
        </p>

        <div v-if="credsSuccess" class="alert alert-success small py-2">
          <i class="bi bi-check-circle me-2"></i>{{ credsSuccess }}
        </div>
        <div v-if="credsError" class="alert alert-danger small py-2">
          <i class="bi bi-exclamation-triangle me-2"></i>{{ credsError }}
        </div>

        <form @submit.prevent="handleSaveCredentials">
          <div class="mb-3">
            <label for="adminFullName" class="form-label small fw-semibold">Nama Tampilan</label>
            <input id="adminFullName" v-model="adminNama" type="text" class="form-control" required />
          </div>

          <div class="mb-3">
            <label for="adminNewUser" class="form-label small fw-semibold">Username Admin</label>
            <input
              id="adminNewUser"
              v-model="newUsername"
              type="text"
              class="form-control"
              autocomplete="username"
              required
            />
          </div>

          <div class="mb-3">
            <label for="adminCurrPass" class="form-label small fw-semibold">Password Saat Ini</label>
            <input
              id="adminCurrPass"
              v-model="currentPassword"
              type="password"
              class="form-control"
              autocomplete="current-password"
              placeholder="Wajib diisi untuk menyimpan perubahan"
              required
            />
          </div>

          <div class="mb-3">
            <label for="adminNewPass" class="form-label small fw-semibold">Password Baru (Opsional)</label>
            <input
              id="adminNewPass"
              v-model="newPassword"
              type="password"
              class="form-control"
              autocomplete="new-password"
              placeholder="Kosongkan jika tidak ingin mengganti"
            />
          </div>

          <div class="mb-4">
            <label for="adminConfPass" class="form-label small fw-semibold">Konfirmasi Password Baru</label>
            <input
              id="adminConfPass"
              v-model="confirmNewPassword"
              type="password"
              class="form-control"
              autocomplete="new-password"
              placeholder="Ulangi password baru"
            />
          </div>

          <button type="submit" class="btn ep-btn-outline w-100 py-2 fw-semibold" :disabled="savingCreds">
            <span v-if="savingCreds" class="spinner-border spinner-border-sm me-1"></span>
            Perbarui Username &amp; Password
          </button>
        </form>
      </div>
    </div>
  </div>
</template>
