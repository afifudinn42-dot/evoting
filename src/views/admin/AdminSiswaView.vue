<script setup lang="ts">
import { computed, nextTick, onMounted, ref } from 'vue';
import { Modal } from 'bootstrap';
import { extractErrorMessage } from '@/lib/supabase';
import { epramukaApi } from '@/services/epramukaApi';
import { appStore } from '@/stores/appStore';
import type { Kelas, Siswa } from '@/types';

const siswaList = ref<Siswa[]>([]);
const kelasList = ref<Kelas[]>([]);
const loading = ref(true);
const errorMessage = ref('');
const successMessage = ref('');

const search = ref('');
const filterKelasId = ref('all');
const filterStatus = ref<'all' | 'sudah' | 'belum'>('all');

// Penambah Cepat Inline (1 per 1 dengan auto-increment & auto-focus)
const showQuickAdd = ref(true);
const quickKelasId = ref('');
const quickTanggal = ref(new Date().toISOString().slice(0, 10));
const quickNomor = ref('');
const quickNama = ref('');
const quickAutoIncrement = ref(true);
const quickSaving = ref(false);
const quickError = ref('');
const quickNamaInput = ref<HTMLInputElement | null>(null);

// Modal Tambah Massal (Paste daftar / Excel)
const bulkModalEl = ref<HTMLElement | null>(null);
let bulkModalInstance: Modal | null = null;
const bulkMode = ref<'names_only' | 'nomor_nama'>('names_only');
const bulkKelasId = ref('');
const bulkTanggal = ref(new Date().toISOString().slice(0, 10));
const bulkStartNomor = ref('');
const bulkRawText = ref('');
const bulkError = ref('');
const bulkSaving = ref(false);

// Modal Tambah/Edit Satuan & Hapus
const modalEl = ref<HTMLElement | null>(null);
const deleteModalEl = ref<HTMLElement | null>(null);
let modalInstance: Modal | null = null;
let deleteModalInstance: Modal | null = null;

const editingId = ref<string | null>(null);
const formNomor = ref('');
const formNama = ref('');
const formTanggal = ref('');
const formKelasId = ref('');
const formError = ref('');
const saving = ref(false);

const deletingTarget = ref<Siswa | null>(null);
const deleting = ref(false);

function incrementNomorCode(code: string, offset = 1): string {
  const trimmed = code.trim();
  const match = trimmed.match(/^(.*?)(\d+)$/);
  if (!match) {
    const yearPrefix = new Date().getFullYear().toString();
    return `${yearPrefix}${String(offset).padStart(3, '0')}`;
  }
  const prefix = match[1];
  const digits = match[2];
  const nextNum = parseInt(digits, 10) + offset;
  return `${prefix}${String(nextNum).padStart(digits.length, '0')}`;
}

function suggestNextNomor(): string {
  const yearPrefix = new Date().getFullYear().toString();
  if (siswaList.value.length === 0) {
    return `${yearPrefix}001`;
  }
  let bestCode = '';
  let bestVal = -1;
  for (const s of siswaList.value) {
    const m = s.nomor_pemilihan.match(/(\d+)$/);
    if (m) {
      const val = parseInt(m[1], 10);
      if (val > bestVal) {
        bestVal = val;
        bestCode = s.nomor_pemilihan;
      }
    }
  }
  if (bestCode) {
    return incrementNomorCode(bestCode, 1);
  }
  return `${yearPrefix}${String(siswaList.value.length + 1).padStart(3, '0')}`;
}

const existingNomorSet = computed(() => {
  return new Set(siswaList.value.map((s) => s.nomor_pemilihan.trim().toUpperCase()));
});

const parsedBulkRows = computed(() => {
  const lines = bulkRawText.value
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter((l) => l.length > 0);

  const startCode = bulkStartNomor.value.trim() || suggestNextNomor();

  return lines.map((line, index) => {
    let nomor = '';
    let nama = '';

    if (bulkMode.value === 'names_only') {
      nomor = incrementNomorCode(startCode, index).toUpperCase();
      nama = line;
    } else {
      const parts = line.split(/\t|,|;/).map((p) => p.trim());
      if (parts.length >= 2) {
        nomor = parts[0].toUpperCase();
        nama = parts.slice(1).join(' ').trim();
      } else {
        nomor = '';
        nama = line;
      }
    }

    const valid = nomor.length >= 2 && nama.length >= 2;
    const duplicate = valid && existingNomorSet.value.has(nomor);
    return { nomor, nama, valid, duplicate };
  });
});

const validBulkCount = computed(() => {
  return parsedBulkRows.value.filter((r) => r.valid && !r.duplicate).length;
});

const filteredSiswa = computed(() => {
  const q = search.value.trim().toLowerCase();
  return siswaList.value.filter((s) => {
    const matchSearch =
      !q ||
      s.nama.toLowerCase().includes(q) ||
      s.nomor_pemilihan.toLowerCase().includes(q) ||
      s.nama_kelas.toLowerCase().includes(q);
    const matchKelas = filterKelasId.value === 'all' || s.kelas_id === filterKelasId.value;
    const matchStatus =
      filterStatus.value === 'all' ||
      (filterStatus.value === 'sudah' && s.sudah_memilih) ||
      (filterStatus.value === 'belum' && !s.sudah_memilih);
    return matchSearch && matchKelas && matchStatus;
  });
});

async function loadData() {
  if (!appStore.adminToken) return;
  loading.value = true;
  errorMessage.value = '';
  try {
    const [siswaRes, kelasRes] = await Promise.all([
      epramukaApi.listSiswa(appStore.adminToken),
      epramukaApi.listKelas(appStore.adminToken),
    ]);
    siswaList.value = siswaRes;
    kelasList.value = kelasRes;

    if (!quickKelasId.value && kelasRes.length > 0) {
      quickKelasId.value = kelasRes[0].id;
    }
    if (!quickNomor.value) {
      quickNomor.value = suggestNextNomor();
    }
  } catch (err) {
    errorMessage.value = extractErrorMessage(err, 'Gagal memuat data siswa.');
  } finally {
    loading.value = false;
  }
}

onMounted(() => {
  if (modalEl.value) modalInstance = new Modal(modalEl.value);
  if (deleteModalEl.value) deleteModalInstance = new Modal(deleteModalEl.value);
  if (bulkModalEl.value) bulkModalInstance = new Modal(bulkModalEl.value);
  loadData();
});

function formatDate(dateStr: string) {
  if (!dateStr) return '—';
  const [y, m, d] = dateStr.split('-');
  if (!y || !m || !d) return dateStr;
  return `${d}/${m}/${y}`;
}

async function handleQuickAdd() {
  if (!appStore.adminToken) return;
  quickError.value = '';
  if (!quickKelasId.value || !quickTanggal.value || !quickNomor.value.trim() || !quickNama.value.trim()) {
    quickError.value = 'Lengkapi kelas, tanggal, nomor pemilihan, dan nama siswa.';
    return;
  }

  quickSaving.value = true;
  const submittedNomor = quickNomor.value.trim().toUpperCase();
  const submittedNama = quickNama.value.trim();

  try {
    await epramukaApi.createSiswa(appStore.adminToken, {
      nomor_pemilihan: submittedNomor,
      nama: submittedNama,
      tanggal_pemilihan: quickTanggal.value,
      kelas_id: quickKelasId.value,
    });

    successMessage.value = `Siswa "${submittedNama}" (${submittedNomor}) ditambahkan.`;
    quickNama.value = '';
    await loadData();
    if (quickAutoIncrement.value) {
      quickNomor.value = incrementNomorCode(submittedNomor, 1);
    } else {
      quickNomor.value = '';
    }
    await nextTick();
    quickNamaInput.value?.focus();
  } catch (err) {
    quickError.value = extractErrorMessage(err, 'Gagal menambahkan siswa.');
  } finally {
    quickSaving.value = false;
  }
}

function openBulkModal() {
  bulkKelasId.value = quickKelasId.value || kelasList.value[0]?.id || '';
  bulkTanggal.value = quickTanggal.value || new Date().toISOString().slice(0, 10);
  bulkStartNomor.value = suggestNextNomor();
  bulkRawText.value = '';
  bulkError.value = '';
  bulkModalInstance?.show();
}

async function handleBulkSave() {
  if (!appStore.adminToken) return;
  bulkError.value = '';

  if (!bulkKelasId.value || !bulkTanggal.value) {
    bulkError.value = 'Pilih kelas dan tanggal pemilihan terlebih dahulu.';
    return;
  }

  const validItems = parsedBulkRows.value
    .filter((r) => r.valid && !r.duplicate)
    .map((r) => ({
      nomor_pemilihan: r.nomor,
      nama: r.nama,
      tanggal_pemilihan: bulkTanggal.value,
      kelas_id: bulkKelasId.value,
    }));

  if (validItems.length === 0) {
    bulkError.value = 'Tidak ada baris siswa valid yang siap disimpan.';
    return;
  }

  bulkSaving.value = true;
  try {
    const res = await epramukaApi.bulkCreateSiswa(appStore.adminToken, validItems);
    bulkModalInstance?.hide();
    await loadData();
    quickNomor.value = suggestNextNomor();
    successMessage.value =
      res.skipped > 0
        ? `${res.inserted} siswa berhasil ditambahkan (${res.skipped} baris dilewati karena duplikat/tidak valid).`
        : `${res.inserted} siswa berhasil ditambahkan secara massal.`;
  } catch (err) {
    bulkError.value = extractErrorMessage(err, 'Gagal menyimpan daftar siswa.');
  } finally {
    bulkSaving.value = false;
  }
}

function openCreateModal() {
  editingId.value = null;
  formNomor.value = suggestNextNomor();
  formNama.value = '';
  formTanggal.value = new Date().toISOString().slice(0, 10);
  formKelasId.value = kelasList.value[0]?.id || '';
  formError.value = '';
  modalInstance?.show();
}

function openEditModal(siswa: Siswa) {
  editingId.value = siswa.id;
  formNomor.value = siswa.nomor_pemilihan;
  formNama.value = siswa.nama;
  formTanggal.value = siswa.tanggal_pemilihan;
  formKelasId.value = siswa.kelas_id;
  formError.value = '';
  modalInstance?.show();
}

async function handleSave() {
  if (!appStore.adminToken) return;
  if (!formNomor.value.trim() || !formNama.value.trim() || !formTanggal.value || !formKelasId.value) {
    formError.value = 'Seluruh field wajib dilengkapi.';
    return;
  }

  saving.value = true;
  formError.value = '';
  try {
    const payload = {
      nomor_pemilihan: formNomor.value.trim(),
      nama: formNama.value.trim(),
      tanggal_pemilihan: formTanggal.value,
      kelas_id: formKelasId.value,
    };

    if (editingId.value) {
      await epramukaApi.updateSiswa(appStore.adminToken, editingId.value, payload);
      successMessage.value = 'Data siswa berhasil diperbarui.';
    } else {
      await epramukaApi.createSiswa(appStore.adminToken, payload);
      successMessage.value = 'Data siswa berhasil ditambahkan.';
    }
    modalInstance?.hide();
    await loadData();
  } catch (err) {
    formError.value = extractErrorMessage(err, 'Gagal menyimpan data siswa.');
  } finally {
    saving.value = false;
  }
}

function confirmDelete(siswa: Siswa) {
  deletingTarget.value = siswa;
  errorMessage.value = '';
  deleteModalInstance?.show();
}

async function handleDelete() {
  if (!appStore.adminToken || !deletingTarget.value) return;
  deleting.value = true;
  errorMessage.value = '';
  try {
    await epramukaApi.deleteSiswa(appStore.adminToken, deletingTarget.value.id);
    deleteModalInstance?.hide();
    successMessage.value = `Data siswa "${deletingTarget.value.nama}" berhasil dihapus.`;
    deletingTarget.value = null;
    await loadData();
  } catch (err) {
    deleteModalInstance?.hide();
    errorMessage.value = extractErrorMessage(err, 'Gagal menghapus siswa.');
  } finally {
    deleting.value = false;
  }
}
</script>

<template>
  <div>
    <div class="d-flex flex-wrap align-items-center justify-content-between gap-3 mb-4">
      <div>
        <h2 class="h5 fw-bold mb-1">Data Siswa / Pemilih</h2>
        <p class="text-secondary small mb-0">
          Kelola Nomor Pemilihan, Tanggal Pemilihan, kelas, dan pantau status partisipasi tanpa membuka pilihan suara siswa.
        </p>
      </div>
      <div class="d-flex flex-wrap gap-2">
        <button
          type="button"
          class="btn ep-btn-outline btn-sm px-3"
          @click="showQuickAdd = !showQuickAdd"
        >
          <i class="bi bi-lightning-charge me-1"></i>{{ showQuickAdd ? 'Tutup Tambah Cepat' : 'Tambah Cepat' }}
        </button>
        <button
          type="button"
          class="btn ep-btn-outline btn-sm px-3"
          :disabled="kelasList.length === 0"
          @click="openBulkModal"
        >
          <i class="bi bi-list-ul me-1"></i>Tambah Massal
        </button>
        <button
          type="button"
          class="btn ep-btn-primary btn-sm px-3"
          :disabled="kelasList.length === 0"
          @click="openCreateModal"
        >
          <i class="bi bi-plus-lg me-1"></i>Tambah Siswa
        </button>
      </div>
    </div>

    <div v-if="kelasList.length === 0 && !loading" class="alert alert-warning small mb-3">
      <i class="bi bi-info-circle me-2"></i>
      Belum ada data kelas. Silakan tambahkan kelas terlebih dahulu di menu
      <RouterLink to="/admin/kelas" class="fw-semibold">Kelas</RouterLink> sebelum menambah siswa.
    </div>

    <div v-if="successMessage" class="alert alert-success alert-dismissible small mb-3" role="alert">
      <i class="bi bi-check-circle me-2"></i>{{ successMessage }}
      <button type="button" class="btn-close" aria-label="Tutup" @click="successMessage = ''"></button>
    </div>

    <div v-if="errorMessage" class="alert alert-danger alert-dismissible small mb-3" role="alert">
      <i class="bi bi-exclamation-triangle me-2"></i>{{ errorMessage }}
      <button type="button" class="btn-close" aria-label="Tutup" @click="errorMessage = ''"></button>
    </div>

    <!-- Penambah Cepat Inline -->
    <div v-if="showQuickAdd && kelasList.length > 0" class="ep-card p-3 p-md-4 mb-4">
      <div class="d-flex flex-wrap align-items-center justify-content-between gap-2 mb-3">
        <div>
          <h3 class="h6 fw-bold mb-0">
            <i class="bi bi-lightning-charge text-success me-1"></i>Penambah Cepat Siswa
          </h3>
          <div class="small text-secondary">
            Ketik nama lalu tekan Enter. Kelas, tanggal, dan urutan nomor pemilihan otomatis dilanjutkan.
          </div>
        </div>
        <div class="form-check form-switch mb-0 small">
          <input
            id="quickAutoInc"
            v-model="quickAutoIncrement"
            class="form-check-input"
            type="checkbox"
          />
          <label class="form-check-label text-secondary" for="quickAutoInc">
            Nomor urut otomatis
          </label>
        </div>
      </div>

      <div v-if="quickError" class="alert alert-danger small py-2 mb-3">
        <i class="bi bi-exclamation-circle me-1"></i>{{ quickError }}
      </div>

      <form class="row g-2 align-items-end" @submit.prevent="handleQuickAdd">
        <div class="col-12 col-sm-6 col-lg-2">
          <label for="quickKelas" class="form-label small fw-semibold mb-1">Kelas</label>
          <select id="quickKelas" v-model="quickKelasId" class="form-select form-select-sm" required>
            <option v-for="k in kelasList" :key="k.id" :value="k.id">{{ k.nama_kelas }}</option>
          </select>
        </div>

        <div class="col-12 col-sm-6 col-lg-2">
          <label for="quickTanggal" class="form-label small fw-semibold mb-1">Tgl. Pemilihan</label>
          <input id="quickTanggal" v-model="quickTanggal" type="date" class="form-control form-control-sm" required />
        </div>

        <div class="col-12 col-sm-5 col-lg-2">
          <label for="quickNomor" class="form-label small fw-semibold mb-1">Nomor Pemilihan</label>
          <input
            id="quickNomor"
            v-model="quickNomor"
            type="text"
            class="form-control form-control-sm font-mono-tabular"
            placeholder="2026001"
            required
          />
        </div>

        <div class="col-12 col-sm-7 col-lg-4">
          <label for="quickNama" class="form-label small fw-semibold mb-1">Nama Lengkap Siswa</label>
          <input
            ref="quickNamaInput"
            id="quickNama"
            v-model="quickNama"
            type="text"
            class="form-control form-control-sm"
            placeholder="Masukkan nama siswa, lalu Enter..."
            required
          />
        </div>

        <div class="col-12 col-lg-2">
          <button type="submit" class="btn ep-btn-primary btn-sm w-100" :disabled="quickSaving">
            <span v-if="quickSaving" class="spinner-border spinner-border-sm me-1"></span>
            <i v-else class="bi bi-plus-circle me-1"></i>Tambahkan
          </button>
        </div>
      </form>
    </div>

    <div class="ep-card overflow-hidden">
      <div class="p-3 border-bottom d-flex flex-wrap align-items-center justify-content-between gap-2">
        <div class="d-flex flex-wrap align-items-center gap-2 flex-grow-1">
          <div class="input-group input-group-sm" style="max-width: 260px;">
            <span class="input-group-text bg-white border-end-0"><i class="bi bi-search text-secondary"></i></span>
            <input
              v-model="search"
              type="search"
              class="form-control border-start-0"
              placeholder="Cari nama atau nomor..."
            />
          </div>

          <select v-model="filterKelasId" class="form-select form-select-sm" style="max-width: 170px;">
            <option value="all">Semua Kelas</option>
            <option v-for="k in kelasList" :key="k.id" :value="k.id">{{ k.nama_kelas }}</option>
          </select>

          <select v-model="filterStatus" class="form-select form-select-sm" style="max-width: 170px;">
            <option value="all">Semua Status</option>
            <option value="sudah">Sudah Memilih</option>
            <option value="belum">Belum Memilih</option>
          </select>
        </div>

        <span class="small text-secondary tabular-nums">{{ filteredSiswa.length }} siswa</span>
      </div>

      <div class="table-responsive">
        <table class="table ep-table mb-0">
          <thead>
            <tr>
              <th class="ps-4">Nomor Pemilihan</th>
              <th>Nama Siswa</th>
              <th>Kelas</th>
              <th>Tanggal Pemilihan</th>
              <th>Status Hak Suara</th>
              <th class="text-end pe-4" style="width: 150px;">Aksi</th>
            </tr>
          </thead>
          <tbody>
            <tr v-if="loading">
              <td colspan="6" class="text-center py-4 text-secondary">Memuat data siswa...</td>
            </tr>
            <tr v-else-if="filteredSiswa.length === 0">
              <td colspan="6" class="text-center py-4 text-secondary">
                Tidak ada data siswa yang sesuai filter.
              </td>
            </tr>
            <tr v-for="siswa in filteredSiswa" :key="siswa.id">
              <td class="ps-4 font-mono-tabular fw-semibold">{{ siswa.nomor_pemilihan }}</td>
              <td class="fw-medium">{{ siswa.nama }}</td>
              <td class="text-secondary">{{ siswa.nama_kelas }}</td>
              <td class="font-mono-tabular text-secondary">{{ formatDate(siswa.tanggal_pemilihan) }}</td>
              <td>
                <span v-if="siswa.sudah_memilih" class="text-success fw-semibold small">
                  <i class="bi bi-check-circle-fill me-1"></i>Sudah Memilih
                </span>
                <span v-else class="text-secondary small">
                  <i class="bi bi-clock me-1"></i>Belum Memilih
                </span>
              </td>
              <td class="text-end pe-4">
                <div class="btn-group btn-group-sm">
                  <button type="button" class="btn ep-btn-outline" @click="openEditModal(siswa)">
                    <i class="bi bi-pencil me-1"></i>Edit
                  </button>
                  <button
                    type="button"
                    class="btn btn-outline-danger"
                    :disabled="siswa.sudah_memilih"
                    :title="siswa.sudah_memilih ? 'Siswa yang sudah memilih tidak dapat dihapus' : 'Hapus siswa'"
                    @click="confirmDelete(siswa)"
                  >
                    <i class="bi bi-trash"></i>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Modal Tambah Massal Siswa -->
    <div ref="bulkModalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-lg modal-dialog-centered modal-dialog-scrollable">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h5 class="modal-title fw-bold">Tambah Cepat Massal Siswa</h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
          </div>
          <div class="modal-body">
            <div v-if="bulkError" class="alert alert-danger small py-2">{{ bulkError }}</div>

            <div class="row g-3 mb-3">
              <div class="col-sm-4">
                <label for="bulkKelas" class="form-label small fw-semibold">Kelas Tujuan</label>
                <select id="bulkKelas" v-model="bulkKelasId" class="form-select form-select-sm" required>
                  <option v-for="k in kelasList" :key="k.id" :value="k.id">{{ k.nama_kelas }}</option>
                </select>
              </div>
              <div class="col-sm-4">
                <label for="bulkTanggal" class="form-label small fw-semibold">Tanggal Pemilihan</label>
                <input id="bulkTanggal" v-model="bulkTanggal" type="date" class="form-control form-control-sm" required />
              </div>
              <div class="col-sm-4" v-if="bulkMode === 'names_only'">
                <label for="bulkStart" class="form-label small fw-semibold">Nomor Pemilihan Awal</label>
                <input
                  id="bulkStart"
                  v-model="bulkStartNomor"
                  type="text"
                  class="form-control form-control-sm font-mono-tabular"
                  placeholder="2026001"
                />
              </div>
            </div>

            <div class="btn-group btn-group-sm mb-3" role="group" aria-label="Mode input massal">
              <button
                type="button"
                class="btn"
                :class="bulkMode === 'names_only' ? 'ep-btn-primary' : 'ep-btn-outline'"
                @click="bulkMode = 'names_only'"
              >
                Daftar Nama (Nomor Otomatis)
              </button>
              <button
                type="button"
                class="btn"
                :class="bulkMode === 'nomor_nama' ? 'ep-btn-primary' : 'ep-btn-outline'"
                @click="bulkMode = 'nomor_nama'"
              >
                Tempel Nomor &amp; Nama (CSV / Excel)
              </button>
            </div>

            <div class="mb-3">
              <label for="bulkTextarea" class="form-label small fw-semibold">
                {{
                  bulkMode === 'names_only'
                    ? 'Tempel daftar nama siswa (1 nama per baris)'
                    : 'Tempel data dengan format: Nomor Pemilihan, Nama (1 siswa per baris)'
                }}
              </label>
              <textarea
                id="bulkTextarea"
                v-model="bulkRawText"
                rows="5"
                class="form-control font-mono-tabular small"
                :placeholder="
                  bulkMode === 'names_only'
                    ? 'Ahmad Fauzi\nBunga Lestari\nCandra Wijaya'
                    : '2026001, Ahmad Fauzi\n2026002, Bunga Lestari\n2026003, Candra Wijaya'
                "
              ></textarea>
            </div>

            <div v-if="parsedBulkRows.length > 0" class="border rounded-3 overflow-hidden">
              <div class="px-3 py-2 bg-light border-bottom d-flex justify-content-between align-items-center small">
                <span class="fw-semibold">Pratinjau Data ({{ parsedBulkRows.length }} baris)</span>
                <span class="text-success fw-semibold tabular-nums">{{ validBulkCount }} siap disimpan</span>
              </div>
              <div class="table-responsive" style="max-height: 190px;">
                <table class="table table-sm mb-0 small">
                  <thead>
                    <tr>
                      <th class="ps-3">Nomor Pemilihan</th>
                      <th>Nama Siswa</th>
                      <th class="pe-3 text-end">Status</th>
                    </tr>
                  </thead>
                  <tbody>
                    <tr v-for="(row, i) in parsedBulkRows" :key="i">
                      <td class="ps-3 font-mono-tabular">{{ row.nomor || '—' }}</td>
                      <td>{{ row.nama }}</td>
                      <td class="pe-3 text-end">
                        <span v-if="!row.valid" class="text-danger">Format tidak valid</span>
                        <span v-else-if="row.duplicate" class="text-warning-emphasis">Nomor sudah ada</span>
                        <span v-else class="text-success">Siap</span>
                      </td>
                    </tr>
                  </tbody>
                </table>
              </div>
            </div>
          </div>
          <div class="modal-footer border-top">
            <button type="button" class="btn ep-btn-outline" data-bs-dismiss="modal">Batal</button>
            <button
              type="button"
              class="btn ep-btn-primary"
              :disabled="bulkSaving || validBulkCount === 0"
              @click="handleBulkSave"
            >
              <span v-if="bulkSaving" class="spinner-border spinner-border-sm me-1"></span>
              Simpan {{ validBulkCount }} Siswa
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Modal Tambah/Edit Siswa -->
    <div ref="modalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-dialog-centered">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h5 class="modal-title fw-bold">{{ editingId ? 'Edit Data Siswa' : 'Tambah Siswa Baru' }}</h5>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
          </div>
          <form @submit.prevent="handleSave">
            <div class="modal-body">
              <div v-if="formError" class="alert alert-danger small py-2">{{ formError }}</div>

              <div class="mb-3">
                <label for="siswaNomor" class="form-label small fw-semibold">Nomor Pemilihan</label>
                <input
                  id="siswaNomor"
                  v-model="formNomor"
                  type="text"
                  class="form-control font-mono-tabular"
                  placeholder="Contoh: 2026001"
                  required
                />
                <div class="form-text">Digunakan siswa untuk login bersama Tanggal Pemilihan.</div>
              </div>

              <div class="mb-3">
                <label for="siswaNama" class="form-label small fw-semibold">Nama Lengkap Siswa</label>
                <input
                  id="siswaNama"
                  v-model="formNama"
                  type="text"
                  class="form-control"
                  placeholder="Nama lengkap sesuai absensi"
                  required
                />
              </div>

              <div class="row g-3">
                <div class="col-sm-6">
                  <label for="siswaKelas" class="form-label small fw-semibold">Kelas</label>
                  <select id="siswaKelas" v-model="formKelasId" class="form-select" required>
                    <option v-for="k in kelasList" :key="k.id" :value="k.id">{{ k.nama_kelas }}</option>
                  </select>
                </div>
                <div class="col-sm-6">
                  <label for="siswaTanggal" class="form-label small fw-semibold">Tanggal Pemilihan</label>
                  <input
                    id="siswaTanggal"
                    v-model="formTanggal"
                    type="date"
                    class="form-control"
                    required
                  />
                </div>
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

    <!-- Modal Hapus Siswa -->
    <div ref="deleteModalEl" class="modal fade" tabindex="-1" aria-hidden="true">
      <div class="modal-dialog modal-dialog-centered modal-sm">
        <div class="modal-content border-0 shadow-sm">
          <div class="modal-header border-bottom">
            <h6 class="modal-title fw-bold">Hapus Siswa</h6>
            <button type="button" class="btn-close" data-bs-dismiss="modal" aria-label="Tutup"></button>
          </div>
          <div class="modal-body small">
            Yakin ingin menghapus data pemilih <strong>{{ deletingTarget?.nama }}</strong> ({{ deletingTarget?.nomor_pemilihan }})?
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
