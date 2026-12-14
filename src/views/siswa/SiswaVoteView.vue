<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from 'vue';
import { useRouter } from 'vue-router';
import { Modal } from 'bootstrap';
import KandidatAvatar from '@/components/KandidatAvatar.vue';
import SchoolBrandLogo from '@/components/SchoolBrandLogo.vue';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore, clearVoterSession, setVoterSession } from '@/stores/appStore';
import type { Kandidat } from '@/types';

const router = useRouter();

const loading = ref(true);
const kandidatList = ref<Kandidat[]>([]);
const errorMessage = ref('');

const selectedKandidat = ref<Kandidat | null>(null);
const confirmModalEl = ref<HTMLElement | null>(null);
let confirmModal: Modal | null = null;

const submitting = ref(false);
const voteSuccess = ref(false);
const successText = ref('Suara Anda berhasil dicatat, terima kasih telah berpartisipasi');
const countdown = ref(4);
let countdownTimer: ReturnType<typeof setInterval> | null = null;
let redirectTimer: ReturnType<typeof setTimeout> | null = null;

onMounted(async () => {
  if (confirmModalEl.value) {
    confirmModal = new Modal(confirmModalEl.value);
  }

  if (!appStore.voterToken) {
    await router.replace('/login');
    return;
  }

  loading.value = true;
  errorMessage.value = '';
  try {
    const profile = await epramukaApi.siswaGetProfile(appStore.voterToken);
    setVoterSession(appStore.voterToken, profile);
    if (profile.sudah_memilih) {
      await router.replace('/pemilih');
      return;
    }

    kandidatList.value = await epramukaApi.fetchPublicKandidat();
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Gagal memuat surat suara.');
  } finally {
    loading.value = false;
  }
});

onBeforeUnmount(() => {
  if (countdownTimer) clearInterval(countdownTimer);
  if (redirectTimer) clearTimeout(redirectTimer);
});

function openConfirmation(k: Kandidat) {
  selectedKandidat.value = k;
  errorMessage.value = '';
  confirmModal?.show();
}

function startPostVoteRedirect() {
  countdown.value = 4;
  countdownTimer = setInterval(() => {
    if (countdown.value > 1) {
      countdown.value -= 1;
    }
  }, 1000);

  redirectTimer = setTimeout(async () => {
    if (countdownTimer) clearInterval(countdownTimer);
    clearVoterSession();
    await router.replace('/login');
  }, 4000);
}

async function submitVote() {
  if (!appStore.voterToken || !selectedKandidat.value || submitting.value) return;

  submitting.value = true;
  errorMessage.value = '';
  try {
    const res = await epramukaApi.siswaSubmitVote(appStore.voterToken, selectedKandidat.value.id);
    confirmModal?.hide();
    successText.value =
      res?.message || 'Suara Anda berhasil dicatat, terima kasih telah berpartisipasi';
    voteSuccess.value = true;
    startPostVoteRedirect();
  } catch (err) {
    confirmModal?.hide();
    const msg = extractErrorMessage(err, 'Gagal menyimpan suara Anda.');
    errorMessage.value = msg;
    if (msg.toLowerCase().includes('sudah menggunakan hak suara') && appStore.voterProfile) {
      setVoterSession(appStore.voterToken, {
        ...appStore.voterProfile,
        sudah_memilih: true,
      });
      await router.replace('/pemilih');
    }
  } finally {
    submitting.value = false;
  }
}
</script>

<template>
  <div class="min-vh-100 d-flex flex-column">
    <header class="ep-topbar px-3 px-md-4 bg-white">
      <div class="container d-flex align-items-center justify-content-between gap-3 py-2" style="max-width: 1140px;">
        <div class="d-flex align-items-center gap-3 min-w-0">
          <SchoolBrandLogo :logo-url="appStore.pengaturan.logo_url" :size="40" />
          <div class="min-w-0">
            <div class="fw-bold text-dark text-truncate">{{ appStore.pengaturan.nama_sekolah }}</div>
            <div class="small text-secondary text-truncate">
              {{ appStore.pengaturan.judul_pemilihan }} &middot; {{ appStore.pengaturan.periode_pemilihan }}
            </div>
          </div>
        </div>

        <RouterLink
          v-if="!voteSuccess"
          to="/pemilih"
          class="btn ep-btn-outline btn-sm text-nowrap"
        >
          <i class="bi bi-arrow-left me-1"></i>Kembali
        </RouterLink>
      </div>
    </header>

    <main class="container py-4 px-3 flex-grow-1 d-flex flex-column" style="max-width: 1140px;">
      <!-- Konfirmasi Setelah Berhasil Memilih (4 detik lalu auto-logout) -->
      <div v-if="voteSuccess" class="my-auto mx-auto w-100" style="max-width: 560px;">
        <div class="ep-card p-4 p-md-5 text-center bg-white">
          <div
            class="rounded-circle mx-auto mb-3 d-flex align-items-center justify-content-center"
            style="width: 72px; height: 72px; background-color: #ecfdf5; color: #166534;"
          >
            <i class="bi bi-check-lg fs-1"></i>
          </div>
          <h1 class="h4 fw-bold mb-2">{{ successText }}</h1>
          <p class="text-secondary small mb-4">
            Pilihan Anda telah tersimpan secara anonim. Anda akan otomatis kembali ke halaman login dalam
            <strong class="font-mono-tabular text-dark">{{ countdown }}</strong> detik.
          </p>
          <div class="progress mx-auto" style="height: 6px; max-width: 280px; background-color: #e2e8f0;">
            <div
              class="progress-bar"
              style="background-color: #166534; transition: width 1s linear;"
              :style="{ width: `${((5 - countdown) / 4) * 100}%` }"
            ></div>
          </div>
        </div>
      </div>

      <!-- Daftar Kandidat -->
      <template v-else>
        <div class="mb-4">
          <h1 class="h4 fw-bold mb-1">Pilih Calon Ketua &amp; Wakil Ketua</h1>
          <p class="text-secondary small mb-0">
            Pemilih: <strong>{{ appStore.voterProfile?.nama }}</strong> ({{ appStore.voterProfile?.nama_kelas }}) &middot;
            Pilih satu pasangan calon di bawah ini.
          </p>
        </div>

        <div v-if="errorMessage" class="alert alert-danger small mb-4">
          <i class="bi bi-exclamation-triangle me-2"></i>{{ errorMessage }}
        </div>

        <div v-if="loading" class="ep-card p-5 text-center text-secondary bg-white">
          <div class="spinner-border spinner-border-sm me-2"></div>Memuat daftar kandidat...
        </div>

        <div v-else-if="kandidatList.length === 0" class="ep-card p-5 text-center bg-white">
          <i class="bi bi-person-badge fs-1 text-secondary d-block mb-2"></i>
          <h2 class="h5 fw-bold">Belum Ada Kandidat</h2>
          <p class="text-secondary small mb-0">Panitia belum menambahkan calon kandidat untuk periode ini.</p>
        </div>

        <div v-else class="row g-4">
          <div
            v-for="k in kandidatList"
            :key="k.id"
            :class="kandidatList.length <= 2 ? 'col-12 col-md-6' : 'col-12 col-md-6 col-lg-4'"
          >
            <div class="ep-card h-100 d-flex flex-column overflow-hidden bg-white">
              <div class="p-3 pb-0">
                <div class="rounded-3 overflow-hidden border" style="border-color: #d6c3ae !important;">
                  <KandidatAvatar
                    :foto-url="k.foto_url"
                    :nomor-urut="k.nomor_urut"
                    :nama-ketua="k.nama_ketua"
                    :nama-wakil="k.nama_wakil"
                    :show-overlay-label="true"
                  />
                </div>
              </div>

              <div class="p-3 p-md-4 d-flex flex-column flex-grow-1">
                <!-- Calon Ketua & Calon Wakil Side-by-Side -->
                <div class="row g-2 mb-3">
                  <div class="col-6">
                    <div class="p-2 px-3 rounded-2 h-100" style="background-color: #faf7f4; border: 1px solid #e6dacd;">
                      <div class="fw-semibold mb-1" style="font-size: 0.75rem; color: #6b3e26;">
                        Calon Ketua
                      </div>
                      <div class="fw-bold text-dark">{{ k.nama_ketua }}</div>
                    </div>
                  </div>
                  <div class="col-6">
                    <div class="p-2 px-3 rounded-2 h-100" style="background-color: #faf7f4; border: 1px solid #e6dacd;">
                      <div class="fw-semibold mb-1" style="font-size: 0.75rem; color: #b45309;">
                        Calon Wakil
                      </div>
                      <div class="fw-bold text-dark">{{ k.nama_wakil }}</div>
                    </div>
                  </div>
                </div>

                <!-- Slogan Terpusat -->
                <div
                  v-if="k.slogan"
                  class="py-2 px-3 rounded-2 text-center mb-3"
                  style="background-color: #fcfaf7; border: 1px solid #e6dacd;"
                >
                  <span class="small fst-italic fw-medium" style="color: #5c341d;">
                    "{{ k.slogan }}"
                  </span>
                </div>

                <!-- Visi -->
                <div class="mb-3 small">
                  <div class="fw-bold text-dark mb-1 d-flex align-items-center gap-1">
                    <i class="bi bi-eye" style="color: #6b3e26;"></i>
                    <span>Visi:</span>
                  </div>
                  <p class="text-secondary mb-0" style="white-space: pre-line;">{{ k.visi || '—' }}</p>
                </div>

                <!-- Misi Utama -->
                <div class="mb-4 small flex-grow-1">
                  <div class="fw-bold text-dark mb-1 d-flex align-items-center gap-1">
                    <i class="bi bi-check2-circle" style="color: #166534;"></i>
                    <span>Misi Utama:</span>
                  </div>
                  <p class="text-secondary mb-0" style="white-space: pre-line;">{{ k.misi || '—' }}</p>
                </div>

                <button
                  type="button"
                  class="btn w-100 py-2 mt-auto fw-semibold text-white"
                  style="background-color: #5c341d; border-color: #5c341d;"
                  @click="openConfirmation(k)"
                >
                  <i class="bi bi-check2-square me-2"></i>Pilih Paslon No. {{ k.nomor_urut }}
                </button>
              </div>
            </div>
          </div>
        </div>
      </template>
    </main>

    <!-- Modal Konfirmasi Pilihan -->
    <div ref="confirmModalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-dialog-centered">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h5 class="modal-title fw-bold">Konfirmasi Pilihan Anda</h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup" :disabled="submitting"></button>
          </div>
          <div class="modal-body" v-if="selectedKandidat">
            <div class="d-flex align-items-center gap-3 p-3 rounded-3 border bg-light mb-3">
              <div style="width: 84px; height: 64px;" class="rounded-2 overflow-hidden flex-shrink-0 border">
                <KandidatAvatar
                  :foto-url="selectedKandidat.foto_url"
                  :nomor-urut="selectedKandidat.nomor_urut"
                  :nama-ketua="selectedKandidat.nama_ketua"
                  :nama-wakil="selectedKandidat.nama_wakil"
                  height-class="h-100 w-100"
                />
              </div>
              <div class="min-w-0">
                <div class="small text-secondary font-mono-tabular fw-semibold">
                  Nomor Urut {{ selectedKandidat.nomor_urut }}
                </div>
                <div class="fw-bold">
                  {{ selectedKandidat.nama_ketua }} &amp; {{ selectedKandidat.nama_wakil }}
                </div>
              </div>
            </div>
            <p class="small text-secondary mb-0">
              Setelah dikonfirmasi, suara Anda akan langsung dicatat dan pilihan tidak dapat diubah kembali.
              Yakin ingin memilih pasangan calon ini?
            </p>
          </div>
          <div class="modal-footer border-top">
            <button type="button" class="btn ep-btn-outline" data-bs-dismiss="modal" :disabled="submitting">
              Batal
            </button>
            <button type="button" class="btn ep-btn-primary px-4" :disabled="submitting" @click="submitVote">
              <span v-if="submitting" class="spinner-border spinner-border-sm me-2"></span>
              Ya, Kirim Suara Saya
            </button>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>
