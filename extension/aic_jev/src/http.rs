//! The HTTPS request to the Jev API: one attempt with a hard timeout, and a
//! single retry after a short pause when the failure looks transient
//! (429, 5xx or a transport error).

use std::sync::OnceLock;
use std::time::Duration;

use ureq::Agent;

use crate::jev::API_URL;

/// Whole-request timeout (connect + send + receive).
/// We use `timeout_global` alone rather than `timeout_resolve`, which spawns
/// a helper thread on most platforms in `ureq`.
pub const REQUEST_TIMEOUT: Duration = Duration::from_secs(10);
/// Pause before the single retry.
pub const RETRY_DELAY: Duration = Duration::from_secs(1);
/// Maximum pause honoured from a `Retry-After` header on HTTP 429 or 503.
pub const MAX_RETRY_AFTER: Duration = Duration::from_secs(10);
/// How many times a failed request is retried.
/// Worst-case worker block time is `REQUEST_TIMEOUT (10s) + MAX_RETRY_AFTER (10s)
/// + REQUEST_TIMEOUT (10s) = 30s` with `MAX_CONCURRENT_WORKERS = 16` (`lib.rs`).
pub const RETRY_COUNT: usize = 1;
/// Error bodies are cut to this many characters in the callback message.
pub const MAX_ERROR_DETAIL_CHARS: usize = 300;
/// Largest HTTP response body accepted from the API (512 KiB vs ureq's 10 MiB default).
pub const MAX_RESPONSE_BYTES: u64 = 512 * 1024;

const HTTP_TOO_MANY_REQUESTS: u16 = 429;
const HTTP_FIRST_SERVER_ERROR: u16 = 500;
const HTTP_SERVICE_UNAVAILABLE: u16 = 503;

/// Why a request failed, and whether trying again might help.
#[derive(Debug)]
pub struct RequestFailure {
    pub message: String,
    pub retryable: bool,
    pub retry_after: Option<Duration>,
}

/// Posts `body` to the API with `api_key`, retrying once on transient failures.
/// Returns the response body on HTTP 2xx, otherwise the error message for the callback.
pub fn post_with_retry(api_key: &str, body: &str) -> Result<String, String> {
    post_with_retry_url(API_URL, api_key, body)
}

/// Posts `body` to `url` with `api_key`, retrying once on transient failures.
pub fn post_with_retry_url(url: &str, api_key: &str, body: &str) -> Result<String, String> {
    post_with_retry_with_agent(agent(), url, api_key, body)
}

fn post_with_retry_with_agent(
    agent: &Agent,
    url: &str,
    api_key: &str,
    body: &str,
) -> Result<String, String> {
    let mut attempts_left = RETRY_COUNT + 1;
    loop {
        attempts_left -= 1;
        match post_once_with_agent(agent, url, api_key, body) {
            Ok(response) => return Ok(response),
            Err(failure) if failure.retryable && attempts_left > 0 => {
                std::thread::sleep(failure.retry_after.unwrap_or(RETRY_DELAY));
            }
            Err(failure) => return Err(failure.message),
        }
    }
}

/// A single POST. The key only ever goes into the Authorization header.
pub fn post_once(url: &str, api_key: &str, body: &str) -> Result<String, RequestFailure> {
    post_once_with_agent(agent(), url, api_key, body)
}

fn post_once_with_agent(
    agent: &Agent,
    url: &str,
    api_key: &str,
    body: &str,
) -> Result<String, RequestFailure> {
    let response = agent
        .post(url)
        .header("Authorization", &format!("Bearer {api_key}"))
        .header("Content-Type", "application/json")
        .header("Accept", "application/json")
        .send(body);
    let mut response = match response {
        Ok(response) => response,
        Err(error) => {
            return Err(RequestFailure {
                message: format!("transport: {error}"),
                retryable: is_retryable_send_error(&error),
                retry_after: None,
            });
        }
    };
    let status = response.status().as_u16();
    let retry_after = if status == HTTP_TOO_MANY_REQUESTS || status == HTTP_SERVICE_UNAVAILABLE {
        parse_retry_after(
            response
                .headers()
                .get("retry-after")
                .and_then(|value| value.to_str().ok()),
        )
    } else {
        None
    };
    let text = match response
        .body_mut()
        .with_config()
        .limit(MAX_RESPONSE_BYTES)
        .read_to_string()
    {
        Ok(text) => text,
        Err(error) => {
            return Err(RequestFailure {
                message: format!("HTTP {status}: unreadable body: {error}"),
                retryable: is_retryable_read_error(status, &error),
                retry_after,
            });
        }
    };
    if response.status().is_success() {
        return Ok(text);
    }
    Err(RequestFailure {
        message: format!("HTTP {status}: {}", error_detail(&text)),
        retryable: is_transient_status(status),
        retry_after,
    })
}

/// Invalid requests/headers and policy rejections (e.g. non-HTTPS) never retry.
fn is_retryable_send_error(error: &ureq::Error) -> bool {
    !matches!(
        error,
        ureq::Error::Http(_)
            | ureq::Error::BadUri(_)
            | ureq::Error::RequireHttpsOnly(_)
            | ureq::Error::InvalidProxyUrl
    )
}

/// Oversized response bodies are never retried. For 2xx responses, only
/// transient transport I/O errors or timeouts retry; invalid data (e.g. bad
/// UTF-8) does not. Other errors follow the HTTP status class.
fn is_retryable_read_error(status: u16, error: &ureq::Error) -> bool {
    if matches!(error, ureq::Error::BodyExceedsLimit(_)) {
        return false;
    }
    if is_transient_status(status) {
        return true;
    }
    (200..=299).contains(&status)
        && match error {
            ureq::Error::Timeout(_) => true,
            ureq::Error::Io(io_err) => matches!(
                io_err.kind(),
                std::io::ErrorKind::UnexpectedEof
                    | std::io::ErrorKind::ConnectionReset
                    | std::io::ErrorKind::ConnectionAborted
                    | std::io::ErrorKind::TimedOut
                    | std::io::ErrorKind::BrokenPipe
                    | std::io::ErrorKind::Interrupted
            ),
            _ => false,
        }
}

/// Parses a numeric RFC 9110 §10.2.3 `Retry-After` `delay-seconds` value,
/// capped at `MAX_RETRY_AFTER`. `HTTP-date` values are intentionally not parsed
/// and return `None` (falling back to `RETRY_DELAY`).
pub fn parse_retry_after(header_value: Option<&str>) -> Option<Duration> {
    let seconds: f64 = header_value?.trim().parse().ok()?;
    if !seconds.is_finite() || seconds < 0.0 {
        return None;
    }
    let capped = seconds.min(MAX_RETRY_AFTER.as_secs_f64());
    Some(Duration::from_secs_f64(capped))
}

/// 429 and every 5xx are worth one more try; 4xx are not.
pub fn is_transient_status(status: u16) -> bool {
    status == HTTP_TOO_MANY_REQUESTS || status >= HTTP_FIRST_SERVER_ERROR
}

/// Pulls `detail` out of an API error body (`{"detail": ...}`), or falls back
/// to the raw body, truncated to keep the callback small.
pub fn error_detail(body: &str) -> String {
    let detail = serde_json::from_str::<serde_json::Value>(body)
        .ok()
        .and_then(|parsed| parsed.get("detail").cloned())
        .map(|detail| match detail {
            serde_json::Value::String(text) => text,
            other => other.to_string(),
        })
        .unwrap_or_else(|| body.trim().to_string());
    truncate_chars(&detail, MAX_ERROR_DETAIL_CHARS)
}

fn truncate_chars(text: &str, max_chars: usize) -> String {
    if text.chars().count() <= max_chars {
        return text.to_string();
    }
    let mut truncated: String = text.chars().take(max_chars).collect();
    truncated.push_str("...");
    truncated
}

/// Shared HTTPS agent.
///
/// Verified against `ureq 3.5.1` (`Config::default()` in `config.rs`):
/// - `max_idle_age` defaults to 15 s while `jevInterval` defaults to `0`,
///   falling back to `loopInterval` (30 s), so keep-alive connections usually
///   expire between cycles and each ask performs a fresh TCP+TLS handshake
///   (fine at low QPS).
/// - `Agent::config_builder()` inherits `proxy: Proxy::try_from_env()`, reading
///   exact uppercase or lowercase `ALL_PROXY`/`all_proxy`,
///   `HTTPS_PROXY`/`https_proxy`, `HTTP_PROXY`/`http_proxy`, and
///   `NO_PROXY`/`no_proxy` (not mixed case); the Windows registry
///   `win-system-proxy` feature is not enabled in `Cargo.toml`.
fn agent() -> &'static Agent {
    static AGENT: OnceLock<Agent> = OnceLock::new();
    AGENT.get_or_init(|| {
        let config = Agent::config_builder()
            .timeout_global(Some(REQUEST_TIMEOUT))
            .http_status_as_error(false)
            .https_only(true)
            .max_redirects(0)
            .user_agent(concat!("aic_jev/", env!("CARGO_PKG_VERSION")))
            .build();
        Agent::new_with_config(config)
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::io::{Read, Write};
    use std::net::TcpListener;
    use std::sync::Arc;
    use std::sync::atomic::{AtomicUsize, Ordering};
    use std::time::Instant;

    fn test_http_agent() -> Agent {
        let config = Agent::config_builder()
            .timeout_global(Some(Duration::from_secs(5)))
            .http_status_as_error(false)
            .https_only(false)
            .max_redirects(0)
            .user_agent("aic_jev/test")
            .build();
        Agent::new_with_config(config)
    }

    fn read_http_request(stream: &mut std::net::TcpStream) {
        let _ = stream.set_read_timeout(Some(Duration::from_secs(2)));
        let mut buf = [0u8; 4096];
        let mut total = Vec::new();
        while let Ok(n) = stream.read(&mut buf) {
            if n == 0 {
                break;
            }
            total.extend_from_slice(&buf[..n]);
            if let Some(pos) = total.windows(4).position(|w| w == b"\r\n\r\n") {
                let header_end = pos + 4;
                let headers = String::from_utf8_lossy(&total[..header_end]).to_ascii_lowercase();
                let content_len = headers
                    .lines()
                    .find_map(|line| line.strip_prefix("content-length:"))
                    .and_then(|v| v.trim().parse::<usize>().ok())
                    .unwrap_or(0);
                if total.len() >= header_end + content_len {
                    break;
                }
            }
        }
    }

    fn spawn_mock_server(
        responses: Vec<Vec<u8>>,
    ) -> (String, Arc<AtomicUsize>, std::thread::JoinHandle<()>) {
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind loopback");
        let addr = listener.local_addr().expect("local addr");
        let count = Arc::new(AtomicUsize::new(0));
        let count_thread = Arc::clone(&count);
        let handle = std::thread::spawn(move || {
            for response in responses {
                let (mut stream, _) = match listener.accept() {
                    Ok(conn) => conn,
                    Err(_) => break,
                };
                read_http_request(&mut stream);
                count_thread.fetch_add(1, Ordering::SeqCst);
                let _ = stream.write_all(&response);
                let _ = stream.flush();
            }
        });
        (format!("http://{addr}/v1/systemone"), count, handle)
    }

    fn http_response(status: &str, headers: &[(&str, &str)], body: &[u8]) -> Vec<u8> {
        let mut out = format!("HTTP/1.1 {status}\r\nConnection: close\r\n").into_bytes();
        for (name, value) in headers {
            out.extend_from_slice(format!("{name}: {value}\r\n").as_bytes());
        }
        out.extend_from_slice(format!("Content-Length: {}\r\n\r\n", body.len()).as_bytes());
        out.extend_from_slice(body);
        out
    }

    #[test]
    fn transient_statuses() {
        assert!(is_transient_status(429));
        assert!(is_transient_status(500));
        assert!(is_transient_status(503));
        assert!(!is_transient_status(400));
        assert!(!is_transient_status(401));
        assert!(!is_transient_status(404));
    }

    #[test]
    fn body_read_error_retryability() {
        let too_large = ureq::Error::BodyExceedsLimit(MAX_RESPONSE_BYTES);
        assert!(!is_retryable_read_error(200, &too_large));
        assert!(!is_retryable_read_error(429, &too_large));
        assert!(!is_retryable_read_error(500, &too_large));
        assert!(!is_retryable_read_error(503, &too_large));

        let invalid_utf8 = ureq::Error::Io(std::io::Error::new(
            std::io::ErrorKind::InvalidData,
            "invalid utf-8",
        ));
        assert!(!is_retryable_read_error(200, &invalid_utf8));
        assert!(!is_retryable_read_error(400, &invalid_utf8));
        assert!(!is_retryable_read_error(404, &invalid_utf8));
        assert!(is_retryable_read_error(429, &invalid_utf8));
        assert!(is_retryable_read_error(500, &invalid_utf8));
        assert!(is_retryable_read_error(503, &invalid_utf8));

        for kind in [
            std::io::ErrorKind::UnexpectedEof,
            std::io::ErrorKind::ConnectionReset,
            std::io::ErrorKind::ConnectionAborted,
            std::io::ErrorKind::TimedOut,
            std::io::ErrorKind::BrokenPipe,
            std::io::ErrorKind::Interrupted,
        ] {
            let err = ureq::Error::Io(std::io::Error::new(kind, "transient drop"));
            assert!(is_retryable_read_error(200, &err), "200 should retry on {kind:?}");
            assert!(!is_retryable_read_error(401, &err), "401 must not retry on {kind:?}");
        }
    }

    #[test]
    fn production_agent_refuses_plaintext_http() {
        let (url, count, _handle) =
            spawn_mock_server(vec![http_response("200 OK", &[], br#"{"answers":{}}"#)]);
        let err = post_with_retry_url(&url, "test-key", "{}").unwrap_err();
        assert!(err.starts_with("transport:"), "unexpected error: {err}");
        assert!(
            err.to_ascii_lowercase().contains("https"),
            "expected https-only rejection, got: {err}"
        );
        assert_eq!(count.load(Ordering::SeqCst), 0);
    }

    #[test]
    fn mock_http_200_ok() {
        let (url, count, handle) =
            spawn_mock_server(vec![http_response("200 OK", &[], br#"{"answers":{}}"#)]);
        let body = post_with_retry_with_agent(&test_http_agent(), &url, "test-key", "{}").unwrap();
        handle.join().unwrap();
        assert_eq!(body, r#"{"answers":{}}"#);
        assert_eq!(count.load(Ordering::SeqCst), 1);
    }

    #[test]
    fn mock_http_200_oversized_body_does_not_retry() {
        let big = vec![b'a'; (MAX_RESPONSE_BYTES as usize) + 1024];
        let (url, count, handle) = spawn_mock_server(vec![http_response("200 OK", &[], &big)]);
        let err = post_with_retry_with_agent(&test_http_agent(), &url, "test-key", "{}").unwrap_err();
        handle.join().unwrap();
        assert!(err.starts_with("HTTP 200: unreadable body:"), "unexpected: {err}");
        assert_eq!(count.load(Ordering::SeqCst), 1);
    }

    #[test]
    fn mock_http_429_retries_once_with_retry_after() {
        let (url, count, handle) = spawn_mock_server(vec![
            http_response(
                "429 Too Many Requests",
                &[("Retry-After", "0")],
                br#"{"detail":"slow down"}"#,
            ),
            http_response("200 OK", &[], br#"{"answers":{}}"#),
        ]);
        let start = Instant::now();
        let body = post_with_retry_with_agent(&test_http_agent(), &url, "test-key", "{}").unwrap();
        let elapsed = start.elapsed();
        handle.join().unwrap();
        assert_eq!(body, r#"{"answers":{}}"#);
        assert_eq!(count.load(Ordering::SeqCst), 2);
        // 900 ms leaves headroom for slow CI runners while still catching the 1 s default delay
        assert!(
            elapsed < Duration::from_millis(900),
            "expected Retry-After: 0 to bypass 1 s default delay, took {elapsed:?}"
        );
    }

    #[test]
    fn mock_http_503_retries_once() {
        let (url, count, handle) = spawn_mock_server(vec![
            http_response("503 Service Unavailable", &[], br#"{"detail":"down"}"#),
            http_response("200 OK", &[], br#"{"answers":{}}"#),
        ]);
        let body = post_with_retry_with_agent(&test_http_agent(), &url, "test-key", "{}").unwrap();
        handle.join().unwrap();
        assert_eq!(body, r#"{"answers":{}}"#);
        assert_eq!(count.load(Ordering::SeqCst), 2);
    }

    #[test]
    fn mock_http_401_does_not_retry() {
        let (url, count, handle) = spawn_mock_server(vec![http_response(
            "401 Unauthorized",
            &[],
            br#"{"detail":"bad key"}"#,
        )]);
        let err = post_with_retry_with_agent(&test_http_agent(), &url, "bad-key", "{}").unwrap_err();
        handle.join().unwrap();
        assert_eq!(err, "HTTP 401: bad key");
        assert_eq!(count.load(Ordering::SeqCst), 1);
    }

    #[test]
    fn mock_http_302_redirect_is_refused_without_retry() {
        let (target_url, target_count, _target_handle) =
            spawn_mock_server(vec![http_response("200 OK", &[], br#"{"answers":{}}"#)]);
        let (url, count, handle) = spawn_mock_server(vec![http_response(
            "302 Found",
            &[("Location", &target_url)],
            b"redirecting",
        )]);
        let err = post_with_retry_with_agent(&test_http_agent(), &url, "test-key", "{}").unwrap_err();
        handle.join().unwrap();
        assert_eq!(err, "HTTP 302: redirecting");
        assert_eq!(count.load(Ordering::SeqCst), 1);
        assert_eq!(target_count.load(Ordering::SeqCst), 0);
    }

    #[test]
    fn parse_retry_after_clamps_and_rejects_invalid() {
        assert_eq!(parse_retry_after(None), None);
        assert_eq!(parse_retry_after(Some(" 3 ")), Some(Duration::from_secs(3)));
        assert_eq!(
            parse_retry_after(Some("1.5")),
            Some(Duration::from_secs_f64(1.5))
        );
        assert_eq!(parse_retry_after(Some("0")), Some(Duration::ZERO));
        assert_eq!(parse_retry_after(Some("999")), Some(MAX_RETRY_AFTER));
        assert_eq!(parse_retry_after(Some("1e30")), Some(MAX_RETRY_AFTER));
        assert_eq!(parse_retry_after(Some("1e300")), Some(MAX_RETRY_AFTER));
        assert_eq!(parse_retry_after(Some("-1")), None);
        assert_eq!(parse_retry_after(Some("inf")), None);
        assert_eq!(parse_retry_after(Some("NaN")), None);
        assert_eq!(parse_retry_after(Some("Wed, 21 Oct 2015 07:28:00 GMT")), None);
    }

    #[test]
    fn error_detail_prefers_the_detail_field() {
        assert_eq!(error_detail(r#"{"detail":"Invalid API key"}"#), "Invalid API key");
        assert_eq!(error_detail(r#"{"detail":{"loc":["body"],"msg":"bad"}}"#), r#"{"loc":["body"],"msg":"bad"}"#);
        assert_eq!(error_detail("  <html>502</html> "), "<html>502</html>");
        let long = "x".repeat(MAX_ERROR_DETAIL_CHARS + 50);
        let detail = error_detail(&long);
        assert_eq!(detail.chars().count(), MAX_ERROR_DETAIL_CHARS + 3);
        assert!(detail.ends_with("..."));
    }

    #[test]
    fn mock_http_503_honors_retry_after() {
        let (url, count, handle) = spawn_mock_server(vec![
            http_response(
                "503 Service Unavailable",
                &[("Retry-After", "0")],
                br#"{"detail":"restarting"}"#,
            ),
            http_response("200 OK", &[], br#"{"answers":{}}"#),
        ]);
        let start = Instant::now();
        let body = post_with_retry_with_agent(&test_http_agent(), &url, "test-key", "{}").unwrap();
        let elapsed = start.elapsed();
        handle.join().unwrap();
        assert_eq!(body, r#"{"answers":{}}"#);
        assert_eq!(count.load(Ordering::SeqCst), 2);
        assert!(
            elapsed < Duration::from_millis(900),
            "expected Retry-After: 0 on 503 to bypass 1 s default delay, took {elapsed:?}"
        );
    }

    #[test]
    fn mock_http_200_mid_body_eof_retries() {
        let truncated = b"HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: 100\r\n\r\n{\"ans".to_vec();
        let (url, count, handle) = spawn_mock_server(vec![
            truncated,
            http_response("200 OK", &[], br#"{"answers":{}}"#),
        ]);
        let body = post_with_retry_with_agent(&test_http_agent(), &url, "test-key", "{}").unwrap();
        handle.join().unwrap();
        assert_eq!(body, r#"{"answers":{}}"#);
        assert_eq!(count.load(Ordering::SeqCst), 2);
    }

    #[test]
    fn mock_http_401_unreadable_body_does_not_retry() {
        let truncated_401 = b"HTTP/1.1 401 Unauthorized\r\nConnection: close\r\nContent-Length: 50\r\n\r\n{\"de".to_vec();
        let (url, count, handle) = spawn_mock_server(vec![truncated_401]);
        let err = post_with_retry_with_agent(&test_http_agent(), &url, "bad-key", "{}").unwrap_err();
        handle.join().unwrap();
        assert!(err.starts_with("HTTP 401: unreadable body:"), "unexpected: {err}");
        assert_eq!(count.load(Ordering::SeqCst), 1);
    }

    #[test]
    fn mock_http_sends_authorization_header_and_redacts_key_in_errors() {
        let secret = "super-secret-api-key-xyz";
        let listener = TcpListener::bind("127.0.0.1:0").expect("bind loopback");
        let addr = listener.local_addr().expect("local addr");
        let handle = std::thread::spawn(move || {
            let (mut stream, _) = listener.accept().expect("accept");
            let _ = stream.set_read_timeout(Some(Duration::from_secs(2)));
            let mut buf = [0u8; 4096];
            let n = stream.read(&mut buf).expect("read request");
            let req = String::from_utf8_lossy(&buf[..n]).to_string();
            let resp = http_response(
                "401 Unauthorized",
                &[],
                br#"{"detail":"invalid credentials"}"#,
            );
            let _ = stream.write_all(&resp);
            let _ = stream.flush();
            req
        });
        let url = format!("http://{addr}/v1/systemone");
        let err = post_with_retry_with_agent(&test_http_agent(), &url, secret, "{}").unwrap_err();
        let req = handle.join().unwrap();
        assert!(
            req.lines()
                .any(|line| line.eq_ignore_ascii_case(&format!("Authorization: Bearer {secret}"))),
            "missing Bearer Authorization header in request:\n{req}"
        );
        assert!(
            !err.contains(secret),
            "API key must not appear in error message: {err}"
        );
        assert_eq!(err, "HTTP 401: invalid credentials");
    }
}
