//! What the game sees when the network fails. Goes through the extension as
//! Arma would (`ask`, then the callback), but nothing leaves this machine: a
//! stand-in proxy on 127.0.0.1 takes the place of the internet and never lets
//! the request through. It needs no key; the one used here is made up.
//!
//! One test only: the proxy is read from the environment once per process.

use std::collections::BTreeMap;
use std::io::Read;
use std::io::Write;
use std::net::{TcpListener, TcpStream};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant};

use aic_jev::{CALLBACK_FUNCTION, CALLBACK_NAME, REPLY_QUEUED, jev, sqf};
use arma_rs::{Result as CallbackResult, Value};

const MADE_UP_KEY: &str = "made-up-key-0123456789";
/// `ask` runs on the game thread and must not wait for the network: far below the 10 s of one
/// request, with room for a busy build machine.
const AT_ONCE: Duration = Duration::from_secs(2);
/// 10 s, 1 s pause, 10 s, and some room.
const LONGEST_WAIT: Duration = Duration::from_secs(40);

/// Reads until the end of the request head, or until nothing more comes.
fn read_head(stream: &mut TcpStream) -> String {
    let _ = stream.set_read_timeout(Some(Duration::from_secs(2)));
    let mut head = Vec::new();
    let mut buffer = [0u8; 1024];
    while !head.windows(4).any(|part| part == b"\r\n\r\n") {
        match stream.read(&mut buffer) {
            Ok(count) if count > 0 => head.extend_from_slice(&buffer[..count]),
            _ => break,
        }
    }
    String::from_utf8_lossy(&head).into_owned()
}

/// Refuses every connection with 502, or (while `silent`) takes it and never answers.
fn spawn_proxy(silent: Arc<AtomicBool>, seen: Arc<Mutex<Vec<String>>>) -> String {
    let listener = TcpListener::bind("127.0.0.1:0").expect("a free local port");
    let address = listener.local_addr().expect("its address");
    std::thread::spawn(move || {
        let mut held = Vec::new();
        for connection in listener.incoming() {
            let Ok(mut stream) = connection else { continue };
            let head = read_head(&mut stream);
            seen.lock().expect("proxy log").push(head);
            if silent.load(Ordering::SeqCst) {
                held.push(stream);
            } else {
                let _ = stream.write_all(b"HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\n\r\n");
            }
        }
    });
    format!("http://{address}")
}

#[test]
fn a_dead_network_never_holds_up_the_game() {
    let silent = Arc::new(AtomicBool::new(false));
    let seen = Arc::new(Mutex::new(Vec::new()));
    let proxy = spawn_proxy(Arc::clone(&silent), Arc::clone(&seen));
    // SAFETY: the only test in this process; the proxy thread does not read the environment.
    unsafe {
        for name in ["all_proxy", "https_proxy", "http_proxy", "NO_PROXY", "no_proxy", "HTTP_PROXY"] {
            std::env::remove_var(name);
        }
        std::env::set_var("ALL_PROXY", &proxy);
        std::env::set_var("HTTPS_PROXY", &proxy);
    }

    let extension = aic_jev::init().testing();
    let body = jev::example_request("jev-latest").to_string();
    let (reply, _) = extension.call("setKey", Some(vec![sqf::escape_string(MADE_UP_KEY)]));
    assert_eq!(reply, "ok");

    let ask = |id: &str| {
        let started = Instant::now();
        let (reply, code) = extension.call(
            "ask",
            Some(vec![
                id.to_string(),
                sqf::escape_string("jev-latest"),
                sqf::escape_string(&body),
            ]),
        );
        let took = started.elapsed();
        assert_eq!((reply.as_str(), code), (REPLY_QUEUED, 0));
        assert!(took < AT_ONCE, "ask {id} held up the caller for {took:?}");
    };
    // id -> callback data of the next `count` callbacks
    let answers = |count: usize| {
        let mut all = BTreeMap::new();
        for _ in 0..count {
            let one = extension.callback_handler(
                |name, function, data| {
                    assert_eq!((name, function), (CALLBACK_NAME, CALLBACK_FUNCTION));
                    match data {
                        Some(Value::String(text)) => CallbackResult::Ok(text),
                        other => CallbackResult::Err(format!("unexpected callback data: {other:?}")),
                    }
                },
                LONGEST_WAIT,
            );
            let CallbackResult::Ok(data) = one else {
                panic!("no callback within {LONGEST_WAIT:?}: {one:?}");
            };
            let id = data.trim_start_matches('[').split(',').next().unwrap_or("").to_string();
            assert!(data.starts_with(&format!("[{id},false,\"")), "not a failure: {data}");
            assert!(!data.contains(MADE_UP_KEY), "the key is in the message: {data}");
            all.insert(id, data);
        }
        all
    };

    // two commanders ask at the same moment, the way out is closed: each gets its own failure
    ask("7");
    ask("8");
    let refused = answers(2);
    assert_eq!(refused.keys().map(String::as_str).collect::<Vec<_>>(), ["7", "8"]);

    // the network swallows everything: the caller goes on, the failure comes later by itself
    silent.store(true, Ordering::SeqCst);
    let started = Instant::now();
    ask("9");
    let swallowed = answers(1);
    let waited = started.elapsed();
    assert!(swallowed.contains_key("9"));
    assert!(waited >= Duration::from_secs(9), "gave up after {waited:?} already");

    // everything went to the stand-in, and it never saw the key: that only goes through the
    // encrypted connection
    let seen = seen.lock().expect("proxy log");
    assert!(seen.len() >= 3, "only {} connections reached the proxy", seen.len());
    for head in seen.iter() {
        assert!(!head.contains(MADE_UP_KEY), "the proxy saw the key");
    }

    let _ = extension.call("setKey", Some(vec![sqf::escape_string("")]));
}
