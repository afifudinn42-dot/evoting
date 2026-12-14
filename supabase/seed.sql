-- ============================================================================
-- Optional Sample Seed Data for ePramuka
-- Jalankan setelah supabase/schema.sql jika ingin mengisi data awal contoh
-- ============================================================================

INSERT INTO public.kelas (nama_kelas, tingkat)
VALUES
  ('X-A', 'X'),
  ('X-B', 'X'),
  ('XI-IPA-1', 'XI'),
  ('XI-IPS-1', 'XI')
ON CONFLICT DO NOTHING;

INSERT INTO public.kandidat (nomor_urut, nama_ketua, nama_wakil, slogan, visi, misi)
VALUES
  (
    1,
    'Raka Pratama',
    'Siti Aisyah Putri',
    'Disiplin, Tangguh, Berkarakter Pramuka',
    'Mewujudkan Dewan Ambalan yang aktif, berprestasi, dan berlandaskan Tri Satya serta Dasa Darma.',
    '1. Meningkatkan latihan kepramukaan berbasis keterampilan praktis dan kepemimpinan.\n2. Mengadakan bakti sosial rutin dan kegiatan lintas ambalan.\n3. Mengoptimalkan dokumentasi digital dan transparansi program kerja.'
  ),
  (
    2,
    'Dimas Bagaskara',
    'Nadia Kusuma Wardani',
    'Bersatu Berkarya, Mengabdi Tanpa Batas',
    'Menjadikan Gerakan Pramuka sekolah sebagai wadah kreativitas, kepedulian lingkungan, dan solidaritas siswa.',
    '1. Menyelenggarakan perkemahan edukatif dan pelatihan tanggap bencana.\n2. Membangun program bank sampah dan penghijauan lingkungan sekolah.\n3. Membuka ruang aspirasi anggota sangga setiap bulan.'
  )
ON CONFLICT (nomor_urut) DO NOTHING;

INSERT INTO public.siswa (nomor_pemilihan, nama, tanggal_pemilihan, kelas_id)
SELECT '2026001', 'Ahmad Fauzi', DATE '2026-12-15', id FROM public.kelas WHERE nama_kelas = 'X-A'
ON CONFLICT DO NOTHING;

INSERT INTO public.siswa (nomor_pemilihan, nama, tanggal_pemilihan, kelas_id)
SELECT '2026002', 'Bunga Lestari', DATE '2026-12-15', id FROM public.kelas WHERE nama_kelas = 'X-B'
ON CONFLICT DO NOTHING;

INSERT INTO public.siswa (nomor_pemilihan, nama, tanggal_pemilihan, kelas_id)
SELECT '2026003', 'Candra Wijaya', DATE '2026-12-15', id FROM public.kelas WHERE nama_kelas = 'XI-IPA-1'
ON CONFLICT DO NOTHING;
