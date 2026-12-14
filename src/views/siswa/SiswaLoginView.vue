<script setup lang="ts">
import { onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';
import DatabaseSetupAlert from '@/components/DatabaseSetupAlert.vue';
import SchoolBrandLogo from '@/components/SchoolBrandLogo.vue';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore, setVoterSession } from '@/stores/appStore';

const router = useRouter();

const nomorPemilihan = ref('');
const tanggalPemilihan = ref(new Date().toISOString().slice(0, 10));
const submitting = ref(false);
const errorMessage = ref('');
const bannerFailed = ref(false);

async function loadPengaturan() {
  try {
    await epramukaApi.fetchPengaturan();
  } catch {
    // Error handled via appStore.schemaMissing when tables are absent
  }
}

onMounted(() => {
  loadPengaturan();
});

async function handleLogin() {
  errorMessage.value = '';
  if (!nomorPemilihan.value.trim() || !tanggalPemilihan.value) {
    errorMessage.value = 'Nomor Pemilihan dan Tanggal Pemilihan wajib diisi.';
    return;
  }

  submitting.value = true;
  try {
    const res = await epramukaApi.siswaLogin(nomorPemilihan.value.trim(), tanggalPemilihan.value);
    setVoterSession(res.token, res.siswa);
    await router.push('/pemilih');
  } catch (err) {
    errorMessage.value = extractErrorMessage(
      err,
      'Nomor Pemilihan atau Tanggal Pemilihan tidak sesuai.'
    );
  } finally {
    submitting.value = false;
  }
}
</script>

<template>
  <div class="min-vh-100 d-flex flex-column justify-content-between py-4 px-3">
    <main class="container my-auto" style="max-width: 980px;">
      <DatabaseSetupAlert v-if="appStore.schemaMissing" @rechecked="loadPengaturan" />

      <div class="ep-card overflow-hidden bg-white">
        <div class="row g-0 align-items-stretch">
          <!-- Left Editorial Banner (Desktop & Tablet) -->
          <div class="col-lg-6 d-none d-lg-flex flex-column justify-content-between position-relative bg-dark text-white">
            <img
              v-if="!bannerFailed"
              src="/src/assets/images/epramuka_banner_1797148357264.jpg"
              alt="Suasana halaman sekolah Pramuka"
              referrerpolicy="no-referrer"
              class="position-absolute top-0 start-0 w-100 h-100 object-fit-cover"
              @error="bannerFailed = true"
            />
            <div
              class="position-absolute top-0 start-0 w-100 h-100"
              style="background: linear-gradient(180deg, rgba(15,23,42,0.45) 0%, rgba(15,23,42,0.88) 100%);"
            ></div>

            <div class="position-relative p-4 p-xl-5 d-flex align-items-center gap-3">
              <SchoolBrandLogo :logo-url="appStore.pengaturan.logo_url" :size="48" />
              <div class="min-w-0">
                <div class="fw-bold text-white text-truncate">{{ appStore.pengaturan.nama_sekolah }}</div>
                <div class="small" style="color: #e2e8f0;">
                  Periode {{ appStore.pengaturan.periode_pemilihan }}
                </div>
              </div>
            </div>

            <div class="position-relative p-4 p-xl-5 mt-auto">
              <div class="small fw-semibold mb-2" style="color: #fde68a;">ePramuka</div>
              <h1 class="h3 fw-bold text-white mb-2" style="text-wrap: balance;">
                {{ appStore.pengaturan.judul_pemilihan }}
              </h1>
              <p class="small mb-0" style="color: #e2e8f0;">
                Satu siswa satu suara. Pilihan Anda bersifat rahasia dan tercatat langsung secara aman.
              </p>
            </div>
          </div>

          <!-- Right Login Form -->
          <div class="col-lg-6 p-4 p-md-5 d-flex flex-column justify-content-center">
            <div class="d-flex d-lg-none align-items-center gap-3 mb-4 pb-3 border-bottom">
              <SchoolBrandLogo :logo-url="appStore.pengaturan.logo_url" :size="44" />
              <div class="min-w-0">
                <div class="fw-bold text-dark text-truncate">{{ appStore.pengaturan.nama_sekolah }}</div>
                <div class="small text-secondary">
                  Periode {{ appStore.pengaturan.periode_pemilihan }}
                </div>
              </div>
            </div>

            <div class="mb-4">
              <div class="small fw-semibold mb-1" style="color: var(--ep-pine);">Portal Pemilih Siswa</div>
              <h2 class="h4 fw-bold mb-1">Masuk ke Bilik Suara</h2>
              <p class="text-secondary small mb-0">
                Gunakan Nomor Pemilihan dan Tanggal Pemilihan yang diberikan oleh panitia.
              </p>
            </div>

            <div
              v-if="appStore.pengaturan.status_pemilihan === 'nonaktif'"
              class="alert alert-warning small py-2 mb-3"
            >
              <i class="bi bi-lock me-2"></i>Bilik suara saat ini sedang ditutup oleh panitia.
            </div>

            <div v-if="errorMessage" class="alert alert-danger small py-2 mb-3" role="alert">
              <i class="bi bi-exclamation-triangle me-2"></i>{{ errorMessage }}
            </div>

            <form @submit.prevent="handleLogin" novalidate>
              <div class="mb-3">
                <label for="nomorPemilihanInput" class="form-label small fw-semibold">
                  Nomor Pemilihan
                </label>
                <input
                  id="nomorPemilihanInput"
                  v-model="nomorPemilihan"
                  type="text"
                  class="form-control form-control-lg font-mono-tabular"
                  placeholder="Contoh: 2026001"
                  autocomplete="off"
                  required
                />
              </div>

              <div class="mb-4">
                <label for="tanggalPemilihanInput" class="form-label small fw-semibold">
                  Tanggal Pemilihan
                </label>
                <input
                  id="tanggalPemilihanInput"
                  v-model="tanggalPemilihan"
                  type="date"
                  class="form-control form-control-lg"
                  required
                />
              </div>

              <button
                type="submit"
                class="btn ep-btn-primary btn-lg w-100 fs-6"
                :disabled="submitting || appStore.schemaMissing"
              >
                <span v-if="submitting" class="spinner-border spinner-border-sm me-2"></span>
                Masuk &amp; Periksa Hak Suara
              </button>
            </form>

            <div class="border-top mt-4 pt-3 d-flex justify-content-between align-items-center small">
              <span class="text-secondary">Panitia / Pembina?</span>
              <RouterLink to="/admin/login" class="text-decoration-none fw-semibold" style="color: var(--ep-pine);">
                Login Admin <i class="bi bi-arrow-right ms-1"></i>
              </RouterLink>
            </div>
          </div>
        </div>
      </div>
    </main>

    <footer class="text-center small text-secondary mt-4">
      ePramuka &middot; {{ appStore.pengaturan.nama_sekolah }} &middot; {{ appStore.pengaturan.periode_pemilihan }}
    </footer>
  </div>
</template>
