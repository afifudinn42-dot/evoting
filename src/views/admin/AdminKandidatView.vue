<script setup lang="ts">
import { onMounted, ref } from 'vue';
import { Modal } from 'bootstrap';
import KandidatAvatar from '@/components/KandidatAvatar.vue';
import { extractErrorMessage, uploadImageAsset } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore } from '@/stores/appStore';
import type { Kandidat } from '@/types';

const kandidatList = ref<Kandidat[]>([]);
const loading = ref(true);
const errorMessage = ref('');
const successMessage = ref('');

const modalEl = ref<HTMLElement | null>(null);
const deleteModalEl = ref<HTMLElement | null>(null);
let modalInstance: Modal | null = null;
let deleteModalInstance: Modal | null = null;

const editingId = ref<string | null>(null);
const formNomorUrut = ref(1);
const formKetua = ref('');
const formWakil = ref('');
const formSlogan = ref('');
const formVisi = ref('');
const formMisi = ref('');
const formFotoUrl = ref<string | null>(null);
const selectedFile = ref<File | null>(null);
const previewUrl = ref<string | null>(null);
const formError = ref('');
const saving = ref(false);

const deletingTarget = ref<Kandidat | null>(null);
const deleting = ref(false);

async function loadKandidat() {
  if (!appStore.adminToken) return;
  loading.value = true;
  errorMessage.value = '';
  try {
    kandidatList.value = await epramukaApi.listKandidat(appStore.adminToken);
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Gagal memuat data kandidat.');
  } finally {
    loading.value = false;
  }
}

onMounted(() => {
  if (modalEl.value) modalInstance = new Modal(modalEl.value);
  if (deleteModalEl.value) deleteModalInstance = new Modal(deleteModalEl.value);
  loadKandidat();
});

function openCreateModal() {
  editingId.value = null;
  const maxUrut = kandidatList.value.reduce((max, k) => Math.max(max, k.nomor_urut), 0);
  formNomorUrut.value = maxUrut + 1;
  formKetua.value = '';
  formWakil.value = '';
  formSlogan.value = '';
  formVisi.value = '';
  formMisi.value = '';
  formFotoUrl.value = null;
  selectedFile.value = null;
  previewUrl.value = null;
  formError.value = '';
  modalInstance?.show();
}

function openEditModal(k: Kandidat) {
  editingId.value = k.id;
  formNomorUrut.value = k.nomor_urut;
  formKetua.value = k.nama_ketua;
  formWakil.value = k.nama_wakil;
  formSlogan.value = k.slogan;
  formVisi.value = k.visi;
  formMisi.value = k.misi;
  formFotoUrl.value = k.foto_url;
  selectedFile.value = null;
  previewUrl.value = k.foto_url;
  formError.value = '';
  modalInstance?.show();
}

function onFileSelected(event: Event) {
  const input = event.target as HTMLInputElement;
  const file = input.files?.[0];
  if (!file) return;
  if (file.size > 2 * 1024 * 1024) {
    formError.value = 'Ukuran foto maksimal 2 MB.';
    return;
  }
  formError.value = '';
  selectedFile.value = file;
  previewUrl.value = URL.createObjectURL(file);
}

async function handleSave() {
  if (!appStore.adminToken) return;
  if (!formKetua.value.trim() || !formWakil.value.trim() || formNomorUrut.value < 1) {
    formError.value = 'Nomor urut, nama ketua, dan nama wakil wajib diisi.';
    return;
  }

  saving.value = true;
  formError.value = '';
  try {
    let finalFotoUrl = formFotoUrl.value;
    if (selectedFile.value) {
      finalFotoUrl = await uploadImageAsset(selectedFile.value, 'kandidat');
    }

    const payload = {
      nomor_urut: Number(formNomorUrut.value),
      nama_ketua: formKetua.value.trim(),
      nama_wakil: formWakil.value.trim(),
      foto_url: finalFotoUrl,
      slogan: formSlogan.value.trim(),
      visi: formVisi.value.trim(),
      misi: formMisi.value.trim(),
    };

    if (editingId.value) {
      await epramukaApi.updateKandidat(appStore.adminToken, editingId.value, payload);
      successMessage.value = 'Data kandidat berhasil diperbarui.';
    } else {
      await epramukaApi.createKandidat(appStore.adminToken, payload);
      successMessage.value = 'Kandidat baru berhasil ditambahkan.';
    }
    modalInstance?.hide();
    await loadKandidat();
  } catch (err) {
    formError.value = extractErrorMessage(err, 'Gagal menyimpan data kandidat.');
  } finally {
    saving.value = false;
  }
}

function confirmDelete(k: Kandidat) {
  deletingTarget.value = k;
  errorMessage.value = '';
  deleteModalInstance?.show();
}

async function handleDelete() {
  if (!appStore.adminToken || !deletingTarget.value) return;
  deleting.value = true;
  errorMessage.value = '';
  try {
    await epramukaApi.deleteKandidat(appStore.adminToken, deletingTarget.value.id);
    deleteModalInstance?.hide();
    successMessage.value = `Kandidat nomor urut ${deletingTarget.value.nomor_urut} berhasil dihapus.`;
    deletingTarget.value = null;
    await loadKandidat();
  } catch (err) {
    deleteModalInstance?.hide();
    errorMessage.value = extractErrorMessage(err, 'Gagal menghapus kandidat.');
  } finally {
    deleting.value = false;
  }
}
</script>

<template>
  <div>
    <div class="d-flex flex-wrap align-items-center justify-content-between gap-3 mb-4">
      <div>
        <h2 class="h5 fw-bold mb-1">Calon Kandidat Ketua &amp; Wakil</h2>
        <p class="text-secondary small mb-0">Kelola pasangan calon, unggah foto ke Supabase Storage, visi, misi, dan slogan.</p>
      </div>
      <button type="button" class="btn ep-btn-primary px-3" @click="openCreateModal">
        <i class="bi bi-plus-lg me-1"></i>Tambah Kandidat
      </button>
    </div>

    <div v-if="successMessage" class="alert alert-success alert-dismissible small mb-3" role="alert">
      <i class="bi bi-check-circle me-2"></i>{{ successMessage }}
      <button type="button" class="btn-close" aria-label="Tutup" @click="successMessage = ''"></button>
    </div>

    <div v-if="errorMessage" class="alert alert-danger alert-dismissible small mb-3" role="alert">
      <i class="bi bi-exclamation-triangle me-2"></i>{{ errorMessage }}
      <button type="button" class="btn-close" aria-label="Tutup" @click="errorMessage = ''"></button>
    </div>

    <div v-if="loading" class="ep-card p-5 text-center text-secondary">
      <div class="spinner-border spinner-border-sm me-2"></div>Memuat daftar kandidat...
    </div>

    <div v-else-if="kandidatList.length === 0" class="ep-card p-5 text-center">
      <i class="bi bi-person-badge fs-1 text-secondary d-block mb-2"></i>
      <h5 class="fw-bold">Belum Ada Kandidat</h5>
      <p class="text-secondary small mb-3">Tambahkan pasangan calon ketua dan wakil ketua Dewan Ambalan.</p>
      <button type="button" class="btn ep-btn-primary btn-sm px-3" @click="openCreateModal">
        Tambah Kandidat Pertama
      </button>
    </div>

    <div v-else class="row g-4">
      <div
        v-for="k in kandidatList"
        :key="k.id"
        :class="kandidatList.length <= 2 ? 'col-12 col-md-6' : 'col-12 col-md-6 col-xl-4'"
      >
        <div class="ep-card h-100 d-flex flex-column overflow-hidden">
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
            <div class="row g-2 mb-3">
              <div class="col-6">
                <div class="p-2 px-3 rounded-2 h-100" style="background-color: #faf7f4; border: 1px solid #e6dacd;">
                  <div class="fw-semibold mb-1" style="font-size: 0.75rem; color: #6b3e26;">Calon Ketua</div>
                  <div class="fw-bold text-dark">{{ k.nama_ketua }}</div>
                </div>
              </div>
              <div class="col-6">
                <div class="p-2 px-3 rounded-2 h-100" style="background-color: #faf7f4; border: 1px solid #e6dacd;">
                  <div class="fw-semibold mb-1" style="font-size: 0.75rem; color: #b45309;">Calon Wakil</div>
                  <div class="fw-bold text-dark">{{ k.nama_wakil }}</div>
                </div>
              </div>
            </div>

            <div
              v-if="k.slogan"
              class="py-2 px-3 rounded-2 text-center mb-3"
              style="background-color: #fcfaf7; border: 1px solid #e6dacd;"
            >
              <span class="small fst-italic fw-medium" style="color: #5c341d;">"{{ k.slogan }}"</span>
            </div>

            <div class="mb-3 small">
              <div class="fw-bold text-dark mb-1 d-flex align-items-center gap-1">
                <i class="bi bi-eye" style="color: #6b3e26;"></i>
                <span>Visi:</span>
              </div>
              <p class="text-secondary mb-0" style="white-space: pre-line;">{{ k.visi || '—' }}</p>
            </div>

            <div class="mb-4 small flex-grow-1">
              <div class="fw-bold text-dark mb-1 d-flex align-items-center gap-1">
                <i class="bi bi-check2-circle" style="color: #166534;"></i>
                <span>Misi Utama:</span>
              </div>
              <p class="text-secondary mb-0" style="white-space: pre-line;">{{ k.misi || '—' }}</p>
            </div>

            <div class="pt-3 border-top d-flex gap-2">
              <button type="button" class="btn ep-btn-outline btn-sm flex-grow-1" @click="openEditModal(k)">
                <i class="bi bi-pencil me-1"></i>Edit
              </button>
              <button type="button" class="btn btn-outline-danger btn-sm px-3" @click="confirmDelete(k)">
                <i class="bi bi-trash"></i>
              </button>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- Modal Tambah/Edit Kandidat -->
    <div ref="modalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-lg modal-dialog-centered modal-dialog-scrollable">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h5 class="modal-title fw-bold">{{ editingId ? 'Edit Kandidat' : 'Tambah Kandidat Baru' }}</h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
          </div>
          <form @submit.prevent="handleSave">
            <div class="modal-body">
              <div v-if="formError" class="alert alert-danger small py-2">{{ formError }}</div>

              <div class="row g-3">
                <div class="col-md-4">
                  <label class="form-label small fw-semibold">Foto Pasangan Calon</label>
                  <div class="border rounded-3 overflow-hidden mb-2 bg-light" style="aspect-ratio: 4/3;">
                    <img
                      v-if="previewUrl"
                      :src="previewUrl"
                      alt="Preview Foto Kandidat"
                      referrerpolicy="no-referrer"
                      class="w-100 h-100 object-fit-cover"
                    />
                    <div v-else class="w-100 h-100 d-flex align-items-center justify-content-center text-secondary small">
                      Belum ada foto
                    </div>
                  </div>
                  <input
                    type="file"
                    accept="image/jpeg,image/png,image/webp"
                    class="form-control form-control-sm"
                    @change="onFileSelected"
                  />
                  <div class="form-text">JPG/PNG/WebP maksimal 2 MB.</div>
                </div>

                <div class="col-md-8">
                  <div class="row g-3">
                    <div class="col-sm-4">
                      <label for="kandidatUrut" class="form-label small fw-semibold">Nomor Urut</label>
                      <input
                        id="kandidatUrut"
                        v-model.number="formNomorUrut"
                        type="number"
                        min="1"
                        class="form-control font-mono-tabular"
                        required
                      />
                    </div>
                    <div class="col-sm-8">
                      <label for="kandidatSlogan" class="form-label small fw-semibold">Slogan</label>
                      <input
                        id="kandidatSlogan"
                        v-model="formSlogan"
                        type="text"
                        class="form-control"
                        placeholder="Slogan singkat pasangan calon"
                      />
                    </div>

                    <div class="col-sm-6">
                      <label for="kandidatKetua" class="form-label small fw-semibold">Nama Calon Ketua</label>
                      <input
                        id="kandidatKetua"
                        v-model="formKetua"
                        type="text"
                        class="form-control"
                        placeholder="Nama lengkap ketua"
                        required
                      />
                    </div>
                    <div class="col-sm-6">
                      <label for="kandidatWakil" class="form-label small fw-semibold">Nama Calon Wakil</label>
                      <input
                        id="kandidatWakil"
                        v-model="formWakil"
                        type="text"
                        class="form-control"
                        placeholder="Nama lengkap wakil"
                        required
                      />
                    </div>

                    <div class="col-12">
                      <label for="kandidatVisi" class="form-label small fw-semibold">Visi</label>
                      <textarea
                        id="kandidatVisi"
                        v-model="formVisi"
                        rows="2"
                        class="form-control"
                        placeholder="Tuliskan visi pasangan calon"
                      ></textarea>
                    </div>

                    <div class="col-12">
                      <label for="kandidatMisi" class="form-label small fw-semibold">Misi</label>
                      <textarea
                        id="kandidatMisi"
                        v-model="formMisi"
                        rows="4"
                        class="form-control"
                        placeholder="Tuliskan poin-poin misi pasangan calon"
                      ></textarea>
                    </div>
                  </div>
                </div>
              </div>
            </div>
            <div class="modal-footer border-top">
              <button type="button" class="btn ep-btn-outline" data-bs-dismiss="modal">Batal</button>
              <button type="submit" class="btn ep-btn-primary" :disabled="saving">
                <span v-if="saving" class="spinner-border spinner-border-sm me-1"></span>
                Simpan Kandidat
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>

    <!-- Modal Hapus Kandidat -->
    <div ref="deleteModalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-dialog-centered modal-sm">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h6 class="modal-title fw-bold">Hapus Kandidat</h6>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
          </div>
          <div class="modal-body small">
            Yakin ingin menghapus kandidat nomor urut <strong>{{ deletingTarget?.nomor_urut }}</strong>
            ({{ deletingTarget?.nama_ketua }} &amp; {{ deletingTarget?.nama_wakil }})?
          </div>
          <div class="modal-footer border-top">
            <button type="button" class="btn ep-btn-outline btn-sm" data-bs-dismiss="modal">Batal</button>
            <button type="button" class="btn btn-danger btn-sm" :disabled="deleting" @click="handleDelete">
              <span v-if="deleting" class="spinner-border spinner-border-sm me-1"></span>
              Hapus
            </button>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>
