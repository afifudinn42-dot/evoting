<script setup lang="ts">
import { computed, ref, watch } from 'vue';

const props = withDefaults(
  defineProps<{
    logoUrl?: string | null;
    alt?: string;
    size?: number;
  }>(),
  {
    logoUrl: null,
    alt: 'Logo Sekolah',
    size: 42,
  }
);

const DEFAULT_EMBLEM = '/assets/aistudio/WhatsApp_Image_2026-12-10_at_08.17.36_b8b6280a.jpeg';
const failed = ref(false);

watch(
  () => props.logoUrl,
  () => {
    failed.value = false;
  }
);

const resolvedSrc = computed(() => {
  if (!props.logoUrl || failed.value) return DEFAULT_EMBLEM;
  return props.logoUrl;
});
</script>

<template>
  <img
    :src="resolvedSrc"
    :alt="alt"
    referrerpolicy="no-referrer"
    class="rounded-2 border bg-white object-fit-contain p-1 flex-shrink-0"
    :style="{ width: `${size}px`, height: `${size}px` }"
    @error="failed = true"
  />
</template>
