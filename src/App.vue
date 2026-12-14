<script setup lang="ts">
import { onMounted } from 'vue';
import { isSupabaseConfigured } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';

onMounted(() => {
  if (isSupabaseConfigured) {
    epramukaApi.fetchPengaturan().catch(() => null);
  }
});
</script>

<template>
  <div v-if="!isSupabaseConfigured" class="min-vh-100 d-flex align-items-center justify-content-center p-3">
    <div class="ep-card p-4 p-md-5 bg-white" style="max-width: 560px;">
      <div class="d-flex align-items-center gap-2 mb-3">
        <i class="bi bi-gear-wide-connected text-warning fs-4"></i>
        <h1 class="h5 fw-bold mb-0">Konfigurasi Supabase Diperlukan untuk Publish</h1>
      </div>
      <p class="small text-secondary mb-3">
        Variabel lingkungan <code>VITE_SUPABASE_URL</code> dan <code>VITE_SUPABASE_ANON_KEY</code> belum tersedia
        pada build publikasi ini. File <code>.env</code> lokal tidak ikut terbawa saat aplikasi dipublish.
      </p>
      <ol class="small text-secondary ps-3 mb-0">
        <li class="mb-1">Buka menu <strong>Settings &rarr; Secrets</strong> di AI Studio.</li>
        <li class="mb-1">Tambahkan secret <code>VITE_SUPABASE_URL</code> dan <code>VITE_SUPABASE_ANON_KEY</code>.</li>
        <li>Lakukan <strong>Publish</strong> ulang agar variabel terbaca pada hasil build.</li>
      </ol>
    </div>
  </div>
  <RouterView v-else />
</template>
