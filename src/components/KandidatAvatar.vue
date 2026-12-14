<script setup lang="ts">
import { computed, ref, watch } from 'vue';

const props = withDefaults(
  defineProps<{
    fotoUrl?: string | null;
    nomorUrut: number;
    namaKetua: string;
    namaWakil: string;
    heightClass?: string;
    showOverlayLabel?: boolean;
  }>(),
  {
    fotoUrl: null,
    heightClass: 'ep-kandidat-photo',
    showOverlayLabel: false,
  }
);

const failed = ref(false);

watch(
  () => props.fotoUrl,
  () => {
    failed.value = false;
  }
);

const hasValidPhoto = computed(() => Boolean(props.fotoUrl && !failed.value));

const initials = computed(() => {
  const k = props.namaKetua?.trim().charAt(0)?.toUpperCase() || 'K';
  const w = props.namaWakil?.trim().charAt(0)?.toUpperCase() || 'W';
  return `${k}${w}`;
});
</script>

<template>
  <div class="position-relative overflow-hidden bg-light" :class="heightClass">
    <img
      v-if="hasValidPhoto"
      :src="fotoUrl!"
      :alt="`Pasangan Calon Nomor Urut ${nomorUrut}: ${namaKetua} & ${namaWakil}`"
      referrerpolicy="no-referrer"
      class="w-100 h-100 object-fit-cover"
      @error="failed = true"
    />
    <div
      v-else
      class="w-100 h-100 d-flex flex-column align-items-center justify-content-center text-center px-3"
      style="background: linear-gradient(135deg, #f5ebe4 0%, #e7dccf 100%); color: #5c341d;"
    >
      <div
        class="rounded-circle d-flex align-items-center justify-content-center fw-bold mb-2 border"
        style="width: 64px; height: 64px; background-color: #ffffff; border-color: #c29d76 !important; font-size: 1.25rem;"
      >
        {{ initials }}
      </div>
      <span v-if="!showOverlayLabel" class="small fw-medium" style="color: #6b3e26;">
        Paslon No. {{ nomorUrut }}
      </span>
    </div>

    <div
      v-if="showOverlayLabel"
      class="position-absolute bottom-0 start-0 end-0 px-3 py-2 text-center text-white fw-bold small"
      style="background: linear-gradient(to top, rgba(15, 23, 42, 0.88) 0%, rgba(15, 23, 42, 0.45) 65%, rgba(15, 23, 42, 0) 100%);"
    >
      Paslon No. {{ nomorUrut }}
    </div>
  </div>
</template>
