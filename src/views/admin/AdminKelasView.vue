<script setup lang="ts">
import { computed, onMounted, ref } from 'vue';
import { Modal } from 'bootstrap';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore } from '@/stores/appStore';
import type { Kelas } from '@/types';

const kelasList = ref<Kelas[]>([]);
const loading = ref(true);
const search = ref('');
const errorMessage = ref('');
const successMessage = ref('');

const modalEl = ref<HTMLElement | null>(null);
const deleteModalEl = ref<HTMLElement | null>(null);
let modalInstance: Modal | null = null;
let deleteModalInstance: Modal | null = null;

const editingId = ref<string | null>(null);
const formNamaKelas = ref('');
const formTingkat = ref('');
const formError = ref('');
const saving = ref(false);

const deletingTarget = ref<Kelas | null>(null);
const deleting = ref(false);

const filteredKelas = computed(() => {
  const q = search.value.trim().toLowerCase();
  if (!q) return kelasList.value;
  return kelasList.value.filter(
    (k) =>
      k.nama_kelas.toLowerCase().includes(q) ||
      (k.tingkat && k.tingkat.toLowerCase().includes(q))
  );
});

async function loadKelas() {
  if (!appStore.adminToken) return;
  loading.value = true;
  errorMessage.value = '';
  try {
    kelasList.value = await epramukaApi.listKelas(appStore.adminToken);
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Gagal memuat data kelas.');
  } finally {
    loading.value = false;
  }
}

onMounted(() => {
  if (modalEl.value) modalInstance = new Modal(modalEl.value);
  if (deleteModalEl.value) deleteModalInstance = new Modal(deleteModalEl.value);
  loadKelas();
});

function openCreateModal() {
  editingId.value = null;
  formNamaKelas.value = '';
  formTingkat.value = '';
  formError.value = '';
  modalInstance?.show();
}

function openEditModal(kelas: Kelas) {
  editingId.value = kelas.id;
  formNamaKelas.value = kelas.nama_kelas;
  formTingkat.value = kelas.tingkat || '';
  formError.value = '';
  modalInstance?.show();
}

async function handleSave() {
  if (!appStore.adminToken) return;
  if (!formNamaKelas.value.trim()) {
    formError.value = 'Nama kelas wajib diisi.';
    return;
  }

  saving.value = true;
  formError.value = '';
  try {
    if (editingId.value) {
      await epramukaApi.updateKelas(
        appStore.adminToken,
        editingId.value,
        formNamaKelas.value.trim(),
        formTingkat.value.trim()
      );
      successMessage.value = 'Data kelas berhasil diperbarui.';
    } else {
      await epramukaApi.createKelas(
        appStore.adminToken,
        formNamaKelas.value.trim(),
        formTingkat.value.trim()
      );
      successMessage.value = 'Kelas baru berhasil ditambahkan.';
    }
    modalInstance?.hide();
    await loadKelas();
  } catch (err) {
    formError.value = extractErrorMessage(err, 'Gagal menyimpan data kelas.');
  } finally {
    saving.value = false;
  }
}

function confirmDelete(kelas: Kelas) {
  deletingTarget.value = kelas;
  errorMessage.value = '';
  deleteModalInstance?.show();
}

async function handleDelete() {
  if (!appStore.adminToken || !deletingTarget.value) return;
  deleting.value = true;
  errorMessage.value = '';
  try {
    await epramukaApi.deleteKelas(appStore.adminToken, deletingTarget.value.id);
    deleteModalInstance?.hide();
    successMessage.value = `Kelas "${deletingTarget.value.nama_kelas}" berhasil dihapus.`;
    deletingTarget.value = null;
    await loadKelas();
  } catch (err) {
    deleteModalInstance?.hide();
    errorMessage.value = extractErrorMessage(err, 'Gagal menghapus kelas.');
  } finally {
    deleting.value = false;
  }
}
</script>

<template>
  <div>
    <div class="d-flex flex-wrap align-items-center justify-content-between gap-3 mb-4">
      <div>
        <h2 class="h5 fw-bold mb-1">Manajemen Data Kelas</h2>
        <p class="text-secondary small mb-0">Kelola daftar kelas atau sangga untuk pengelompokan pemilih.</p>
      </div>
      <button type="button" class="btn ep-btn-primary px-3" @click="openCreateModal">
        <i class="bi bi-plus-lg me-1"></i>Tambah Kelas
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

    <div class="ep-card overflow-hidden">
      <div class="p-3 border-bottom d-flex flex-wrap align-items-center justify-content-between gap-2">
        <div class="input-group input-group-sm" style="max-width: 300px;">
          <span class="input-group-text bg-white border-end-0"><i class="bi bi-search text-secondary"></i></span>
          <input
            v-model="search"
            type="search"
            class="form-control border-start-0"
            placeholder="Cari nama kelas atau tingkat..."
          />
        </div>
        <span class="small text-secondary tabular-nums">{{ filteredKelas.length }} kelas</span>
      </div>

      <div class="table-responsive">
        <table class="table ep-table mb-0">
          <thead>
            <tr>
              <th class="ps-4" style="width: 64px;">No</th>
              <th>Nama Kelas</th>
              <th>Tingkat</th>
              <th class="text-end">Jumlah Siswa</th>
              <th class="text-end pe-4" style="width: 160px;">Aksi</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="loading">
              <td colspan="5" class="text-center py-4 text-secondary">Memuat data kelas...</td>
            </tr>
            <tr v-else-if="filteredKelas.length === 0">
              <td colspan="5" class="text-center py-4 text-secondary">
                {{ search ? 'Tidak ada kelas yang sesuai pencarian.' : 'Belum ada data kelas.' }}
              </td>
            </tr>
            <tr v-for="(item, idx) in filteredKelas" :key="item.id">
              <td class="ps-4 font-mono-tabular text-secondary">{{ idx + 1 }}</td>
              <td class="fw-semibold">{{ item.nama_kelas }}</td>
              <td class="text-secondary">{{ item.tingkat || '—' }}</td>
              <td class="text-end font-mono-tabular">{{ item.jumlah_siswa ?? 0 }}</td>
              <td class="text-end pe-4">
                <div class="btn-group btn-group-sm">
                  <button type="button" class="btn ep-btn-outline" @click="openEditModal(item)">
                    <i class="bi bi-pencil me-1"></i>Edit
                  </button>
                  <button type="button" class="btn btn-outline-danger" @click="confirmDelete(item)">
                    <i class="bi bi-trash"></i>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Modal Tambah/Edit Kelas -->
    <div ref="modalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-dialog-centered">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h5 class="modal-title fw-bold">{{ editingId ? 'Edit Kelas' : 'Tambah Kelas Baru' }}</h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
          </div>
          <form @submit.prevent="handleSave">
            <div class="modal-body">
              <div v-if="formError" class="alert alert-danger small py-2">{{ formError }}</div>

              <div class="mb-3">
                <label for="namaKelasInput" class="form-label small fw-semibold">Nama Kelas</label>
                <input
                  id="namaKelasInput"
                  v-model="formNamaKelas"
                  type="text"
                  class="form-control"
                  placeholder="Contoh: X-A atau XI-IPA-1"
                  required
                />
              </div>

              <div class="mb-0">
                <label for="tingkatInput" class="form-label small fw-semibold">Tingkat (Opsional)</label>
                <input
                  id="tingkatInput"
                  v-model="formTingkat"
                  type="text"
                  class="form-control"
                  placeholder="Contoh: X, XI, XII atau Penegak"
                />
              </div>
            </div>
            <div class="modal-footer border-top">
              <button type="button" class="btn ep-btn-outline" data-bs-dismiss="modal">Batal</button>
              <button type="submit" class="btn ep-btn-primary" :disabled="saving">
                <span v-if="saving" class="spinner-border spinner-border-sm me-1"></span>
                Simpan
              </button>
            </div>
          </form>
        </div>
      </div>
    </div>

    <!-- Modal Hapus Kelas -->
    <div ref="deleteModalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-dialog-centered modal-sm">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h6 class="modal-title fw-bold">Hapus Kelas</h6>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
          </div>
          <div class="modal-body small">
            Yakin ingin menghapus kelas <strong>{{ deletingTarget?.nama_kelas }}</strong>?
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
