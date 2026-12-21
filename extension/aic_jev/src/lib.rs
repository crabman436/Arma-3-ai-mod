//! `aic_jev`: the AI Commander native extension that asks the Jev decision
//! model (TypeSafe AI, System One) over HTTPS on a worker thread and hands the
//! answer back to SQF through the `ExtensionCallback` mission event handler.
//!
//! Commands (`"aic_jev" callExtension [fn, args]`):
//! - `version` (no args)             → `"1.0.0"`
//! - `["status", []]`                → `"ok"` / `"nokey"`
//! - `["setKey", [key]]`             → `"ok"`
//! - `["ask", [id, model, bodyJson]]`→ `"queued"` / `"error:<msg>"`
//!
//! Callback: name `"aic_jev"`, function `"answer"`, data `[id, ok, payload]`
//! in SQF-array syntax (see `jev::callback_data`).

pub mod http;
pub mod jev;
pub mod key;
pub mod sqf;

use std::sync::atomic::{AtomicUsize, Ordering};

use arma_rs::{Context, Extension, arma};

use sqf::RequestId;

/// Reported by `version`; kept equal to the crate version.
pub const EXTENSION_VERSION: &str = env!("CARGO_PKG_VERSION");
/// `_name` in the `ExtensionCallback` event handler.
pub const CALLBACK_NAME: &str = "aic_jev";
/// `_function` in the `ExtensionCallback` event handler.
pub const CALLBACK_FUNCTION: &str = "answer";
/// Largest request body `ask` accepts (the API limit is 64k tokens, far below this).
pub const MAX_BODY_BYTES: usize = 200 * 1024;
/// Maximum number of concurrent HTTP worker threads `ask` will spawn.
pub const MAX_CONCURRENT_WORKERS: usize = 16;

/// Replies to `ask` that are not `"queued"`.
pub const ERROR_NO_KEY: &str = "error:nokey";
pub const ERROR_TOO_LARGE: &str = "error:toolarge";
pub const ERROR_BAD_JSON: &str = "error:badjson";
pub const ERROR_BUSY: &str = "error:busy";
pub const ERROR_THREAD: &str = "error:thread";
pub const REPLY_QUEUED: &str = "queued";

static ACTIVE_WORKERS: AtomicUsize = AtomicUsize::new(0);

struct WorkerGuard<'a>(&'a AtomicUsize);

impl Drop for WorkerGuard<'_> {
    fn drop(&mut self) {
        self.0.fetch_sub(1, Ordering::AcqRel);
    }
}

fn acquire_worker_slot(counter: &AtomicUsize, max: usize) -> Option<WorkerGuard<'_>> {
    let mut current = counter.load(Ordering::Acquire);
    loop {
        if current >= max {
            return None;
        }
        match counter.compare_exchange_weak(
            current,
            current + 1,
            Ordering::AcqRel,
            Ordering::Acquire,
        ) {
            Ok(_) => return Some(WorkerGuard(counter)),
            Err(observed) => current = observed,
        }
    }
}

#[arma]
pub fn init() -> Extension {
    Extension::build()
        .version(EXTENSION_VERSION.to_string())
        .allow_no_args()
        .command("version", version)
        .command("status", status)
        .command("setKey", set_key)
        .command("ask", ask)
        .finish()
}

fn version() -> &'static str {
    EXTENSION_VERSION
}

fn status() -> &'static str {
    if key::resolve_key().is_some() { "ok" } else { "nokey" }
}

fn set_key(api_key: String) -> &'static str {
    key::set_runtime_key(&api_key);
    "ok"
}

/// Maximum JSON nesting depth accepted on the main thread (matches `serde_json` default).
const MAX_JSON_DEPTH: usize = 128;

/// Zero-allocation strict RFC 8259 JSON object validator so malformed JSON like
/// `"{bad}"` fails synchronously with `error:badjson` without building a DOM on
/// the game thread.
fn is_valid_json_object(input: &str) -> bool {
    let mut validator = JsonValidator {
        bytes: input.as_bytes(),
        pos: 0,
    };
    validator.skip_ws();
    if !validator.parse_object(0) {
        return false;
    }
    validator.skip_ws();
    validator.pos == validator.bytes.len()
}

struct JsonValidator<'a> {
    bytes: &'a [u8],
    pos: usize,
}

impl JsonValidator<'_> {
    fn skip_ws(&mut self) {
        while matches!(
            self.bytes.get(self.pos),
            Some(b' ' | b'\t' | b'\n' | b'\r')
        ) {
            self.pos += 1;
        }
    }

    fn parse_value(&mut self, depth: usize) -> bool {
        match self.bytes.get(self.pos) {
            Some(b'{') => self.parse_object(depth),
            Some(b'[') => self.parse_array(depth),
            Some(b'"') => self.parse_string(),
            Some(b't') => self.consume_literal(b"true"),
            Some(b'f') => self.consume_literal(b"false"),
            Some(b'n') => self.consume_literal(b"null"),
            Some(b'-' | b'0'..=b'9') => self.parse_number(),
            _ => false,
        }
    }

    fn parse_object(&mut self, depth: usize) -> bool {
        if depth >= MAX_JSON_DEPTH || self.bytes.get(self.pos) != Some(&b'{') {
            return false;
        }
        self.pos += 1;
        self.skip_ws();
        if self.bytes.get(self.pos) == Some(&b'}') {
            self.pos += 1;
            return true;
        }
        loop {
            if !self.parse_string() {
                return false;
            }
            self.skip_ws();
            if self.bytes.get(self.pos) != Some(&b':') {
                return false;
            }
            self.pos += 1;
            self.skip_ws();
            if !self.parse_value(depth + 1) {
                return false;
            }
            self.skip_ws();
            match self.bytes.get(self.pos) {
                Some(&b',') => {
                    self.pos += 1;
                    self.skip_ws();
                }
                Some(&b'}') => {
                    self.pos += 1;
                    return true;
                }
                _ => return false,
            }
        }
    }

    fn parse_array(&mut self, depth: usize) -> bool {
        if depth >= MAX_JSON_DEPTH || self.bytes.get(self.pos) != Some(&b'[') {
            return false;
        }
        self.pos += 1;
        self.skip_ws();
        if self.bytes.get(self.pos) == Some(&b']') {
            self.pos += 1;
            return true;
        }
        loop {
            if !self.parse_value(depth + 1) {
                return false;
            }
            self.skip_ws();
            match self.bytes.get(self.pos) {
                Some(&b',') => {
                    self.pos += 1;
                    self.skip_ws();
                }
                Some(&b']') => {
                    self.pos += 1;
                    return true;
                }
                _ => return false,
            }
        }
    }

    fn parse_string(&mut self) -> bool {
        if self.bytes.get(self.pos) != Some(&b'"') {
            return false;
        }
        self.pos += 1;
        while let Some(&b) = self.bytes.get(self.pos) {
            match b {
                b'"' => {
                    self.pos += 1;
                    return true;
                }
                0x00..=0x1F => return false,
                b'\\' => {
                    self.pos += 1;
                    match self.bytes.get(self.pos) {
                        Some(b'"' | b'\\' | b'/' | b'b' | b'f' | b'n' | b'r' | b't') => {
                            self.pos += 1;
                        }
                        Some(b'u') => {
                            self.pos += 1;
                            let Some(code) = self.parse_hex4() else {
                                return false;
                            };
                            if (0xD800..=0xDBFF).contains(&code) {
                                if self.bytes.get(self.pos..self.pos + 2) != Some(b"\\u") {
                                    return false;
                                }
                                self.pos += 2;
                                let Some(low) = self.parse_hex4() else {
                                    return false;
                                };
                                if !(0xDC00..=0xDFFF).contains(&low) {
                                    return false;
                                }
                            } else if (0xDC00..=0xDFFF).contains(&code) {
                                return false;
                            }
                        }
                        _ => return false,
                    }
                }
                _ => self.pos += 1,
            }
        }
        false
    }

    fn parse_hex4(&mut self) -> Option<u16> {
        let slice = self.bytes.get(self.pos..self.pos + 4)?;
        let mut value = 0u16;
        for &b in slice {
            let digit = match b {
                b'0'..=b'9' => u16::from(b - b'0'),
                b'a'..=b'f' => u16::from(b - b'a' + 10),
                b'A'..=b'F' => u16::from(b - b'A' + 10),
                _ => return None,
            };
            value = (value << 4) | digit;
        }
        self.pos += 4;
        Some(value)
    }

    fn consume_literal(&mut self, expected: &[u8]) -> bool {
        if self.bytes.get(self.pos..self.pos + expected.len()) == Some(expected) {
            self.pos += expected.len();
            true
        } else {
            false
        }
    }

    fn parse_number(&mut self) -> bool {
        if self.bytes.get(self.pos) == Some(&b'-') {
            self.pos += 1;
        }
        match self.bytes.get(self.pos) {
            Some(&b'0') => self.pos += 1,
            Some(b'1'..=b'9') => {
                self.pos += 1;
                while matches!(self.bytes.get(self.pos), Some(b'0'..=b'9')) {
                    self.pos += 1;
                }
            }
            _ => return false,
        }
        if self.bytes.get(self.pos) == Some(&b'.') {
            self.pos += 1;
            if !matches!(self.bytes.get(self.pos), Some(b'0'..=b'9')) {
                return false;
            }
            while matches!(self.bytes.get(self.pos), Some(b'0'..=b'9')) {
                self.pos += 1;
            }
        }
        if matches!(self.bytes.get(self.pos), Some(b'e' | b'E')) {
            self.pos += 1;
            if matches!(self.bytes.get(self.pos), Some(b'+' | b'-')) {
                self.pos += 1;
            }
            if !matches!(self.bytes.get(self.pos), Some(b'0'..=b'9')) {
                return false;
            }
            while matches!(self.bytes.get(self.pos), Some(b'0'..=b'9')) {
                self.pos += 1;
            }
        }
        true
    }
}

/// Validates strict JSON object syntax without DOM allocation, then completes
/// the JSON body and posts it from a worker thread so the game thread never
/// blocks on JSON DOM parsing or the network. The answer arrives via the callback.
fn ask(context: Context, id: RequestId, model: String, body: String) -> String {
    if body.len() > MAX_BODY_BYTES {
        return ERROR_TOO_LARGE.to_string();
    }
    if !is_valid_json_object(&body) {
        return ERROR_BAD_JSON.to_string();
    }
    let Some(api_key) = key::resolve_key() else {
        return ERROR_NO_KEY.to_string();
    };
    let Some(guard) = acquire_worker_slot(&ACTIVE_WORKERS, MAX_CONCURRENT_WORKERS) else {
        return ERROR_BUSY.to_string();
    };
    let worker = std::thread::Builder::new()
        .name("aic_jev-ask".to_string())
        .spawn(move || {
            let _guard = guard;
            let outcome = jev::complete_body(&body, &model)
                .and_then(|request_body| http::post_with_retry(&api_key, &request_body));
            let data = jev::callback_data(&id, outcome);
            // The only way this fails is the extension being unloaded; nothing to report to.
            let _ = context.callback_data(CALLBACK_NAME, CALLBACK_FUNCTION, data);
        });
    match worker {
        Ok(_) => REPLY_QUEUED.to_string(),
        Err(_) => ERROR_THREAD.to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn quoted(text: &str) -> String {
        sqf::escape_string(text)
    }

    #[test]
    fn version_answers_without_arguments() {
        let extension = init().testing();
        let (output, code) = extension.call("version", None);
        assert_eq!(code, 0);
        assert_eq!(output, "1.0.0");
    }

    #[test]
    fn status_reports_ok_or_nokey() {
        let _lock = key::test_key_lock();
        let extension = init().testing();
        let (output, code) = extension.call("status", Some(vec![]));
        assert_eq!(code, 0);
        assert!(output == "ok" || output == "nokey", "unexpected status {output}");
    }

    #[test]
    fn set_key_acknowledges() {
        let _lock = key::test_key_lock();
        let extension = init().testing();
        let (output, code) = extension.call("setKey", Some(vec![quoted("")]));
        assert_eq!(code, 0);
        assert_eq!(output, "ok");
    }

    #[test]
    fn ask_rejects_oversized_bodies_before_anything_else() {
        let extension = init().testing();
        let huge = format!("{{\"state\":\"{}\"}}", "x".repeat(MAX_BODY_BYTES));
        let (output, code) = extension.call(
            "ask",
            Some(vec!["1".to_string(), quoted("jev-latest"), quoted(&huge)]),
        );
        assert_eq!(code, 0);
        assert_eq!(output, ERROR_TOO_LARGE);
    }

    #[test]
    fn ask_rejects_bodies_that_are_not_json_objects() {
        let extension = init().testing();
        for invalid in [
            "[1,2,3]",
            "   ",
            "{bad}",
            "{\"a\":1,}",
            "{\"a\":01}",
            "{\"a\":1}{\"b\":2}",
            "{\"a\":\"unterminated}",
            "{\"a\":\"\\uD800\"}",
            "{\"a\":\"\\uDC00\"}",
        ] {
            let (output, code) = extension.call(
                "ask",
                Some(vec![quoted("tag"), quoted("jev-latest"), quoted(invalid)]),
            );
            assert_eq!(code, 0, "unexpected code for {invalid}");
            assert_eq!(output, ERROR_BAD_JSON, "expected badjson for {invalid}");
        }
    }

    #[test]
    fn validator_accepts_valid_json_objects_and_rejects_depth_overflow() {
        assert!(is_valid_json_object("{}"));
        assert!(is_valid_json_object(
            "{\"state\":{\"n\":-1.5e+2,\"ok\":true,\"items\":[null,\"\\u0041\",\"\\uD83D\\uDE00\"]},\"questions\":{}}"
        ));
        let too_deep = format!(
            "{}1{}",
            "{\"a\":".repeat(MAX_JSON_DEPTH + 1),
            "}".repeat(MAX_JSON_DEPTH + 1)
        );
        assert!(!is_valid_json_object(&too_deep));
    }

    #[test]
    fn ask_requires_three_arguments() {
        let extension = init().testing();
        let (_, code) = extension.call("ask", Some(vec!["1".to_string()]));
        assert_ne!(code, 0);
    }

    #[test]
    fn worker_slot_bounds_concurrency_and_releases_on_drop() {
        let counter = AtomicUsize::new(0);
        let g1 = acquire_worker_slot(&counter, 2).expect("slot 1");
        let g2 = acquire_worker_slot(&counter, 2).expect("slot 2");
        assert!(acquire_worker_slot(&counter, 2).is_none());
        assert_eq!(counter.load(Ordering::Acquire), 2);
        drop(g1);
        assert_eq!(counter.load(Ordering::Acquire), 1);
        let g3 = acquire_worker_slot(&counter, 2).expect("slot 3 after drop");
        assert_eq!(counter.load(Ordering::Acquire), 2);
        drop(g2);
        drop(g3);
        assert_eq!(counter.load(Ordering::Acquire), 0);
    }

    #[test]
    fn json_validator_depth_surrogate_and_number_boundaries() {
        let exact_depth = format!(
            "{}1{}",
            "{\"a\":".repeat(MAX_JSON_DEPTH),
            "}".repeat(MAX_JSON_DEPTH)
        );
        assert!(is_valid_json_object(&exact_depth));
        let over_depth = format!(
            "{}1{}",
            "{\"a\":".repeat(MAX_JSON_DEPTH + 1),
            "}".repeat(MAX_JSON_DEPTH + 1)
        );
        assert!(!is_valid_json_object(&over_depth));

        for valid in [
            "{\"s\":\"\\uD83D\\uDE00\"}",
            "{\"n\":0,\"neg\":-0,\"frac\":0.25,\"exp\":1e-0,\"exp2\":2E+10}",
            "{\"esc\":\"\\\"\\\\\\/\\b\\f\\n\\r\\t\"}",
        ] {
            assert!(is_valid_json_object(valid), "expected valid JSON: {valid}");
        }
        for invalid in [
            "{\"s\":\"\\uD800x\"}",
            "{\"s\":\"\\uD800\\u0041\"}",
            "{\"s\":\"\\uDC00\\uD800\"}",
            "{\"s\":\"line\nbreak\"}",
            "{\"s\":\"tab\there\"}",
            "{\"n\":-}",
            "{\"n\":1.}",
            "{\"n\":1e}",
            "{\"n\":1e+}",
            "{\"n\":+1}",
        ] {
            assert!(!is_valid_json_object(invalid), "expected invalid JSON: {invalid}");
        }
    }

    struct RuntimeKeyReset;
    impl Drop for RuntimeKeyReset {
        fn drop(&mut self) {
            key::set_runtime_key("");
        }
    }

    #[test]
    fn ask_returns_nokey_when_no_key_configured() {
        let _lock = key::test_key_lock();
        let _reset = RuntimeKeyReset;
        key::set_runtime_key("");
        if key::resolve_key().is_some() {
            return;
        }
        let extension = init().testing();
        let (output, code) = extension.call(
            "ask",
            Some(vec![quoted("1"), quoted("jev-latest"), quoted("{}")]),
        );
        assert_eq!(code, 0);
        assert_eq!(output, ERROR_NO_KEY);
    }

    #[test]
    fn ask_returns_busy_when_worker_slots_exhausted() {
        let _lock = key::test_key_lock();
        let _reset = RuntimeKeyReset;
        key::set_runtime_key("test-busy-key");
        let mut guards = Vec::with_capacity(MAX_CONCURRENT_WORKERS);
        for _ in 0..MAX_CONCURRENT_WORKERS {
            let guard = acquire_worker_slot(&ACTIVE_WORKERS, MAX_CONCURRENT_WORKERS)
                .expect("acquire worker slot");
            guards.push(guard);
        }
        let extension = init().testing();
        let (output, code) = extension.call(
            "ask",
            Some(vec![quoted("1"), quoted("jev-latest"), quoted("{}")]),
        );
        assert_eq!(code, 0);
        assert_eq!(output, ERROR_BUSY);
        drop(guards);
    }
}
