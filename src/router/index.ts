import { createRouter, createWebHistory, type RouteRecordRaw } from 'vue-router';
import { appStore } from '@/stores/appStore';

const routes: RouteRecordRaw[] = [
  {
    path: '/',
    redirect: '/login',
  },
  {
    path: '/login',
    name: 'siswa-login',
    component: () => import('@/views/siswa/SiswaLoginView.vue'),
    meta: { title: 'Login Pemilih' },
  },
  {
    path: '/pemilih',
    name: 'siswa-dashboard',
    component: () => import('@/views/siswa/SiswaDashboardView.vue'),
    meta: { requiresVoter: true, title: 'Biodata & Status Hak Suara' },
  },
  {
    path: '/pemilih/pilih',
    name: 'siswa-vote',
    component: () => import('@/views/siswa/SiswaVoteView.vue'),
    meta: { requiresVoter: true, mustNotHaveVoted: true, title: 'Surat Suara Kandidat' },
  },
  {
    path: '/admin/login',
    name: 'admin-login',
    component: () => import('@/views/admin/AdminLoginView.vue'),
    meta: { title: 'Login Admin' },
  },
  {
    path: '/admin',
    component: () => import('@/layouts/AdminLayout.vue'),
    meta: { requiresAdmin: true },
    children: [
      {
        path: '',
        redirect: '/admin/beranda',
      },
      {
        path: 'beranda',
        name: 'admin-beranda',
        component: () => import('@/views/admin/AdminBerandaView.vue'),
        meta: { title: 'Beranda' },
      },
      {
        path: 'kelas',
        name: 'admin-kelas',
        component: () => import('@/views/admin/AdminKelasView.vue'),
        meta: { title: 'Kelas' },
      },
      {
        path: 'siswa',
        name: 'admin-siswa',
        component: () => import('@/views/admin/AdminSiswaView.vue'),
        meta: { title: 'Siswa / User' },
      },
      {
        path: 'kandidat',
        name: 'admin-kandidat',
        component: () => import('@/views/admin/AdminKandidatView.vue'),
        meta: { title: 'Calon Kandidat' },
      },
      {
        path: 'perolehan-suara',
        name: 'admin-perolehan-suara',
        component: () => import('@/views/admin/AdminPerolehanSuaraView.vue'),
        meta: { title: 'Perolehan Suara' },
      },
      {
        path: 'pengaturan',
        name: 'admin-pengaturan',
        component: () => import('@/views/admin/AdminPengaturanView.vue'),
        meta: { title: 'Pengaturan' },
      },
    ],
  },
  {
    path: '/:pathMatch(.*)*',
    redirect: '/login',
  },
];

const router = createRouter({
  history: createWebHistory(),
  routes,
  scrollBehavior() {
    return { top: 0 };
  },
});

router.beforeEach((to) => {
  if (to.meta.requiresAdmin) {
    if (!appStore.adminToken || !appStore.adminUser) {
      return { name: 'admin-login', query: { redirect: to.fullPath } };
    }
  }

  if (to.name === 'admin-login' && appStore.adminToken && appStore.adminUser) {
    return { name: 'admin-beranda' };
  }

  if (to.meta.requiresVoter) {
    if (!appStore.voterToken || !appStore.voterProfile) {
      return { name: 'siswa-login' };
    }
    if (to.meta.mustNotHaveVoted && appStore.voterProfile.sudah_memilih) {
      return { name: 'siswa-dashboard' };
    }
  }

  const pageTitle = to.meta.title ? `${String(to.meta.title)} · ePramuka` : 'ePramuka';
  document.title = pageTitle;
  return true;
});

export default router;
