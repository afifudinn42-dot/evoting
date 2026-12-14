<script setup lang="ts">
import { onMounted, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import DatabaseSetupAlert from '@/components/DatabaseSetupAlert.vue';
import SchoolBrandLogo from '@/components/SchoolBrandLogo.vue';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore, setAdminSession } from '@/stores/appStore';

const route = useRoute();
const router = useRouter();

const checkingStatus = ref(true);
const needsSetup = ref(false);

const username = ref('');
const password = ref('');
const namaLengkap = ref('Administrator Pramuka');
const confirmPassword = ref('');
const showPassword = ref(false);
const submitting = ref(false);
const errorMessage = ref('');

async function checkBootstrapStatus() {
  checkingStatus.value = true;
  errorMessage.value = '';
  try {
    await epramukaApi.fetchPengaturan().catch(() => null);
    const res = await epramukaApi.adminBootstrapStatus();
    needsSetup.value = Boolean(res?.needs_setup);
    appStore.schemaMissing = false;
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Gagal terhubung ke server Supabase.');
  } finally {
    checkingStatus.value = false;
  }
}

onMounted(() => {
  checkBootstrapStatus();
});

async function handleSubmit() {
  errorMessage.value = '';
  if (!username.value.trim() || !password.value) {
    errorMessage.value = 'Username dan password wajib diisi.';
    return;
  }

  if (needsSetup.value) {
    if (password.value.length < 6) {
      errorMessage.value = 'Password minimal 6 karakter.';
      return;
    }
    if (password.value !== confirmPassword.value) {
      errorMessage.value = 'Konfirmasi password tidak sama.';
      return;
    }
  }

  submitting.value = true;
  try {
    const res = needsSetup.value
      ? await epramukaApi.adminBootstrapSetup(username.value.trim(), password.value, namaLengkap.value.trim())
      : await epramukaApi.adminLogin(username.value.trim(), password.value);

    setAdminSession(res.token, res.admin);
    const redirect = typeof route.query.redirect === 'string' ? route.query.redirect : '/admin/beranda';
    await router.replace(redirect);
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Login admin gagal.');
  } finally {
    submitting.value = false;
  }
}
</script>

<template>
  <div class="min-vh-100 d-flex flex-column justify-content-center py-4 px-3">
    <div class="container" style="max-width: 500px;">
      <DatabaseSetupAlert v-if="appStore.schemaMissing" @rechecked="checkBootstrapStatus" />

      <div class="ep-card p-4 p-md-5 bg-white">
        <div class="d-flex align-items-center gap-3 mb-4">
          <SchoolBrandLogo :logo-url="appStore.pengaturan.logo_url" :size="48" />
          <div class="min-w-0">
            <div class="fw-bold fs-5 text-dark text-truncate">
              {{ appStore.pengaturan.nama_sekolah }}
            </div>
            <div class="small text-secondary">
              Panel Admin ePramuka &middot; {{ appStore.pengaturan.periode_pemilihan }}
            </div>
          </div>
        </div>

        <div v-if="checkingStatus" class="py-4 text-center text-secondary">
          <div class="spinner-border spinner-border-sm me-2"></div>
          Memeriksa status sistem...
        </div>

        <form v-else @submit.prevent="handleSubmit" novalidate>
          <h2 class="h4 fw-bold mb-1">
            {{ needsSetup ? 'Buat Akun Admin Pertama' : 'Masuk ke Panel Admin' }}
          </h2>
          <p class="text-secondary small mb-4">
            {{
              needsSetup
                ? 'Belum ada akun administrator terdaftar. Buat kredensial admin untuk mulai mengelola pemilihan.'
                : 'Masukkan username dan password administrator yang terdaftar.'
            }}
          </p>

          <div v-if="errorMessage" class="alert alert-danger py-2 px-3 small" role="alert">
            <i class="bi bi-exclamation-triangle me-2"></i>{{ errorMessage }}
          </div>

          <div v-if="needsSetup" class="mb-3">
            <label for="adminNama" class="form-label small fw-semibold">Nama Lengkap Admin</label>
            <input
              id="adminNama"
              v-model="namaLengkap"
              type="text"
              class="form-control"
              placeholder="Pembina / Ketua Panitia"
              required
            />
          </div>

          <div class="mb-3">
            <label for="adminUsername" class="form-label small fw-semibold">Username</label>
            <input
              id="adminUsername"
              v-model="username"
              type="text"
              class="form-control"
              autocomplete="username"
              placeholder="Masukkan username"
              required
            />
          </div>

          <div class="mb-3">
            <label for="adminPassword" class="form-label small fw-semibold">Password</label>
            <div class="input-group">
              <input
                id="adminPassword"
                v-model="password"
                :type="showPassword ? 'text' : 'password'"
                class="form-control"
                :autocomplete="needsSetup ? 'new-password' : 'current-password'"
                placeholder="Masukkan password"
                required
              />
              <button
                type="button"
                class="btn ep-btn-outline"
                :aria-label="showPassword ? 'Sembunyikan password' : 'Lihat password'"
                @click="showPassword = !showPassword"
              >
                <i class="bi" :class="showPassword ? 'bi-eye-slash' : 'bi-eye'"></i>
              </button>
            </div>
          </div>

          <div v-if="needsSetup" class="mb-4">
            <label for="adminConfirmPassword" class="form-label small fw-semibold">Konfirmasi Password</label>
            <input
              id="adminConfirmPassword"
              v-model="confirmPassword"
              :type="showPassword ? 'text' : 'password'"
              class="form-control"
              autocomplete="new-password"
              placeholder="Ulangi password"
              required
            />
          </div>

          <button
            type="submit"
            class="btn ep-btn-primary w-100 py-2 mt-2"
            :disabled="submitting || appStore.schemaMissing"
          >
            <span v-if="submitting" class="spinner-border spinner-border-sm me-2"></span>
            {{ needsSetup ? 'Simpan & Masuk sebagai Admin' : 'Masuk ke Dashboard' }}
          </button>
        </form>

        <div class="border-top mt-4 pt-3 d-flex justify-content-between align-items-center small">
          <RouterLink to="/login" class="text-decoration-none fw-medium" style="color: var(--ep-pine);">
            <i class="bi bi-arrow-left me-1"></i>Kembali ke Login Siswa
          </RouterLink>
          <span class="text-secondary">ePramuka</span>
        </div>
      </div>
    </div>
  </div>
</template>
