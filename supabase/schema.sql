-- ============================================================================
-- ePramuka Database Schema, Constraints, RLS Policies, RPCs & Storage Setup
-- Jalankan script ini pada Supabase Dashboard -> SQL Editor
-- ============================================================================

-- 1. Extensions
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- 2. Tables
CREATE TABLE IF NOT EXISTS public.admins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  username text NOT NULL,
  password_hash text NOT NULL,
  nama_lengkap text NOT NULL DEFAULT 'Administrator',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT admins_username_not_empty CHECK (char_length(trim(username)) >= 3)
);

CREATE UNIQUE INDEX IF NOT EXISTS admins_username_lower_uidx
  ON public.admins (lower(trim(username)));

CREATE TABLE IF NOT EXISTS public.admin_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id uuid NOT NULL REFERENCES public.admins(id) ON DELETE CASCADE,
  token_hash text UNIQUE NOT NULL,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.pengaturan (
  id integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  nama_sekolah text NOT NULL DEFAULT 'SMP Negeri 2 Widodaren',
  logo_url text,
  periode_pemilihan text NOT NULL DEFAULT '2026 / 2027',
  judul_pemilihan text NOT NULL DEFAULT 'Pemilihan Ketua & Wakil Ketua Dewan Ambalan Pramuka',
  status_pemilihan text NOT NULL DEFAULT 'aktif' CHECK (status_pemilihan IN ('aktif', 'nonaktif')),
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO public.pengaturan (id)
VALUES (1)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS public.kelas (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nama_kelas text NOT NULL,
  tingkat text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT kelas_nama_not_empty CHECK (char_length(trim(nama_kelas)) >= 1)
);

CREATE UNIQUE INDEX IF NOT EXISTS kelas_nama_lower_uidx
  ON public.kelas (lower(trim(nama_kelas)));

CREATE TABLE IF NOT EXISTS public.siswa (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nomor_pemilihan text NOT NULL,
  nama text NOT NULL,
  tanggal_pemilihan date NOT NULL,
  kelas_id uuid NOT NULL REFERENCES public.kelas(id) ON DELETE RESTRICT,
  sudah_memilih boolean NOT NULL DEFAULT false,
  waktu_memilih timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT siswa_nomor_not_empty CHECK (char_length(trim(nomor_pemilihan)) >= 2),
  CONSTRAINT siswa_nama_not_empty CHECK (char_length(trim(nama)) >= 2)
);

CREATE UNIQUE INDEX IF NOT EXISTS siswa_nomor_pemilihan_uidx
  ON public.siswa (upper(trim(nomor_pemilihan)));

CREATE INDEX IF NOT EXISTS siswa_kelas_id_idx ON public.siswa (kelas_id);
CREATE INDEX IF NOT EXISTS siswa_status_idx ON public.siswa (sudah_memilih);

CREATE TABLE IF NOT EXISTS public.kandidat (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  nomor_urut integer UNIQUE NOT NULL CHECK (nomor_urut > 0),
  nama_ketua text NOT NULL,
  nama_wakil text NOT NULL,
  foto_url text,
  slogan text NOT NULL DEFAULT '',
  visi text NOT NULL DEFAULT '',
  misi text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT kandidat_ketua_not_empty CHECK (char_length(trim(nama_ketua)) >= 2),
  CONSTRAINT kandidat_wakil_not_empty CHECK (char_length(trim(nama_wakil)) >= 2)
);

-- Bukti hak suara sudah digunakan (1 baris per siswa = maksimal 1 suara secara fisik di DB)
-- Sengaja TIDAK menyimpan kandidat_id untuk menjamin kerahasiaan pilihan siswa
CREATE TABLE IF NOT EXISTS public.voter_receipts (
  siswa_id uuid PRIMARY KEY REFERENCES public.siswa(id) ON DELETE CASCADE,
  voted_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.voter_sessions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  siswa_id uuid NOT NULL REFERENCES public.siswa(id) ON DELETE CASCADE,
  token_hash text UNIQUE NOT NULL,
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Kotak suara anonim: TIDAK memiliki kolom siswa_id atau identitas pemilih apapun
CREATE TABLE IF NOT EXISTS public.kotak_suara (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kandidat_id uuid NOT NULL REFERENCES public.kandidat(id) ON DELETE RESTRICT,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS kotak_suara_kandidat_idx ON public.kotak_suara (kandidat_id);

-- 3. Row Level Security (RLS)
ALTER TABLE public.admins ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pengaturan ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.kelas ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.siswa ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.kandidat ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.voter_receipts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.voter_sessions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.kotak_suara ENABLE ROW LEVEL SECURITY;

-- Pengaturan dan daftar kandidat dapat dibaca publik (halaman login & bilik suara)
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT ON public.pengaturan TO anon, authenticated;
GRANT SELECT ON public.kandidat TO anon, authenticated;

DROP POLICY IF EXISTS "Public read pengaturan" ON public.pengaturan;
CREATE POLICY "Public read pengaturan"
  ON public.pengaturan FOR SELECT
  TO anon, authenticated
  USING (true);

DROP POLICY IF EXISTS "Public read kandidat" ON public.kandidat;
CREATE POLICY "Public read kandidat"
  ON public.kandidat FOR SELECT
  TO anon, authenticated
  USING (true);

-- Tabel sensitif (admins, admin_sessions, kelas, siswa, voter_receipts, voter_sessions, kotak_suara)
-- tidak memiliki policy SELECT/INSERT/UPDATE/DELETE langsung untuk anon/authenticated.
-- Seluruh mutasi & query sensitif hanya melalui fungsi RPC SECURITY DEFINER tervalidasi.

-- 4. Internal Security Helpers
CREATE OR REPLACE FUNCTION public.require_admin_session(p_admin_token text)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_admin_id uuid;
  v_token_hash text;
BEGIN
  IF p_admin_token IS NULL OR char_length(trim(p_admin_token)) < 16 THEN
    RAISE EXCEPTION 'Sesi admin tidak valid. Silakan login kembali.';
  END IF;

  v_token_hash := encode(digest(p_admin_token, 'sha256'), 'hex');

  SELECT admin_id INTO v_admin_id
  FROM public.admin_sessions
  WHERE token_hash = v_token_hash
    AND expires_at > now()
  LIMIT 1;

  IF v_admin_id IS NULL THEN
    RAISE EXCEPTION 'Sesi admin telah berakhir atau tidak valid.';
  END IF;

  RETURN v_admin_id;
END;
$$;

REVOKE ALL ON FUNCTION public.require_admin_session(text) FROM PUBLIC;

-- 5. Admin Auth & Bootstrap RPCs
CREATE OR REPLACE FUNCTION public.admin_bootstrap_status()
RETURNS jsonb
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
  SELECT jsonb_build_object(
    'needs_setup', (SELECT COUNT(*) = 0 FROM public.admins)
  );
$$;

CREATE OR REPLACE FUNCTION public.admin_bootstrap_setup(
  p_username text,
  p_password text,
  p_nama_lengkap text DEFAULT 'Administrator'
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_count integer;
  v_clean_username text;
  v_admin_id uuid;
  v_raw_token text;
  v_token_hash text;
BEGIN
  LOCK TABLE public.admins IN SHARE ROW EXCLUSIVE MODE;

  SELECT COUNT(*) INTO v_count FROM public.admins;
  IF v_count > 0 THEN
    RAISE EXCEPTION 'Akun admin sudah terdaftar. Gunakan halaman login admin.';
  END IF;

  v_clean_username := lower(trim(COALESCE(p_username, '')));
  IF char_length(v_clean_username) < 3 THEN
    RAISE EXCEPTION 'Username minimal 3 karakter.';
  END IF;

  IF p_password IS NULL OR char_length(p_password) < 6 THEN
    RAISE EXCEPTION 'Password minimal 6 karakter.';
  END IF;

  INSERT INTO public.admins (username, password_hash, nama_lengkap)
  VALUES (
    v_clean_username,
    crypt(p_password, gen_salt('bf', 10)),
    COALESCE(NULLIF(trim(p_nama_lengkap), ''), 'Administrator')
  )
  RETURNING id INTO v_admin_id;

  v_raw_token := encode(gen_random_bytes(32), 'hex');
  v_token_hash := encode(digest(v_raw_token, 'sha256'), 'hex');

  INSERT INTO public.admin_sessions (admin_id, token_hash, expires_at)
  VALUES (v_admin_id, v_token_hash, now() + interval '12 hours');

  RETURN jsonb_build_object(
    'token', v_raw_token,
    'admin', jsonb_build_object(
      'id', v_admin_id,
      'username', v_clean_username,
      'nama_lengkap', COALESCE(NULLIF(trim(p_nama_lengkap), ''), 'Administrator')
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_login(
  p_username text,
  p_password text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_admin record;
  v_raw_token text;
  v_token_hash text;
BEGIN
  SELECT id, username, password_hash, nama_lengkap
  INTO v_admin
  FROM public.admins
  WHERE lower(trim(username)) = lower(trim(COALESCE(p_username, '')))
  LIMIT 1;

  IF v_admin.id IS NULL OR v_admin.password_hash <> crypt(COALESCE(p_password, ''), v_admin.password_hash) THEN
    RAISE EXCEPTION 'Username atau password admin salah.';
  END IF;

  -- Bersihkan sesi kedaluwarsa milik admin ini
  DELETE FROM public.admin_sessions
  WHERE admin_id = v_admin.id AND expires_at <= now();

  v_raw_token := encode(gen_random_bytes(32), 'hex');
  v_token_hash := encode(digest(v_raw_token, 'sha256'), 'hex');

  INSERT INTO public.admin_sessions (admin_id, token_hash, expires_at)
  VALUES (v_admin.id, v_token_hash, now() + interval '12 hours');

  RETURN jsonb_build_object(
    'token', v_raw_token,
    'admin', jsonb_build_object(
      'id', v_admin.id,
      'username', v_admin.username,
      'nama_lengkap', v_admin.nama_lengkap
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_verify_session(p_admin_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_admin_id uuid;
  v_admin record;
BEGIN
  v_admin_id := public.require_admin_session(p_admin_token);

  SELECT id, username, nama_lengkap
  INTO v_admin
  FROM public.admins
  WHERE id = v_admin_id;

  RETURN jsonb_build_object(
    'id', v_admin.id,
    'username', v_admin.username,
    'nama_lengkap', v_admin.nama_lengkap
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_logout(p_admin_token text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
BEGIN
  IF p_admin_token IS NOT NULL AND char_length(p_admin_token) >= 16 THEN
    DELETE FROM public.admin_sessions
    WHERE token_hash = encode(digest(p_admin_token, 'sha256'), 'hex');
  END IF;
END;
$$;

-- 6. Admin Dashboard & Perolehan Suara RPCs (Tanpa Identitas Pilihan Siswa)
CREATE OR REPLACE FUNCTION public.admin_get_dashboard_stats(p_admin_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_total_siswa integer;
  v_total_kelas integer;
  v_total_kandidat integer;
  v_sudah_memilih integer;
  v_belum_memilih integer;
  v_partisipasi numeric;
  v_per_kelas jsonb;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT COUNT(*),
         COUNT(*) FILTER (WHERE sudah_memilih = true),
         COUNT(*) FILTER (WHERE sudah_memilih = false)
  INTO v_total_siswa, v_sudah_memilih, v_belum_memilih
  FROM public.siswa;

  SELECT COUNT(*) INTO v_total_kelas FROM public.kelas;
  SELECT COUNT(*) INTO v_total_kandidat FROM public.kandidat;

  IF v_total_siswa > 0 THEN
    v_partisipasi := round((v_sudah_memilih::numeric / v_total_siswa::numeric) * 100, 1);
  ELSE
    v_partisipasi := 0;
  END IF;

  SELECT COALESCE(jsonb_agg(row_data ORDER BY nama_kelas ASC), '[]'::jsonb)
  INTO v_per_kelas
  FROM (
    SELECT
      k.id,
      k.nama_kelas,
      k.tingkat,
      COUNT(s.id)::integer AS total_siswa,
      COUNT(s.id) FILTER (WHERE s.sudah_memilih = true)::integer AS sudah_memilih,
      COUNT(s.id) FILTER (WHERE s.sudah_memilih = false)::integer AS belum_memilih,
      CASE
        WHEN COUNT(s.id) > 0 THEN round((COUNT(s.id) FILTER (WHERE s.sudah_memilih = true)::numeric / COUNT(s.id)::numeric) * 100, 1)
        ELSE 0
      END AS partisipasi_persen
    FROM public.kelas k
    LEFT JOIN public.siswa s ON s.kelas_id = k.id
    GROUP BY k.id, k.nama_kelas, k.tingkat
  ) AS row_data;

  RETURN jsonb_build_object(
    'total_siswa', v_total_siswa,
    'total_kelas', v_total_kelas,
    'total_kandidat', v_total_kandidat,
    'sudah_memilih', v_sudah_memilih,
    'belum_memilih', v_belum_memilih,
    'partisipasi_persen', v_partisipasi,
    'per_kelas', v_per_kelas
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_get_perolehan_suara(p_admin_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_total_suara integer;
  v_total_siswa integer;
  v_kandidat_list jsonb;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT COUNT(*) INTO v_total_suara FROM public.kotak_suara;
  SELECT COUNT(*) INTO v_total_siswa FROM public.siswa;

  SELECT COALESCE(jsonb_agg(item ORDER BY nomor_urut ASC), '[]'::jsonb)
  INTO v_kandidat_list
  FROM (
    SELECT
      k.id,
      k.nomor_urut,
      k.nama_ketua,
      k.nama_wakil,
      k.foto_url,
      k.slogan,
      COUNT(ks.id)::integer AS jumlah_suara,
      CASE
        WHEN v_total_suara > 0 THEN round((COUNT(ks.id)::numeric / v_total_suara::numeric) * 100, 2)
        ELSE 0
      END AS persentase
    FROM public.kandidat k
    LEFT JOIN public.kotak_suara ks ON ks.kandidat_id = k.id
    GROUP BY k.id, k.nomor_urut, k.nama_ketua, k.nama_wakil, k.foto_url, k.slogan
  ) AS item;

  RETURN jsonb_build_object(
    'total_suara', v_total_suara,
    'total_siswa', v_total_siswa,
    'kandidat', v_kandidat_list
  );
END;
$$;

-- 7. Admin Kelas CRUD RPCs
CREATE OR REPLACE FUNCTION public.admin_list_kelas(p_admin_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_result jsonb;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT COALESCE(jsonb_agg(row_data ORDER BY nama_kelas ASC), '[]'::jsonb)
  INTO v_result
  FROM (
    SELECT
      k.id,
      k.nama_kelas,
      k.tingkat,
      k.created_at,
      COUNT(s.id)::integer AS jumlah_siswa
    FROM public.kelas k
    LEFT JOIN public.siswa s ON s.kelas_id = k.id
    GROUP BY k.id, k.nama_kelas, k.tingkat, k.created_at
  ) AS row_data;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_create_kelas(
  p_admin_token text,
  p_nama_kelas text,
  p_tingkat text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_row public.kelas;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  INSERT INTO public.kelas (nama_kelas, tingkat)
  VALUES (trim(p_nama_kelas), trim(COALESCE(p_tingkat, '')))
  RETURNING * INTO v_row;

  RETURN to_jsonb(v_row);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Nama kelas "%" sudah terdaftar.', trim(p_nama_kelas);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_kelas(
  p_admin_token text,
  p_id uuid,
  p_nama_kelas text,
  p_tingkat text DEFAULT ''
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_row public.kelas;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  UPDATE public.kelas
  SET nama_kelas = trim(p_nama_kelas),
      tingkat = trim(COALESCE(p_tingkat, ''))
  WHERE id = p_id
  RETURNING * INTO v_row;

  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'Data kelas tidak ditemukan.';
  END IF;

  RETURN to_jsonb(v_row);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Nama kelas "%" sudah digunakan.', trim(p_nama_kelas);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_delete_kelas(
  p_admin_token text,
  p_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_count integer;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT COUNT(*) INTO v_count FROM public.siswa WHERE kelas_id = p_id;
  IF v_count > 0 THEN
    RAISE EXCEPTION 'Kelas tidak dapat dihapus karena masih memiliki % siswa terdaftar.', v_count;
  END IF;

  DELETE FROM public.kelas WHERE id = p_id;
END;
$$;

-- 8. Admin Siswa CRUD RPCs
CREATE OR REPLACE FUNCTION public.admin_list_siswa(p_admin_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_result jsonb;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT COALESCE(jsonb_agg(row_data ORDER BY nama ASC), '[]'::jsonb)
  INTO v_result
  FROM (
    SELECT
      s.id,
      s.nomor_pemilihan,
      s.nama,
      s.tanggal_pemilihan,
      s.kelas_id,
      k.nama_kelas,
      s.sudah_memilih,
      s.waktu_memilih,
      s.created_at
    FROM public.siswa s
    JOIN public.kelas k ON k.id = s.kelas_id
  ) AS row_data;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_create_siswa(
  p_admin_token text,
  p_nomor_pemilihan text,
  p_nama text,
  p_tanggal_pemilihan date,
  p_kelas_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_row public.siswa;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  INSERT INTO public.siswa (nomor_pemilihan, nama, tanggal_pemilihan, kelas_id)
  VALUES (upper(trim(p_nomor_pemilihan)), trim(p_nama), p_tanggal_pemilihan, p_kelas_id)
  RETURNING * INTO v_row;

  RETURN to_jsonb(v_row);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Nomor Pemilihan "%" sudah digunakan.', upper(trim(p_nomor_pemilihan));
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_bulk_create_siswa(
  p_admin_token text,
  p_items jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_item jsonb;
  v_inserted integer := 0;
  v_skipped integer := 0;
  v_nomor text;
  v_nama text;
  v_tanggal date;
  v_kelas_id uuid;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' THEN
    RAISE EXCEPTION 'Format daftar siswa tidak valid.';
  END IF;

  FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
  LOOP
    v_nomor := upper(trim(COALESCE(v_item->>'nomor_pemilihan', '')));
    v_nama := trim(COALESCE(v_item->>'nama', ''));
    v_tanggal := (v_item->>'tanggal_pemilihan')::date;
    v_kelas_id := (v_item->>'kelas_id')::uuid;

    IF char_length(v_nomor) >= 2 AND char_length(v_nama) >= 2 AND v_tanggal IS NOT NULL AND v_kelas_id IS NOT NULL THEN
      BEGIN
        INSERT INTO public.siswa (nomor_pemilihan, nama, tanggal_pemilihan, kelas_id)
        VALUES (v_nomor, v_nama, v_tanggal, v_kelas_id);
        v_inserted := v_inserted + 1;
      EXCEPTION
        WHEN unique_violation THEN
          v_skipped := v_skipped + 1;
      END;
    ELSE
      v_skipped := v_skipped + 1;
    END IF;
  END LOOP;

  RETURN jsonb_build_object(
    'inserted', v_inserted,
    'skipped', v_skipped
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_siswa(
  p_admin_token text,
  p_id uuid,
  p_nomor_pemilihan text,
  p_nama text,
  p_tanggal_pemilihan date,
  p_kelas_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_row public.siswa;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  UPDATE public.siswa
  SET nomor_pemilihan = upper(trim(p_nomor_pemilihan)),
      nama = trim(p_nama),
      tanggal_pemilihan = p_tanggal_pemilihan,
      kelas_id = p_kelas_id,
      updated_at = now()
  WHERE id = p_id
  RETURNING * INTO v_row;

  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'Data siswa tidak ditemukan.';
  END IF;

  RETURN to_jsonb(v_row);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Nomor Pemilihan "%" sudah digunakan siswa lain.', upper(trim(p_nomor_pemilihan));
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_delete_siswa(
  p_admin_token text,
  p_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_sudah_memilih boolean;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT sudah_memilih INTO v_sudah_memilih FROM public.siswa WHERE id = p_id;
  IF v_sudah_memilih IS NULL THEN
    RAISE EXCEPTION 'Data siswa tidak ditemukan.';
  END IF;

  IF v_sudah_memilih THEN
    RAISE EXCEPTION 'Siswa yang sudah menggunakan hak suara tidak dapat dihapus demi menjaga integritas total suara.';
  END IF;

  DELETE FROM public.siswa WHERE id = p_id;
END;
$$;

-- 9. Admin Kandidat CRUD RPCs
CREATE OR REPLACE FUNCTION public.admin_list_kandidat(p_admin_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_result jsonb;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT COALESCE(jsonb_agg(to_jsonb(k) ORDER BY k.nomor_urut ASC), '[]'::jsonb)
  INTO v_result
  FROM public.kandidat k;

  RETURN v_result;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_create_kandidat(
  p_admin_token text,
  p_nomor_urut integer,
  p_nama_ketua text,
  p_nama_wakil text,
  p_foto_url text,
  p_slogan text,
  p_visi text,
  p_misi text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_row public.kandidat;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  INSERT INTO public.kandidat (nomor_urut, nama_ketua, nama_wakil, foto_url, slogan, visi, misi)
  VALUES (
    p_nomor_urut,
    trim(p_nama_ketua),
    trim(p_nama_wakil),
    NULLIF(trim(COALESCE(p_foto_url, '')), ''),
    trim(COALESCE(p_slogan, '')),
    trim(COALESCE(p_visi, '')),
    trim(COALESCE(p_misi, ''))
  )
  RETURNING * INTO v_row;

  RETURN to_jsonb(v_row);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Nomor urut % sudah digunakan kandidat lain.', p_nomor_urut;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_update_kandidat(
  p_admin_token text,
  p_id uuid,
  p_nomor_urut integer,
  p_nama_ketua text,
  p_nama_wakil text,
  p_foto_url text,
  p_slogan text,
  p_visi text,
  p_misi text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_row public.kandidat;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  UPDATE public.kandidat
  SET nomor_urut = p_nomor_urut,
      nama_ketua = trim(p_nama_ketua),
      nama_wakil = trim(p_nama_wakil),
      foto_url = NULLIF(trim(COALESCE(p_foto_url, '')), ''),
      slogan = trim(COALESCE(p_slogan, '')),
      visi = trim(COALESCE(p_visi, '')),
      misi = trim(COALESCE(p_misi, '')),
      updated_at = now()
  WHERE id = p_id
  RETURNING * INTO v_row;

  IF v_row.id IS NULL THEN
    RAISE EXCEPTION 'Kandidat tidak ditemukan.';
  END IF;

  RETURN to_jsonb(v_row);
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Nomor urut % sudah digunakan kandidat lain.', p_nomor_urut;
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_delete_kandidat(
  p_admin_token text,
  p_id uuid
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_votes integer;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  SELECT COUNT(*) INTO v_votes FROM public.kotak_suara WHERE kandidat_id = p_id;
  IF v_votes > 0 THEN
    RAISE EXCEPTION 'Kandidat yang sudah memiliki % suara tidak dapat dihapus.', v_votes;
  END IF;

  DELETE FROM public.kandidat WHERE id = p_id;
END;
$$;

-- 10. Admin Pengaturan & Ganti Kredensial RPCs
CREATE OR REPLACE FUNCTION public.admin_update_pengaturan(
  p_admin_token text,
  p_nama_sekolah text,
  p_logo_url text,
  p_periode_pemilihan text,
  p_judul_pemilihan text,
  p_status_pemilihan text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_row public.pengaturan;
BEGIN
  PERFORM public.require_admin_session(p_admin_token);

  UPDATE public.pengaturan
  SET nama_sekolah = trim(p_nama_sekolah),
      logo_url = NULLIF(trim(COALESCE(p_logo_url, '')), ''),
      periode_pemilihan = trim(p_periode_pemilihan),
      judul_pemilihan = trim(p_judul_pemilihan),
      status_pemilihan = p_status_pemilihan,
      updated_at = now()
  WHERE id = 1
  RETURNING * INTO v_row;

  RETURN to_jsonb(v_row);
END;
$$;

CREATE OR REPLACE FUNCTION public.admin_change_credentials(
  p_admin_token text,
  p_current_password text,
  p_new_username text,
  p_new_password text DEFAULT NULL,
  p_nama_lengkap text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_admin_id uuid;
  v_admin record;
  v_clean_username text;
BEGIN
  v_admin_id := public.require_admin_session(p_admin_token);

  SELECT id, username, password_hash, nama_lengkap
  INTO v_admin
  FROM public.admins
  WHERE id = v_admin_id;

  IF v_admin.password_hash <> crypt(COALESCE(p_current_password, ''), v_admin.password_hash) THEN
    RAISE EXCEPTION 'Password saat ini tidak sesuai.';
  END IF;

  v_clean_username := lower(trim(COALESCE(p_new_username, v_admin.username)));
  IF char_length(v_clean_username) < 3 THEN
    RAISE EXCEPTION 'Username baru minimal 3 karakter.';
  END IF;

  IF p_new_password IS NOT NULL AND char_length(p_new_password) > 0 AND char_length(p_new_password) < 6 THEN
    RAISE EXCEPTION 'Password baru minimal 6 karakter.';
  END IF;

  UPDATE public.admins
  SET username = v_clean_username,
      nama_lengkap = COALESCE(NULLIF(trim(COALESCE(p_nama_lengkap, '')), ''), v_admin.nama_lengkap),
      password_hash = CASE
        WHEN p_new_password IS NOT NULL AND char_length(p_new_password) >= 6
          THEN crypt(p_new_password, gen_salt('bf', 10))
        ELSE password_hash
      END,
      updated_at = now()
  WHERE id = v_admin_id
  RETURNING id, username, nama_lengkap INTO v_admin;

  RETURN jsonb_build_object(
    'id', v_admin.id,
    'username', v_admin.username,
    'nama_lengkap', v_admin.nama_lengkap
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Username "%" sudah digunakan akun lain.', v_clean_username;
END;
$$;

-- 11. Student (Siswa) Login & Atomic One-Vote RPCs
CREATE OR REPLACE FUNCTION public.siswa_login(
  p_nomor_pemilihan text,
  p_tanggal_pemilihan date
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_siswa record;
  v_status_pemilihan text;
  v_raw_token text;
  v_token_hash text;
BEGIN
  SELECT status_pemilihan INTO v_status_pemilihan FROM public.pengaturan WHERE id = 1;

  SELECT s.id, s.nomor_pemilihan, s.nama, s.tanggal_pemilihan, s.kelas_id,
         k.nama_kelas, s.sudah_memilih, s.waktu_memilih
  INTO v_siswa
  FROM public.siswa s
  JOIN public.kelas k ON k.id = s.kelas_id
  WHERE upper(trim(s.nomor_pemilihan)) = upper(trim(COALESCE(p_nomor_pemilihan, '')))
    AND s.tanggal_pemilihan = p_tanggal_pemilihan
  LIMIT 1;

  IF v_siswa.id IS NULL THEN
    RAISE EXCEPTION 'Nomor Pemilihan atau Tanggal Pemilihan tidak ditemukan.';
  END IF;

  IF v_status_pemilihan = 'nonaktif' AND v_siswa.sudah_memilih = false THEN
    RAISE EXCEPTION 'Pemilihan saat ini sedang ditutup oleh panitia.';
  END IF;

  -- Bersihkan sesi lama pemilih ini agar hanya sesi terbaru yang aktif
  DELETE FROM public.voter_sessions
  WHERE siswa_id = v_siswa.id;

  v_raw_token := encode(gen_random_bytes(32), 'hex');
  v_token_hash := encode(digest(v_raw_token, 'sha256'), 'hex');

  INSERT INTO public.voter_sessions (siswa_id, token_hash, expires_at)
  VALUES (v_siswa.id, v_token_hash, now() + interval '30 minutes');

  RETURN jsonb_build_object(
    'token', v_raw_token,
    'siswa', jsonb_build_object(
      'id', v_siswa.id,
      'nomor_pemilihan', v_siswa.nomor_pemilihan,
      'nama', v_siswa.nama,
      'tanggal_pemilihan', v_siswa.tanggal_pemilihan,
      'kelas_id', v_siswa.kelas_id,
      'nama_kelas', v_siswa.nama_kelas,
      'sudah_memilih', v_siswa.sudah_memilih,
      'waktu_memilih', v_siswa.waktu_memilih
    )
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.siswa_get_profile(p_voter_token text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_token_hash text;
  v_siswa record;
BEGIN
  IF p_voter_token IS NULL OR char_length(p_voter_token) < 16 THEN
    RAISE EXCEPTION 'Sesi pemilih tidak valid.';
  END IF;

  v_token_hash := encode(digest(p_voter_token, 'sha256'), 'hex');

  SELECT s.id, s.nomor_pemilihan, s.nama, s.tanggal_pemilihan, s.kelas_id,
         k.nama_kelas, s.sudah_memilih, s.waktu_memilih
  INTO v_siswa
  FROM public.voter_sessions vs
  JOIN public.siswa s ON s.id = vs.siswa_id
  JOIN public.kelas k ON k.id = s.kelas_id
  WHERE vs.token_hash = v_token_hash
    AND vs.expires_at > now()
  LIMIT 1;

  IF v_siswa.id IS NULL THEN
    RAISE EXCEPTION 'Sesi pemilih telah berakhir. Silakan login ulang.';
  END IF;

  RETURN jsonb_build_object(
    'id', v_siswa.id,
    'nomor_pemilihan', v_siswa.nomor_pemilihan,
    'nama', v_siswa.nama,
    'tanggal_pemilihan', v_siswa.tanggal_pemilihan,
    'kelas_id', v_siswa.kelas_id,
    'nama_kelas', v_siswa.nama_kelas,
    'sudah_memilih', v_siswa.sudah_memilih,
    'waktu_memilih', v_siswa.waktu_memilih
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.siswa_submit_vote(
  p_voter_token text,
  p_kandidat_id uuid
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_token_hash text;
  v_siswa_id uuid;
  v_sudah_memilih boolean;
  v_status_pemilihan text;
  v_kandidat_exists boolean;
BEGIN
  IF p_voter_token IS NULL OR char_length(p_voter_token) < 16 THEN
    RAISE EXCEPTION 'Sesi pemilih tidak valid. Silakan login kembali.';
  END IF;

  SELECT status_pemilihan INTO v_status_pemilihan FROM public.pengaturan WHERE id = 1;
  IF v_status_pemilihan = 'nonaktif' THEN
    RAISE EXCEPTION 'Pemilihan sedang ditutup oleh panitia.';
  END IF;

  v_token_hash := encode(digest(p_voter_token, 'sha256'), 'hex');

  SELECT siswa_id INTO v_siswa_id
  FROM public.voter_sessions
  WHERE token_hash = v_token_hash
    AND expires_at > now()
  LIMIT 1;

  IF v_siswa_id IS NULL THEN
    RAISE EXCEPTION 'Sesi pemilih telah berakhir atau sudah digunakan.';
  END IF;

  SELECT EXISTS(SELECT 1 FROM public.kandidat WHERE id = p_kandidat_id) INTO v_kandidat_exists;
  IF NOT v_kandidat_exists THEN
    RAISE EXCEPTION 'Kandidat yang dipilih tidak ditemukan.';
  END IF;

  -- Row-level lock mencegah race condition dari multi-tab atau request paralel
  SELECT sudah_memilih INTO v_sudah_memilih
  FROM public.siswa
  WHERE id = v_siswa_id
  FOR UPDATE;

  IF v_sudah_memilih THEN
    RAISE EXCEPTION 'Anda sudah menggunakan hak suara';
  END IF;

  -- Constraint PRIMARY KEY (siswa_id) pada voter_receipts menjamin 1 suara secara fisik di DB
  INSERT INTO public.voter_receipts (siswa_id)
  VALUES (v_siswa_id);

  -- Tandai siswa sudah memilih tanpa menyimpan pilihan kandidatnya
  UPDATE public.siswa
  SET sudah_memilih = true,
      waktu_memilih = now(),
      updated_at = now()
  WHERE id = v_siswa_id;

  -- Masukkan suara anonim ke kotak_suara tanpa referensi ke siswa_id
  INSERT INTO public.kotak_suara (kandidat_id)
  VALUES (p_kandidat_id);

  -- Hapus seluruh sesi aktif pemilih di database
  DELETE FROM public.voter_sessions
  WHERE siswa_id = v_siswa_id;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Suara Anda berhasil dicatat, terima kasih telah berpartisipasi'
  );
EXCEPTION
  WHEN unique_violation THEN
    RAISE EXCEPTION 'Anda sudah menggunakan hak suara';
END;
$$;

CREATE OR REPLACE FUNCTION public.siswa_logout(p_voter_token text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
BEGIN
  IF p_voter_token IS NOT NULL AND char_length(p_voter_token) >= 16 THEN
    DELETE FROM public.voter_sessions
    WHERE token_hash = encode(digest(p_voter_token, 'sha256'), 'hex');
  END IF;
END;
$$;

-- 12. Supabase Storage Bucket & Policies (Logo Sekolah & Foto Kandidat)
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'epramuka-assets',
  'epramuka-assets',
  true,
  2097152,
  ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/svg+xml']
)
ON CONFLICT (id) DO UPDATE SET
  public = true,
  file_size_limit = 2097152,
  allowed_mime_types = ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/svg+xml'];

DROP POLICY IF EXISTS "Public read epramuka-assets" ON storage.objects;
CREATE POLICY "Public read epramuka-assets"
  ON storage.objects FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'epramuka-assets');

DROP POLICY IF EXISTS "Upload epramuka-assets logos and kandidat" ON storage.objects;
CREATE POLICY "Upload epramuka-assets logos and kandidat"
  ON storage.objects FOR INSERT
  TO anon, authenticated
  WITH CHECK (
    bucket_id = 'epramuka-assets'
    AND (storage.foldername(name))[1] IN ('logos', 'kandidat')
  );

DROP POLICY IF EXISTS "Update epramuka-assets logos and kandidat" ON storage.objects;
CREATE POLICY "Update epramuka-assets logos and kandidat"
  ON storage.objects FOR UPDATE
  TO anon, authenticated
  USING (
    bucket_id = 'epramuka-assets'
    AND (storage.foldername(name))[1] IN ('logos', 'kandidat')
  );

DROP POLICY IF EXISTS "Delete epramuka-assets logos and kandidat" ON storage.objects;
CREATE POLICY "Delete epramuka-assets logos and kandidat"
  ON storage.objects FOR DELETE
  TO anon, authenticated
  USING (
    bucket_id = 'epramuka-assets'
    AND (storage.foldername(name))[1] IN ('logos', 'kandidat')
  );
