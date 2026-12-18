//! API key lookup. Order: `setKey` value, then the `TYPESAFE_API_KEY`
//! environment variable, then the `aic_jev.key` file in the working directory.
//! The key is never logged or echoed back to Arma.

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

/// The key set at runtime through `setKey`. Overrides the environment and the file.
static RUNTIME_KEY: Mutex<Option<String>> = Mutex::new(None);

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

/// Stores (or, for an empty value, clears) the runtime key.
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

/// Returns the first source that yields a non-blank key. Sources are only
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
    let Ok(meta) = std::fs::metadata(path) else {
        if cache.as_ref().is_some_and(|entry| entry.path == path) {
            *cache = None;
        }
        return None;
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
    let key = std::fs::read_to_string(path).ok().and_then(|contents| non_empty(&contents));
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
    let trimmed = candidate.trim();
    if trimmed.is_empty() { None } else { Some(trimmed.to_string()) }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::cell::Cell;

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
        set_runtime_key("  abc123  ");
        let stored = RUNTIME_KEY.lock().unwrap().clone();
        assert_eq!(stored, Some("abc123".to_string()));
        set_runtime_key("");
        assert_eq!(RUNTIME_KEY.lock().unwrap().clone(), None);
    }

    #[test]
    fn read_key_file_trims_and_ignores_missing() {
        let dir = std::env::temp_dir().join(format!("aic_jev_key_test_{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join(KEY_FILE_NAME);
        std::fs::write(&path, "  secret-from-file \r\n").unwrap();
        assert_eq!(read_key_file(&path), Some("secret-from-file".to_string()));
        std::fs::write(&path, "\n").unwrap();
        assert_eq!(read_key_file(&path), None);
        std::fs::remove_dir_all(&dir).unwrap();
        assert_eq!(read_key_file(&path), None);
    }

    #[test]
    fn read_key_file_caches_repeat_reads_and_refreshes_on_change() {
        let dir = std::env::temp_dir().join(format!("aic_jev_key_cache_test_{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join(KEY_FILE_NAME);
        std::fs::write(&path, "first-key").unwrap();
        assert_eq!(read_key_file(&path), Some("first-key".to_string()));
        assert_eq!(read_key_file(&path), Some("first-key".to_string()));
        std::fs::write(&path, "second-longer-key").unwrap();
        assert_eq!(read_key_file(&path), Some("second-longer-key".to_string()));
        std::fs::remove_file(&path).unwrap();
        assert_eq!(read_key_file(&path), None);
        std::fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn read_key_file_refreshes_after_ttl_expiry() {
        let dir = std::env::temp_dir().join(format!("aic_jev_key_ttl_test_{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap();
        let path = dir.join(KEY_FILE_NAME);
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
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
