<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { useRoute, useRouter } from 'vue-router';
import { Offcanvas } from 'bootstrap';
import SchoolBrandLogo from '@/components/SchoolBrandLogo.vue';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore, clearAdminSession } from '@/stores/appStore';

const route = useRoute();
const router = useRouter();
const offcanvasEl = ref<HTMLElement | null>(null);
let offcanvasInstance: Offcanvas | null = null;

const navItems = [
  { to: '/admin/beranda', label: 'Beranda', icon: 'bi-grid-1x2' },
  { to: '/admin/kelas', label: 'Kelas', icon: 'bi-building' },
  { to: '/admin/siswa', label: 'Siswa/User', icon: 'bi-people' },
  { to: '/admin/kandidat', label: 'Calon Kandidat', icon: 'bi-person-badge' },
  { to: '/admin/perolehan-suara', label: 'Perolehan Suara', icon: 'bi-bar-chart-line' },
  { to: '/admin/pengaturan', label: 'Pengaturan', icon: 'bi-gear' },
];

const currentPageTitle = computed(() => {
  return String(route.meta.title || 'Panel Admin');
});

onMounted(() => {
  if (offcanvasEl.value) {
    offcanvasInstance = new Offcanvas(offcanvasEl.value);
  }
});

function openMobileNav() {
  offcanvasInstance?.show();
}

function closeMobileNav() {
  offcanvasInstance?.hide();
}

async function handleLogout() {
  const token = appStore.adminToken;
  clearAdminSession();
  closeMobileNav();
  if (token) {
    try {
      await epramukaApi.adminLogout(token);
    } catch {
      // Ignore network errors on logout after local token clearance
    }
  }
  await router.replace('/admin/login');
}
</script>

<template>
  <div class="ep-admin-shell">
    <!-- Desktop Sidebar -->
    <aside class="ep-sidebar d-none d-lg-flex p-3">
      <div class="d-flex align-items-center gap-3 px-2 py-2 mb-3 border-bottom border-secondary border-opacity-25 pb-3">
        <SchoolBrandLogo :logo-url="appStore.pengaturan.logo_url" :size="40" />
        <div class="min-w-0">
          <div class="fw-bold text-white text-truncate">ePramuka</div>
          <div class="small text-secondary text-truncate" style="color: #94a3b8 !important;">
            {{ appStore.pengaturan.periode_pemilihan }}
          </div>
        </div>
      </div>

      <nav class="d-flex flex-column gap-1 flex-grow-1" aria-label="Navigasi Admin">
        <RouterLink
          v-for="item in navItems"
          :key="item.to"
          :to="item.to"
          class="ep-sidebar-link"
          active-class="active"
        >
          <i class="bi" :class="item.icon"></i>
          <span>{{ item.label }}</span>
        </RouterLink>
      </nav>

      <div class="pt-3 mt-3 border-top border-secondary border-opacity-25">
        <div class="px-2 mb-2 small" style="color: #94a3b8;">
          <div class="fw-semibold text-white text-truncate">
            {{ appStore.adminUser?.nama_lengkap || 'Administrator' }}
          </div>
          <div class="text-truncate">@{{ appStore.adminUser?.username }}</div>
        </div>
        <button
          type="button"
          class="ep-sidebar-link w-100 border-0 bg-transparent text-start text-danger-emphasis"
          style="color: #fca5a5 !important;"
          @click="handleLogout"
        >
          <i class="bi bi-box-arrow-left"></i>
          <span>Keluar</span>
        </button>
      </div>
    </aside>

    <!-- Mobile / Tablet Offcanvas Sidebar -->
    <div
      ref="offcanvasEl"
      class="offcanvas offcanvas-start text-bg-dark"
      tabindex="-1"
      aria-labelledby="mobileSidebarLabel"
      style="width: 272px; background-color: #0f172a !important;"
    >
      <div class="offcanvas-header border-bottom border-secondary border-opacity-25">
        <div class="d-flex align-items-center gap-2 min-w-0">
          <SchoolBrandLogo :logo-url="appStore.pengaturan.logo_url" :size="36" />
          <div class="min-w-0">
            <h6 id="mobileSidebarLabel" class="offcanvas-title fw-bold mb-0">ePramuka</h6>
            <div class="small" style="color: #94a3b8;">{{ appStore.pengaturan.periode_pemilihan }}</div>
          </div>
        </div>
        <button
          type="button"
          class="btn-close btn-close-white"
          aria-label="Tutup menu"
          @click="closeMobileNav"
        ></button>
      </div>
      <div class="offcanvas-body d-flex flex-column p-3">
        <nav class="d-flex flex-column gap-1 flex-grow-1">
          <RouterLink
            v-for="item in navItems"
            :key="item.to"
            :to="item.to"
            class="ep-sidebar-link"
            active-class="active"
            @click="closeMobileNav"
          >
            <i class="bi" :class="item.icon"></i>
            <span>{{ item.label }}</span>
          </RouterLink>
        </nav>

        <div class="pt-3 mt-3 border-top border-secondary border-opacity-25">
          <button
            type="button"
            class="ep-sidebar-link w-100 border-0 bg-transparent text-start"
            style="color: #fca5a5 !important;"
            @click="handleLogout"
          >
            <i class="bi bi-box-arrow-left"></i>
            <span>Keluar</span>
          </button>
        </div>
      </div>
    </div>

    <!-- Main Content Area -->
    <div class="ep-main-content">
      <header class="ep-topbar px-3 px-lg-4 d-flex align-items-center justify-content-between gap-3">
        <div class="d-flex align-items-center gap-3 min-w-0">
          <button
            type="button"
            class="btn ep-btn-outline btn-sm d-lg-none px-2 py-1"
            aria-label="Buka menu navigasi"
            @click="openMobileNav"
          >
            <i class="bi bi-list fs-5"></i>
          </button>
          <div class="min-w-0">
            <h1 class="h5 fw-bold mb-0 text-truncate">{{ currentPageTitle }}</h1>
          </div>
        </div>

        <div class="d-flex align-items-center gap-3 flex-shrink-0">
          <div class="text-end d-none sm-block d-sm-block">
            <div class="small fw-semibold text-dark text-truncate" style="max-width: 240px;">
              {{ appStore.pengaturan.nama_sekolah }}
            </div>
            <div class="text-secondary" style="font-size: 0.75rem;">
              Periode {{ appStore.pengaturan.periode_pemilihan }}
            </div>
          </div>
          <RouterLink to="/login" class="btn ep-btn-outline btn-sm text-nowrap">
            <i class="bi bi-person-check me-1"></i>Portal Pemilih
          </RouterLink>
        </div>
      </header>

      <main class="p-3 p-lg-4 flex-grow-1">
        <RouterView />
      </main>
    </div>
  </div>
</template>
