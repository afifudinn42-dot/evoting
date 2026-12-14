<script setup lang="ts">
import { onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';
import SchoolBrandLogo from '@/components/SchoolBrandLogo.vue';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore, clearVoterSession, setVoterSession } from '@/stores/appStore';

const router = useRouter();
const refreshing = ref(true);
const errorMessage = ref('');

function formatDate(dateStr?: string | null) {
  if (!dateStr) return '—';
  const [y, m, d] = dateStr.split('-');
  if (!y || !m || !d) return dateStr;
  return `${d}/${m}/${y}`;
}

function formatTimestamp(iso?: string | null) {
  if (!iso) return '';
  try {
    return new Intl.DateTimeFormat('id-ID', {
      dateStyle: 'medium',
      timeStyle: 'short',
    }).format(new Date(iso));
  } catch {
    return iso;
  }
}

async function syncProfile() {
  if (!appStore.voterToken) {
    await router.replace('/login');
    return;
  }
  refreshing.value = true;
  errorMessage.value = '';
  try {
    await epramukaApi.fetchPengaturan().catch(() => null);
    const fresh = await epramukaApi.siswaGetProfile(appStore.voterToken);
    setVoterSession(appStore.voterToken, fresh);
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Sesi tidak valid. Silakan login ulang.');
    clearVoterSession();
    await router.replace('/login');
  } finally {
    refreshing.value = false;
  }
}

onMounted(() => {
  syncProfile();
});

async function handleLogout() {
  const token = appStore.voterToken;
  clearVoterSession();
  if (token) {
    try {
      await epramukaApi.siswaLogout(token);
    } catch {
      // Ignore logout network error
    }
  }
  await router.replace('/login');
}

function goToVote() {
  if (appStore.voterProfile?.sudah_memilih) return;
  router.push('/pemilih/pilih');
}
</script>

<template>
  <div class="min-vh-100 d-flex flex-column">
    <header class="ep-topbar px-3 px-md-4 bg-white">
      <div class="container d-flex align-items-center justify-content-between gap-3 py-2" style="max-width: 820px;">
        <div class="d-flex align-items-center gap-3 min-w-0">
          <SchoolBrandLogo :logo-url="appStore.pengaturan.logo_url" :size="40" />
          <div class="min-w-0">
            <div class="fw-bold text-dark text-truncate">{{ appStore.pengaturan.nama_sekolah }}</div>
            <div class="small text-secondary text-truncate">
              ePramuka &middot; {{ appStore.pengaturan.periode_pemilihan }}
            </div>
          </div>
        </div>

        <button type="button" class="btn ep-btn-outline btn-sm text-nowrap" @click="handleLogout">
          <i class="bi bi-box-arrow-left me-1"></i>Keluar
        </button>
      </div>
    </header>

    <main class="container my-auto py-4 px-3" style="max-width: 720px;">
      <div v-if="errorMessage" class="alert alert-danger small mb-3">{{ errorMessage }}</div>

      <div class="ep-card overflow-hidden bg-white">
        <!-- Blok Header Berwarna Kuning -->
        <div
          class="p-4 d-flex flex-wrap align-items-center justify-content-between gap-2"
          style="background: linear-gradient(135deg, #fde047 0%, #eab308 100%); border-bottom: 1.5px solid #ca8a04; color: #3b1d0a;"
        >
          <div>
            <div class="small fw-semibold mb-1" style="color: #713f12;">Biodata Pemilih</div>
            <h1 class="h4 fw-bold mb-0">{{ appStore.voterProfile?.nama }}</h1>
          </div>
          <div class="d-flex align-items-center gap-2">
            <div v-if="refreshing" class="spinner-border spinner-border-sm" style="color: #713f12;"></div>
            <span
              v-else
              class="rounded-3 d-inline-flex align-items-center justify-content-center"
              style="width: 40px; height: 40px; background-color: rgba(255, 255, 255, 0.55); color: #713f12;"
            >
              <i class="bi bi-person-badge-fill fs-5"></i>
            </span>
          </div>
        </div>

        <div class="p-4 p-md-5">
          <!-- Empat Kotak dengan Bingkai Berwarna -->
          <div class="row g-3 mb-4">
            <div class="col-sm-6">
              <div
                class="p-3 rounded-3 h-100"
                style="border: 1.5px solid #6b3e26; background-color: #fdfaf7;"
              >
                <div class="d-flex align-items-center justify-content-between mb-2">
                  <span class="small fw-medium text-secondary">Nomor Pemilihan</span>
                  <span
                    class="rounded-2 d-inline-flex align-items-center justify-content-center"
                    style="width: 28px; height: 28px; background-color: #f5ebe4; color: #6b3e26;"
                  >
                    <i class="bi bi-person-vcard-fill small"></i>
                  </span>
                </div>
                <div class="fw-bold font-mono-tabular fs-5 text-dark">
                  {{ appStore.voterProfile?.nomor_pemilihan }}
                </div>
              </div>
            </div>

            <div class="col-sm-6">
              <div
                class="p-3 rounded-3 h-100"
                style="border: 1.5px solid #d97706; background-color: #fffdf5;"
              >
                <div class="d-flex align-items-center justify-content-between mb-2">
                  <span class="small fw-medium text-secondary">Kelas</span>
                  <span
                    class="rounded-2 d-inline-flex align-items-center justify-content-center"
                    style="width: 28px; height: 28px; background-color: #fef3c7; color: #b45309;"
                  >
                    <i class="bi bi-building-fill small"></i>
                  </span>
                </div>
                <div class="fw-bold fs-5 text-dark">{{ appStore.voterProfile?.nama_kelas }}</div>
              </div>
            </div>

            <div class="col-sm-6">
              <div
                class="p-3 rounded-3 h-100"
                style="border: 1.5px solid #0284c7; background-color: #f5fbff;"
              >
                <div class="d-flex align-items-center justify-content-between mb-2">
                  <span class="small fw-medium text-secondary">Tanggal Pemilihan</span>
                  <span
                    class="rounded-2 d-inline-flex align-items-center justify-content-center"
                    style="width: 28px; height: 28px; background-color: #e0f2fe; color: #0369a1;"
                  >
                    <i class="bi bi-calendar-event-fill small"></i>
                  </span>
                </div>
                <div class="fw-bold font-mono-tabular fs-5 text-dark">
                  {{ formatDate(appStore.voterProfile?.tanggal_pemilihan) }}
                </div>
              </div>
            </div>

            <div class="col-sm-6">
              <div
                class="p-3 rounded-3 h-100"
                :style="
                  appStore.voterProfile?.sudah_memilih
                    ? 'border: 1.5px solid #16a34a; background-color: #f3fcf6;'
                    : 'border: 1.5px solid #dc2626; background-color: #fff7f7;'
                "
              >
                <div class="d-flex align-items-center justify-content-between mb-2">
                  <span class="small fw-medium text-secondary">Status Hak Suara</span>
                  <span
                    class="rounded-2 d-inline-flex align-items-center justify-content-center"
                    :style="
                      appStore.voterProfile?.sudah_memilih
                        ? 'width: 28px; height: 28px; background-color: #dcfce7; color: #16a34a;'
                        : 'width: 28px; height: 28px; background-color: #fee2e2; color: #dc2626;'
                    "
                  >
                    <i
                      class="bi small"
                      :class="appStore.voterProfile?.sudah_memilih ? 'bi-check-circle-fill' : 'bi-clock-fill'"
                    ></i>
                  </span>
                </div>
                <div v-if="appStore.voterProfile?.sudah_memilih" class="fw-bold fs-5" style="color: #16a34a;">
                  Sudah Memilih
                </div>
                <div v-else class="fw-bold fs-5" style="color: #dc2626;">
                  Belum Memilih
                </div>
              </div>
            </div>
          </div>

          <!-- Sudah Menggunakan Hak Suara -->
          <div
            v-if="appStore.voterProfile?.sudah_memilih"
            class="p-4 rounded-3 border text-center"
            style="background-color: #f0fdf4; border-color: #16a34a !important;"
          >
            <i class="bi bi-shield-check fs-2 text-success d-block mb-2"></i>
            <h2 class="h5 fw-bold text-success mb-1">Anda sudah menggunakan hak suara</h2>
            <p class="small text-secondary mb-3">
              Setiap pemilih hanya diperbolehkan memberikan suara satu kali.
              <span v-if="appStore.voterProfile?.waktu_memilih">
                Tercatat pada {{ formatTimestamp(appStore.voterProfile.waktu_memilih) }}.
              </span>
            </p>
            <button type="button" class="btn ep-btn-outline px-4" @click="handleLogout">
              Kembali ke Halaman Login
            </button>
          </div>

          <!-- Belum Memilih -> Tombol Berikan Suara -->
          <div v-else class="d-flex flex-column flex-sm-row align-items-center justify-content-between gap-3 pt-2">
            <div class="small text-secondary">
              Pastikan data diri Anda sudah benar sebelum masuk ke halaman pemilihan kandidat.
            </div>
            <button
              type="button"
              class="btn ep-btn-primary btn-lg px-4 text-nowrap flex-shrink-0"
              :disabled="refreshing"
              @click="goToVote"
            >
              <i class="bi bi-box-arrow-in-right me-2"></i>Berikan Suara
            </button>
          </div>
        </div>
      </div>
    </main>
  </div>
</template>
