<script setup lang="ts">
import { ref } from 'vue';
import schemaSql from '../../supabase/schema.sql?raw';
import seedSql from '../../supabase/seed.sql?raw';
import { epramukaApi } from '@/services/epramukaApi';

const emit = defineEmits<{
  (e: 'rechecked'): void;
}>();

const copiedSchema = ref(false);
const copiedSeed = ref(false);
const checking = ref(false);
const checkError = ref('');

async function copyText(text: string, type: 'schema' | 'seed') {
  try {
    await navigator.clipboard.writeText(text);
    if (type === 'schema') {
      copiedSchema.value = true;
      setTimeout(() => (copiedSchema.value = false), 2500);
    } else {
      copiedSeed.value = true;
      setTimeout(() => (copiedSeed.value = false), 2500);
    }
  } catch {
    checkError.value = 'Tidak dapat menyalin otomatis. Silakan salin file supabase/schema.sql secara manual.';
  }
}

async function recheckDatabase() {
  checking.value = true;
  checkError.value = '';
  try {
    await epramukaApi.fetchPengaturan();
    emit('rechecked');
  } catch {
    checkError.value = 'Tabel atau fungsi RPC belum terdeteksi di Supabase. Pastikan SQL Editor sudah berhasil dijalankan.';
  } finally {
    checking.value = false;
  }
}
</script>

<template>
  <div class="ep-card p-4 mb-4 bg-white">
    <div class="d-flex flex-column flex-md-row align-items-start justify-content-between gap-3">
      <div>
        <div class="d-flex align-items-center gap-2 mb-2">
          <i class="bi bi-database-exclamation text-warning fs-5"></i>
          <h5 class="mb-0 fw-bold">Inisialisasi Database Supabase Diperlukan</h5>
        </div>
        <p class="text-secondary mb-2" style="max-width: 68ch;">
          Aplikasi sudah terhubung ke proyek Supabase Anda, namun tabel dan fungsi keamanan voting belum dibuat.
          Salin skrip SQL di bawah ini lalu jalankan pada <strong>Supabase Dashboard &rarr; SQL Editor</strong>.
        </p>
        <p v-if="checkError" class="text-danger small mb-2">
          <i class="bi bi-exclamation-circle me-1"></i>{{ checkError }}
        </p>
      </div>
      <div class="d-flex flex-wrap gap-2 flex-shrink-0">
        <button
          type="button"
          class="btn ep-btn-primary btn-sm px-3 py-2"
          @click="copyText(schemaSql, 'schema')"
        >
          <i class="bi me-1" :class="copiedSchema ? 'bi-check2' : 'bi-clipboard'"></i>
          {{ copiedSchema ? 'Schema Tersalin' : 'Salin Schema SQL' }}
        </button>
        <button
          type="button"
          class="btn ep-btn-outline btn-sm px-3 py-2"
          @click="copyText(seedSql, 'seed')"
        >
          <i class="bi me-1" :class="copiedSeed ? 'bi-check2' : 'bi-file-earmark-code'"></i>
          {{ copiedSeed ? 'Seed Tersalin' : 'Salin Data Contoh (Opsional)' }}
        </button>
        <button
          type="button"
          class="btn ep-btn-outline btn-sm px-3 py-2"
          :disabled="checking"
          @click="recheckDatabase"
        >
          <span v-if="checking" class="spinner-border spinner-border-sm me-1"></span>
          <i v-else class="bi bi-arrow-clockwise me-1"></i>
          Periksa Koneksi
        </button>
      </div>
    </div>
  </div>
</template>
