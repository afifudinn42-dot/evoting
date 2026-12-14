import { createClient, type SupabaseClient } from '@supabase/supabase-js';

const supabaseUrl = import.meta.env.VITE_SUPABASE_URL?.trim() || '';
const supabaseAnonKey = import.meta.env.VITE_SUPABASE_ANON_KEY?.trim() || '';

export const isSupabaseConfigured = Boolean(supabaseUrl && supabaseAnonKey);

export const supabase: SupabaseClient = isSupabaseConfigured
  ? createClient(supabaseUrl, supabaseAnonKey, {
      auth: {
        persistSession: false,
        autoRefreshToken: false,
        detectSessionInUrl: false,
      },
    })
  : (new Proxy(
      {},
      {
        get() {
          throw new Error(
            'Konfigurasi Supabase belum diatur. Tambahkan VITE_SUPABASE_URL dan VITE_SUPABASE_ANON_KEY pada Settings -> Secrets.'
          );
        },
      }
    ) as SupabaseClient);

export const STORAGE_BUCKET = 'epramuka-assets';

export function isSchemaMissingError(err: unknown): boolean {
  if (!err || typeof err !== 'object') return false;
  const e = err as { code?: string; message?: string };
  return (
    e.code === 'PGRST205' ||
    e.code === 'PGRST202' ||
    e.code === '42P01' ||
    e.code === '42883' ||
    (typeof e.message === 'string' &&
      (e.message.includes('schema cache') ||
        e.message.includes('does not exist') ||
        e.message.includes('Could not find the function') ||
        e.message.includes('Could not find the table')))
  );
}

export function extractErrorMessage(err: unknown, fallback = 'Terjadi kesalahan sistem.'): string {
  if (!err) return fallback;
  if (typeof err === 'string') return err;
  if (typeof err === 'object') {
    const e = err as { message?: string; error_description?: string; hint?: string };
    return e.message || e.error_description || fallback;
  }
  return fallback;
}

export async function uploadImageAsset(
  file: File,
  folder: 'logos' | 'kandidat'
): Promise<string> {
  if (!isSupabaseConfigured) {
    throw new Error('Konfigurasi Supabase belum tersedia.');
  }

  const allowedTypes = ['image/jpeg', 'image/png', 'image/webp', 'image/svg+xml'];
  if (!allowedTypes.includes(file.type)) {
    throw new Error('Format file harus JPG, PNG, WebP, atau SVG.');
  }
  if (file.size > 2 * 1024 * 1024) {
    throw new Error('Ukuran gambar maksimal 2 MB.');
  }

  const ext = file.name.split('.').pop()?.toLowerCase() || 'png';
  const safeExt = ext.replace(/[^a-z0-9]/g, '') || 'png';
  const uniqueName = `${folder}/${Date.now()}-${Math.random().toString(36).slice(2, 10)}.${safeExt}`;

  const { error } = await supabase.storage
    .from(STORAGE_BUCKET)
    .upload(uniqueName, file, {
      cacheControl: '3600',
      upsert: false,
      contentType: file.type,
    });

  if (error) {
    throw new Error(`Gagal mengunggah gambar: ${error.message}`);
  }

  const { data } = supabase.storage.from(STORAGE_BUCKET).getPublicUrl(uniqueName);
  return data.publicUrl;
}
