//! API key lookup. Order: `setKey` value, then the `TYPESAFE_API_KEY`
//! environment variable, then the `aic_jev.key` file in the working directory.
//! The key is never logged or echoed back to Arma.

use std::io::Read;
use std::path::{Path, PathBuf};
use std::sync::{Mutex, OnceLock};
use std::time::{Duration, Instant, SystemTime};

/// Environment variable consulted after `setKey`.
pub const KEY_ENV_VAR: &str = "TYPESAFE_API_KEY";
/// File (one line, relative to the game's working directory) consulted last.
pub const KEY_FILE_NAME: &str = "aic_jev.key";
/// Maximum age of a cached key-file entry before re-reading, so same-tick
/// same-length in-place replacements do not stay stale indefinitely.
pub const KEY_CACHE_TTL: Duration = Duration::from_secs(2);
/// Largest key file read on the game thread (4 KiB).
pub const MAX_KEY_FILE_BYTES: u64 = 4096;

/// The key set at runtime through `setKey`. Overrides the environment and the file.
static RUNTIME_KEY: Mutex<Option<String>> = Mutex::new(None);

#[cfg(test)]
pub(crate) fn test_key_lock() -> std::sync::MutexGuard<'static, ()> {
    static LOCK: OnceLock<Mutex<()>> = OnceLock::new();
    LOCK.get_or_init(|| Mutex::new(()))
        .lock()
        .unwrap_or_else(|poisoned| poisoned.into_inner())
}

#[derive(Clone)]
struct CachedFileKey {
    path: PathBuf,
    modified: SystemTime,
    len: u64,
    cached_at: Instant,
    key: Option<String>,
}

static FILE_KEY_CACHE: OnceLock<Mutex<Option<CachedFileKey>>> = OnceLock::new();

fn file_key_cache() -> &'static Mutex<Option<CachedFileKey>> {
    FILE_KEY_CACHE.get_or_init(|| Mutex::new(None))
}

/// Stores (or, for an empty/invalid value, clears) the runtime key.
pub fn set_runtime_key(key: &str) {
    let mut slot = RUNTIME_KEY.lock().unwrap_or_else(|poisoned| poisoned.into_inner());
    *slot = non_empty(key);
}

/// Resolves the key to use for the next request, following the lookup order.
pub fn resolve_key() -> Option<String> {
    let runtime = || RUNTIME_KEY.lock().unwrap_or_else(|poisoned| poisoned.into_inner()).clone();
    let environment = || std::env::var(KEY_ENV_VAR).ok();
    let file = || read_key_file(Path::new(KEY_FILE_NAME));
    choose_key(&[&runtime, &environment, &file])
}

/// Returns the first source that yields a non-blank valid key. Sources are only
/// consulted until one succeeds, so the file is not read when `setKey` was used.
pub fn choose_key(sources: &[&dyn Fn() -> Option<String>]) -> Option<String> {
    sources
        .iter()
        .find_map(|source| source().and_then(|candidate| non_empty(&candidate)))
}

/// Reads the key file, caching the result against file metadata (`modified()`
/// and `len()`) for at most `KEY_CACHE_TTL`; missing or unreadable file means "no key".
pub fn read_key_file(path: &Path) -> Option<String> {
    let mut cache = file_key_cache().lock().unwrap_or_else(|poisoned| poisoned.into_inner());
    read_key_file_with_cache(&mut cache, path, KEY_CACHE_TTL)
}

fn read_key_file_with_cache(cache: &mut Option<CachedFileKey>, path: &Path, ttl: Duration) -> Option<String> {
    let meta = match std::fs::metadata(path) {
        Ok(meta) => meta,
        Err(err) => {
            if err.kind() == std::io::ErrorKind::NotFound
                && cache.as_ref().is_some_and(|entry| entry.path == path)
            {
                *cache = None;
            }
            return None;
        }
    };
    let modified = meta.modified().ok();
    let len = meta.len();
    let now = Instant::now();
    if let Some(mtime) = modified
        && let Some(entry) = cache.as_ref()
        && entry.path == path
        && entry.modified == mtime
        && entry.len == len
        && now.saturating_duration_since(entry.cached_at) < ttl
    {
        return entry.key.clone();
    }
    let key = if len > MAX_KEY_FILE_BYTES || !meta.is_file() {
        None
    } else {
        let mut file = match std::fs::File::open(path) {
            Ok(file) => file,
            Err(err) => {
                if err.kind() == std::io::ErrorKind::NotFound
                    && cache.as_ref().is_some_and(|entry| entry.path == path)
                {
                    *cache = None;
                }
                return None;
            }
        };
        let mut buf = Vec::with_capacity((len as usize).min(MAX_KEY_FILE_BYTES as usize + 1));
        match file.by_ref().take(MAX_KEY_FILE_BYTES + 1).read_to_end(&mut buf) {
            Ok(_) if (buf.len() as u64) <= MAX_KEY_FILE_BYTES => {
                std::str::from_utf8(&buf).ok().and_then(non_empty)
            }
            Ok(_) => None,
            Err(_) => {
                // Transient I/O error: do not poison the cache for KEY_CACHE_TTL.
                return None;
            }
        }
    };
    if let Some(mtime) = modified {
        *cache = Some(CachedFileKey {
            path: path.to_path_buf(),
            modified: mtime,
            len,
            cached_at: now,
            key: key.clone(),
        });
    }
    key
}

fn non_empty(candidate: &str) -> Option<String> {
    let stripped = candidate.trim();
    let stripped = stripped.strip_prefix('\u{FEFF}').unwrap_or(stripped).trim();
    if stripped.is_empty() || !stripped.bytes().all(|b| (0x21..=0x7e).contains(&b)) {
        None
    } else {
        Some(stripped.to_string())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::Cell;
    use std::sync::atomic::{AtomicUsize, Ordering};

    struct TempDir(PathBuf);

    impl TempDir {
        fn new(label: &str) -> Self {
            static SEQ: AtomicUsize = AtomicUsize::new(0);
            let n = SEQ.fetch_add(1, Ordering::Relaxed);
            let path = std::env::temp_dir().join(format!(
                "aic_jev_key_{label}_{}_{n}",
                std::process::id()
            ));
            let _ = std::fs::remove_dir_all(&path);
            std::fs::create_dir_all(&path).unwrap();
            Self(path)
        }

        fn path(&self) -> &Path {
            &self.0
        }
    }

    impl Drop for TempDir {
        fn drop(&mut self) {
            let _ = std::fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn choose_key_prefers_runtime_then_env_then_file() {
        let runtime = || Some("runtime-key".to_string());
        let environment = || Some("env-key".to_string());
        let file = || Some("file-key\n".to_string());
        assert_eq!(choose_key(&[&runtime, &environment, &file]), Some("runtime-key".to_string()));

        let no_runtime = || None;
        assert_eq!(choose_key(&[&no_runtime, &environment, &file]), Some("env-key".to_string()));

        let blank_environment = || Some("   ".to_string());
        assert_eq!(choose_key(&[&no_runtime, &blank_environment, &file]), Some("file-key".to_string()));

        let no_file = || None;
        assert_eq!(choose_key(&[&no_runtime, &blank_environment, &no_file]), None);
    }

    #[test]
    fn choose_key_stops_at_the_first_hit() {
        let file_reads = Cell::new(0);
        let runtime = || Some("runtime-key".to_string());
        let file = || {
            file_reads.set(file_reads.get() + 1);
            Some("file-key".to_string())
        };
        assert_eq!(choose_key(&[&runtime, &file]), Some("runtime-key".to_string()));
        assert_eq!(file_reads.get(), 0);
    }

    #[test]
    fn runtime_key_can_be_set_and_cleared() {
        let _lock = test_key_lock();
        set_runtime_key("  abc123  ");
        let stored = RUNTIME_KEY.lock().unwrap().clone();
        assert_eq!(stored, Some("abc123".to_string()));
        set_runtime_key("");
        assert_eq!(RUNTIME_KEY.lock().unwrap().clone(), None);
    }

    #[test]
    fn non_empty_strips_bom_and_rejects_unsafe_characters() {
        assert_eq!(non_empty("\u{FEFF}sk-test-123\r\n"), Some("sk-test-123".to_string()));
        assert_eq!(non_empty("  \u{FEFF}  sk-test-456  "), Some("sk-test-456".to_string()));
        assert_eq!(non_empty("\u{FEFF}   \n"), None);
        assert_eq!(non_empty("sk-line1\nsk-line2"), None);
        assert_eq!(non_empty("sk-line1\rsk-line2"), None);
        assert_eq!(non_empty("sk-with space"), None);
        assert_eq!(non_empty("sk-with\tcontrol"), None);
        assert_eq!(non_empty("sk-with\0nul"), None);
        assert_eq!(non_empty("sk-nön-ascii"), None);
        assert_eq!(non_empty("sk-del\x7f"), None);
    }

    #[test]
    fn read_key_file_trims_and_ignores_missing() {
        let dir = TempDir::new("trim");
        let path = dir.path().join(KEY_FILE_NAME);
        std::fs::write(&path, "  secret-from-file \r\n").unwrap();
        assert_eq!(read_key_file(&path), Some("secret-from-file".to_string()));
        std::fs::write(&path, "\u{FEFF}bom-secret\n").unwrap();
        assert_eq!(read_key_file(&path), Some("bom-secret".to_string()));
        std::fs::write(&path, "\n").unwrap();
        assert_eq!(read_key_file(&path), None);
        std::fs::remove_file(&path).unwrap();
        assert_eq!(read_key_file(&path), None);
    }

    #[test]
    fn read_key_file_rejects_oversized_and_multiline_files() {
        let dir = TempDir::new("limits");
        let path = dir.path().join(KEY_FILE_NAME);
        let mut cache = None;
        let big = "a".repeat((MAX_KEY_FILE_BYTES as usize) + 1);
        std::fs::write(&path, big).unwrap();
        assert_eq!(read_key_file_with_cache(&mut cache, &path, KEY_CACHE_TTL), None);
        std::fs::write(&path, "key-line-1\nkey-line-2\n").unwrap();
        assert_eq!(read_key_file_with_cache(&mut cache, &path, KEY_CACHE_TTL), None);
        // Replacing an oversized/invalid file with a valid key refreshes immediately via metadata change.
        std::fs::write(&path, "valid-key-789").unwrap();
        assert_eq!(
            read_key_file_with_cache(&mut cache, &path, KEY_CACHE_TTL),
            Some("valid-key-789".to_string())
        );
    }

    #[test]
    fn read_key_file_caches_repeat_reads_and_refreshes_on_change() {
        let dir = TempDir::new("cache");
        let path = dir.path().join(KEY_FILE_NAME);
        std::fs::write(&path, "first-key").unwrap();
        assert_eq!(read_key_file(&path), Some("first-key".to_string()));
        assert_eq!(read_key_file(&path), Some("first-key".to_string()));
        std::fs::write(&path, "second-longer-key").unwrap();
        assert_eq!(read_key_file(&path), Some("second-longer-key".to_string()));
        std::fs::remove_file(&path).unwrap();
        assert_eq!(read_key_file(&path), None);
    }

    #[test]
    fn read_key_file_refreshes_after_ttl_expiry() {
        let dir = TempDir::new("ttl");
        let path = dir.path().join(KEY_FILE_NAME);
        let ttl = Duration::from_millis(20);
        let mut cache = None;
        std::fs::write(&path, "same-len-1").unwrap();
        let orig_mtime = std::fs::metadata(&path).unwrap().modified().unwrap();
        assert_eq!(read_key_file_with_cache(&mut cache, &path, ttl), Some("same-len-1".to_string()));
        std::fs::write(&path, "same-len-2").unwrap();
        // Force identical mtime to simulate a same-tick, same-length replacement.
        std::fs::File::options()
            .write(true)
            .open(&path)
            .unwrap()
            .set_modified(orig_mtime)
            .unwrap();
        assert_eq!(read_key_file_with_cache(&mut cache, &path, ttl), Some("same-len-1".to_string()));
        std::thread::sleep(ttl + Duration::from_millis(10));
        assert_eq!(read_key_file_with_cache(&mut cache, &path, ttl), Some("same-len-2".to_string()));
    }
}
