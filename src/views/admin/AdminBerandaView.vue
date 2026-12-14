<script setup lang="ts">
import { onMounted, ref } from 'vue';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore } from '@/stores/appStore';
import type { DashboardStats } from '@/types';

const loading = ref(true);
const errorMessage = ref('');
const stats = ref<DashboardStats>({
  total_siswa: 0,
  total_kelas: 0,
  total_kandidat: 0,
  sudah_memilih: 0,
  belum_memilih: 0,
  partisipasi_persen: 0,
  per_kelas: [],
});

async function loadStats() {
  if (!appStore.adminToken) return;
  loading.value = true;
  errorMessage.value = '';
  try {
    stats.value = await epramukaApi.getDashboardStats(appStore.adminToken);
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Gagal memuat statistik beranda.');
  } finally {
    loading.value = false;
  }
}

onMounted(() => {
  loadStats();
});
</script>

<template>
  <div>
    <!-- Hero Banner Coklat Pramuka -->
    <div
      class="rounded-4 p-4 mb-4 text-white d-flex flex-column flex-md-row align-items-start align-items-md-center justify-content-between gap-3"
      style="background: linear-gradient(135deg, #5c341d 0%, #824d2c 100%);"
    >
      <div>
        <div class="small mb-1" style="color: #f5e6d3;">
          {{ appStore.pengaturan.nama_sekolah }} &middot; Periode {{ appStore.pengaturan.periode_pemilihan }}
        </div>
        <h2 class="h4 fw-bold text-white mb-1">Selamat Datang di ePramuka</h2>
        <p class="small mb-0" style="color: #f5e6d3;">
          Pantau jalannya pemungutan suara secara langsung, transparan, dan terverifikasi untuk
          <span class="fw-semibold text-white tabular-nums">{{ loading ? '—' : stats.total_siswa }}</span>
          pemilih terdaftar.
        </p>
      </div>

      <button
        type="button"
        class="btn bg-white fw-semibold btn-sm px-3 py-2 flex-shrink-0 border-0"
        style="color: #5c341d;"
        :disabled="loading"
        @click="loadStats"
      >
        <span v-if="loading" class="spinner-border spinner-border-sm me-1"></span>
        <i v-else class="bi bi-arrow-clockwise me-1"></i>
        Segarkan Data
      </button>
    </div>

    <div v-if="errorMessage" class="alert alert-danger small mb-4">
      <i class="bi bi-exclamation-triangle me-2"></i>{{ errorMessage }}
    </div>

    <!-- 6 Kartu Statistik dengan Bingkai Nuansa Pramuka -->
    <div class="row row-cols-1 row-cols-sm-2 row-cols-md-3 row-cols-xl-6 g-3 mb-4">
      <!-- Total Siswa (Coklat Pramuka Tua) -->
      <div class="col">
        <div class="ep-stat-frame p-3 h-100" style="border-color: #6b3e26;">
          <div class="d-flex align-items-center justify-content-between mb-2">
            <span class="small fw-medium text-secondary">Total Siswa</span>
            <span
              class="rounded-2 d-inline-flex align-items-center justify-content-center"
              style="width: 28px; height: 28px; background-color: #f5ebe4; color: #6b3e26;"
            >
              <i class="bi bi-people-fill small"></i>
            </span>
          </div>
          <div class="fs-2 fw-bold font-mono-tabular mb-1 text-dark">
            {{ loading ? '—' : stats.total_siswa }}
          </div>
          <div class="small text-secondary">Siswa terdaftar</div>
        </div>
      </div>

      <!-- Total Kelas (Coklat Khaki Pramuka) -->
      <div class="col">
        <div class="ep-stat-frame p-3 h-100" style="border-color: #a47551;">
          <div class="d-flex align-items-center justify-content-between mb-2">
            <span class="small fw-medium text-secondary">Total Kelas</span>
            <span
              class="rounded-2 d-inline-flex align-items-center justify-content-center"
              style="width: 28px; height: 28px; background-color: #f6efe8; color: #8c5a32;"
            >
              <i class="bi bi-diagram-3-fill small"></i>
            </span>
          </div>
          <div class="fs-2 fw-bold font-mono-tabular mb-1 text-dark">
            {{ loading ? '—' : stats.total_kelas }}
          </div>
          <div class="small text-secondary">Rombel aktif</div>
        </div>
      </div>

      <!-- Kandidat (Emas / Kacu Kuning Pramuka) -->
      <div class="col">
        <div class="ep-stat-frame p-3 h-100" style="border-color: #b45309;">
          <div class="d-flex align-items-center justify-content-between mb-2">
            <span class="small fw-medium text-secondary">Kandidat</span>
            <span
              class="rounded-2 d-inline-flex align-items-center justify-content-center"
              style="width: 28px; height: 28px; background-color: #fef3c7; color: #b45309;"
            >
              <i class="bi bi-person-badge-fill small"></i>
            </span>
          </div>
          <div class="fs-2 fw-bold font-mono-tabular mb-1 text-dark">
            {{ loading ? '—' : stats.total_kandidat }}
          </div>
          <div class="small text-secondary">Pasangan calon</div>
        </div>
      </div>

      <!-- Sudah Memilih (Hijau Rimba Pramuka) -->
      <div class="col">
        <div class="ep-stat-frame p-3 h-100" style="border-color: #166534;">
          <div class="d-flex align-items-center justify-content-between mb-2">
            <span class="small fw-medium text-secondary">Sudah Memilih</span>
            <span
              class="rounded-2 d-inline-flex align-items-center justify-content-center"
              style="width: 28px; height: 28px; background-color: #ecfdf5; color: #166534;"
            >
              <i class="bi bi-check-circle-fill small"></i>
            </span>
          </div>
          <div class="fs-2 fw-bold font-mono-tabular mb-1" style="color: #166534;">
            {{ loading ? '—' : stats.sudah_memilih }}
          </div>
          <div class="small text-secondary">Suara masuk</div>
        </div>
      </div>

      <!-- Belum Memilih (Merah Kacu Pramuka) -->
      <div class="col">
        <div class="ep-stat-frame p-3 h-100" style="border-color: #991b1b;">
          <div class="d-flex align-items-center justify-content-between mb-2">
            <span class="small fw-medium text-secondary">Belum Memilih</span>
            <span
              class="rounded-2 d-inline-flex align-items-center justify-content-center"
              style="width: 28px; height: 28px; background-color: #fef2f2; color: #b91c1c;"
            >
              <i class="bi bi-clock-fill small"></i>
            </span>
          </div>
          <div class="fs-2 fw-bold font-mono-tabular mb-1" style="color: #b91c1c;">
            {{ loading ? '—' : stats.belum_memilih }}
          </div>
          <div class="small text-secondary">Sisa hak suara</div>
        </div>
      </div>

      <!-- Partisipasi (Coklat Pramuka Gelap + Progress Bar) -->
      <div class="col">
        <div class="ep-stat-frame p-3 h-100 d-flex flex-column" style="border-color: #5c341d;">
          <div class="d-flex align-items-center justify-content-between mb-2">
            <span class="small fw-medium text-secondary">Partisipasi</span>
            <span
              class="rounded-2 d-inline-flex align-items-center justify-content-center"
              style="width: 28px; height: 28px; background-color: #f5ebe4; color: #6b3e26;"
            >
              <i class="bi bi-pie-chart-fill small"></i>
            </span>
          </div>
          <div class="fs-2 fw-bold font-mono-tabular mb-2" style="color: #6b3e26;">
            {{ loading ? '—' : `${stats.partisipasi_persen}%` }}
          </div>
          <div
            class="progress mt-auto"
            style="height: 5px; background-color: #e2e8f0;"
            role="progressbar"
            :aria-valuenow="stats.partisipasi_persen"
            aria-valuemin="0"
            aria-valuemax="100"
          >
            <div
              class="progress-bar"
              style="background-color: #6b3e26;"
              :style="{ width: `${stats.partisipasi_persen}%` }"
            ></div>
          </div>
        </div>
      </div>
    </div>

    <!-- Tabel Partisipasi Pemilih per Kelas -->
    <div class="ep-card overflow-hidden">
      <div class="px-4 py-3 border-bottom d-flex flex-wrap justify-content-between align-items-center gap-2 bg-white">
        <div>
          <h3 class="h6 fw-bold mb-0">Partisipasi Pemilih per Kelas</h3>
          <div class="small text-secondary">
            Menampilkan jumlah keikutsertaan siswa tanpa membuka pilihan kandidat.
          </div>
        </div>
        <RouterLink to="/admin/siswa" class="small text-decoration-none fw-semibold" style="color: #6b3e26;">
          Kelola Siswa &rarr;
        </RouterLink>
      </div>

      <div class="table-responsive">
        <table class="table ep-table mb-0">
          <thead>
            <tr>
              <th class="ps-4">Nama Kelas</th>
              <th>Tingkat</th>
              <th class="text-end">Total Siswa</th>
              <th class="text-end">Sudah Memilih</th>
              <th class="text-end">Belum Memilih</th>
              <th class="text-end pe-4">Partisipasi</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="loading">
              <td colspan="6" class="text-center py-4 text-secondary">Memuat data partisipasi...</td>
            </tr>
            <tr v-else-if="stats.per_kelas.length === 0">
              <td colspan="6" class="text-center py-4 text-secondary">
                Belum ada data kelas. Tambahkan kelas terlebih dahulu melalui menu Kelas.
              </td>
            </tr>
            <tr v-for="row in stats.per_kelas" :key="row.id">
              <td class="ps-4 fw-semibold">{{ row.nama_kelas }}</td>
              <td class="text-secondary">{{ row.tingkat || '—' }}</td>
              <td class="text-end font-mono-tabular fw-semibold">{{ row.total_siswa }}</td>
              <td class="text-end font-mono-tabular fw-semibold" style="color: #16a34a;">
                {{ row.sudah_memilih }}
              </td>
              <td class="text-end font-mono-tabular fw-semibold" style="color: #d97706;">
                {{ row.belum_memilih }}
              </td>
              <td class="text-end pe-4 font-mono-tabular fw-semibold">{{ row.partisipasi_persen }}%</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>
