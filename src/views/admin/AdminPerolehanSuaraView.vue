<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, ref } from 'vue';
import {
  ArcElement,
  BarController,
  BarElement,
  CategoryScale,
  Chart,
  DoughnutController,
  Legend,
  LinearScale,
  Tooltip,
} from 'chart.js';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore } from '@/stores/appStore';
import type { PerolehanSuaraResponse } from '@/types';

Chart.register(
  BarController,
  BarElement,
  CategoryScale,
  LinearScale,
  DoughnutController,
  ArcElement,
  Tooltip,
  Legend
);

const loading = ref(true);
const errorMessage = ref('');
const result = ref<PerolehanSuaraResponse>({
  total_suara: 0,
  total_siswa: 0,
  kandidat: [],
});

const barCanvas = ref<HTMLCanvasElement | null>(null);
const doughnutCanvas = ref<HTMLCanvasElement | null>(null);
let barChart: Chart | null = null;
let doughnutChart: Chart | null = null;

const chartPalette = ['#14532d', '#b45309', '#0369a1', '#475569', '#0f766e', '#7c2d12'];

const partisipasiPersen = computed(() => {
  if (result.value.total_siswa <= 0) return '0.0';
  return ((result.value.total_suara / result.value.total_siswa) * 100).toFixed(1);
});

function destroyCharts() {
  barChart?.destroy();
  doughnutChart?.destroy();
  barChart = null;
  doughnutChart = null;
}

function renderCharts() {
  destroyCharts();
  if (result.value.kandidat.length === 0) return;

  const labels = result.value.kandidat.map(
    (k) => `No. ${k.nomor_urut} · ${k.nama_ketua} & ${k.nama_wakil}`
  );
  const shortLabels = result.value.kandidat.map((k) => `Paslon ${k.nomor_urut}`);
  const counts = result.value.kandidat.map((k) => k.jumlah_suara);
  const colors = result.value.kandidat.map((_, i) => chartPalette[i % chartPalette.length]);

  if (barCanvas.value) {
    barChart = new Chart(barCanvas.value, {
      type: 'bar',
      data: {
        labels: shortLabels,
        datasets: [
          {
            label: 'Jumlah Suara',
            data: counts,
            backgroundColor: colors,
            borderRadius: 6,
            maxBarThickness: 54,
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        plugins: {
          legend: { display: false },
          tooltip: {
            callbacks: {
              title: (items) => labels[items[0]?.dataIndex ?? 0] || '',
              label: (ctx) => ` ${ctx.parsed.y} suara`,
            },
          },
        },
        scales: {
          y: {
            beginAtZero: true,
            ticks: { precision: 0 },
            grid: { color: '#e2e8f0' },
          },
          x: {
            grid: { display: false },
          },
        },
      },
    });
  }

  if (doughnutCanvas.value) {
    doughnutChart = new Chart(doughnutCanvas.value, {
      type: 'doughnut',
      data: {
        labels: shortLabels,
        datasets: [
          {
            data: counts,
            backgroundColor: colors,
            borderWidth: 2,
            borderColor: '#ffffff',
          },
        ],
      },
      options: {
        responsive: true,
        maintainAspectRatio: false,
        cutout: '64%',
        plugins: {
          legend: {
            position: 'bottom',
            labels: { boxWidth: 12, padding: 16 },
          },
        },
      },
    });
  }
}

async function loadTally() {
  if (!appStore.adminToken) return;
  loading.value = true;
  errorMessage.value = '';
  try {
    result.value = await epramukaApi.getPerolehanSuara(appStore.adminToken);
    await nextTick();
    renderCharts();
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Gagal memuat perolehan suara.');
  } finally {
    loading.value = false;
  }
}

onMounted(() => {
  loadTally();
});

onBeforeUnmount(() => {
  destroyCharts();
});
</script>

<template>
  <div>
    <div class="d-flex flex-wrap align-items-center justify-content-between gap-3 mb-4">
      <div>
        <h2 class="h5 fw-bold mb-1">Rekapitulasi Perolehan Suara</h2>
        <p class="text-secondary small mb-0">
          Hasil dihitung langsung dari kotak suara anonim. Identitas pemilih tetap terpisah dan rahasia.
        </p>
      </div>
      <button type="button" class="btn ep-btn-outline btn-sm px-3" :disabled="loading" @click="loadTally">
        <i class="bi bi-arrow-clockwise me-1"></i>Perbarui Suara
      </button>
    </div>

    <div v-if="errorMessage" class="alert alert-danger small mb-4">
      <i class="bi bi-exclamation-triangle me-2"></i>{{ errorMessage }}
    </div>

    <div class="row g-3 mb-4">
      <div class="col-12 col-md-4">
        <div class="ep-card p-3">
          <div class="small text-secondary fw-medium mb-1">Total Suara Masuk</div>
          <div class="fs-2 fw-bold font-mono-tabular" style="color: var(--ep-pine);">
            {{ loading ? '—' : result.total_suara }}
          </div>
        </div>
      </div>
      <div class="col-12 col-md-4">
        <div class="ep-card p-3">
          <div class="small text-secondary fw-medium mb-1">Total Pemilih Terdaftar</div>
          <div class="fs-2 fw-bold font-mono-tabular">
            {{ loading ? '—' : result.total_siswa }}
          </div>
        </div>
      </div>
      <div class="col-12 col-md-4">
        <div class="ep-card p-3">
          <div class="small text-secondary fw-medium mb-1">Tingkat Partisipasi</div>
          <div class="fs-2 fw-bold font-mono-tabular">
            {{ loading ? '—' : `${partisipasiPersen}%` }}
          </div>
        </div>
      </div>
    </div>

    <!-- Grafik Perolehan Suara -->
    <div v-if="result.kandidat.length > 0" class="row g-4 mb-4">
      <div class="col-12 col-lg-7">
        <div class="ep-card p-4 h-100">
          <h3 class="h6 fw-bold mb-3">Grafik Batang Perolehan Suara</h3>
          <div style="height: 280px;">
            <canvas ref="barCanvas"></canvas>
          </div>
        </div>
      </div>
      <div class="col-12 col-lg-5">
        <div class="ep-card p-4 h-100">
          <h3 class="h6 fw-bold mb-3">Proporsi Suara Kandidat</h3>
          <div style="height: 280px;">
            <canvas ref="doughnutCanvas"></canvas>
          </div>
        </div>
      </div>
    </div>

    <!-- Tabel Rekapitulasi -->
    <div class="ep-card overflow-hidden">
      <div class="px-4 py-3 border-bottom">
        <h3 class="h6 fw-bold mb-0">Rincian Suara per Kandidat</h3>
      </div>

      <div class="table-responsive">
        <table class="table ep-table mb-0">
          <thead>
            <tr>
              <th class="ps-4" style="width: 110px;">No. Urut</th>
              <th>Pasangan Calon</th>
              <th style="width: 240px;">Visualisasi</th>
              <th class="text-end">Perolehan Suara</th>
              <th class="text-end pe-4">Persentase</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="loading">
              <td colspan="5" class="text-center py-4 text-secondary">Menghitung suara...</td>
            </tr>
            <tr v-else-if="result.kandidat.length === 0">
              <td colspan="5" class="text-center py-4 text-secondary">Belum ada kandidat terdaftar.</td>
            </tr>
            <tr v-for="k in result.kandidat" :key="k.id">
              <td class="ps-4 font-mono-tabular fw-bold">{{ k.nomor_urut }}</td>
              <td>
                <div class="fw-semibold">{{ k.nama_ketua }} &amp; {{ k.nama_wakil }}</div>
                <div v-if="k.slogan" class="small text-secondary">{{ k.slogan }}</div>
              </td>
              <td>
                <div class="progress" style="height: 8px; background-color: #e2e8f0;">
                  <div
                    class="progress-bar"
                    style="background-color: #166534;"
                    :style="{ width: `${k.persentase}%` }"
                  ></div>
                </div>
              </td>
              <td class="text-end font-mono-tabular fw-bold">{{ k.jumlah_suara }}</td>
              <td class="text-end pe-4 font-mono-tabular fw-semibold">{{ k.persentase }}%</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>
  </div>
</template>
