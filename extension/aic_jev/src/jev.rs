//! Jev (TypeSafe System One) specifics: completing the request body and
//! turning the API's JSON answer into the SQF callback payload.
//!
//! Response envelope (verified 2026-11-03):
//! `{"model": "...", "answers": {<qid>: <answer>}, "usage": {...}}` where an
//! answer is one of
//! - `{"type":"noul","noul":p}`
//! - `{"type":"choice","choice":"<key>","confidence":c,"probabilities":{key:p}}`
//! - `{"type":"score","score":s,"confidence":c,"legend":{...},"probabilities":{"0":p,...}}`

use serde_json::{Map, Value};

use crate::sqf::{RequestId, escape_string, format_array, format_bool, format_number, single_line};

/// The System One endpoint.
pub const API_URL: &str = "https://api.typesafe.ai/v1/systemone";

/// Parses `body` as a JSON object and fills in `"model"` from `model` when the
/// body has none. Avoids re-serialising `body` when `"model"` is already set.
pub fn complete_body(body: &str, model: &str) -> Result<String, String> {
    let mut parsed: Value =
        serde_json::from_str(body).map_err(|error| format!("body is not valid JSON: {error}"))?;
    let object = parsed
        .as_object_mut()
        .ok_or_else(|| "body must be a JSON object".to_string())?;
    let has_model = object.get("model").is_some_and(|value| match value {
        Value::Null => false,
        Value::String(text) => !text.trim().is_empty(),
        _ => true,
    });
    if has_model || model.trim().is_empty() {
        return Ok(body.to_string());
    }
    object.insert("model".to_string(), Value::String(model.trim().to_string()));
    serde_json::to_string(&parsed).map_err(|error| error.to_string())
}

/// Builds the complete callback data `[id, ok, payload]` from the HTTP outcome:
/// `Ok(response body)` or `Err(error message)`.
pub fn callback_data(id: &RequestId, outcome: Result<String, String>) -> String {
    let (ok, payload) = match outcome.and_then(|body| payload_from_response(&body)) {
        Ok(payload) => (true, payload),
        Err(message) => (false, escape_string(&single_line(&message))),
    };
    format_array(&[id.to_sqf(), format_bool(ok).to_string(), payload])
}

/// Converts a successful response body into the SQF payload array
/// `[[qid, type, value, confidence, probsArray], ...]`.
pub fn payload_from_response(body: &str) -> Result<String, String> {
    let parsed: Value = serde_json::from_str(body)
        .map_err(|error| format!("malformed response: {error}"))?;
    let answers = parsed
        .get("answers")
        .and_then(Value::as_object)
        .ok_or_else(|| "malformed response: no \"answers\" object".to_string())?;
    let entries: Vec<String> = answers
        .iter()
        .filter_map(|(qid, answer)| answer_entry(qid, answer))
        .collect();
    Ok(format_array(&entries))
}

/// One `[qid, type, value, confidence, probsArray]` entry, or `None` when a
/// `"noul"` probability, `"choice"` string, or `"score"` number is missing,
/// wrong-typed, or non-finite.
fn answer_entry(qid: &str, answer: &Value) -> Option<String> {
    let object = answer.as_object()?;
    let kind = object
        .get("type")
        .and_then(Value::as_str)
        .filter(|text| !text.is_empty())?;
    let (value, confidence, probabilities) = match kind {
        "noul" => {
            let raw = object
                .get("noul")
                .and_then(Value::as_f64)
                .filter(|probability| probability.is_finite())?;
            let probability = raw.clamp(0.0, 1.0);
            (
                format_number(probability),
                noul_confidence(probability),
                vec![
                    ("true".to_string(), probability),
                    ("false".to_string(), (1.0 - probability).clamp(0.0, 1.0)),
                ],
            )
        }
        "choice" => {
            let choice = object.get("choice").and_then(Value::as_str)?;
            (
                escape_string(choice),
                number_or_zero(object.get("confidence")).clamp(0.0, 1.0),
                probabilities_of(object.get("probabilities")),
            )
        }
        "score" => {
            let score = object
                .get("score")
                .and_then(Value::as_f64)
                .filter(|number| number.is_finite() && number.abs() <= f32::MAX as f64)?;
            (
                format_number(score),
                number_or_zero(object.get("confidence")).clamp(0.0, 1.0),
                probabilities_of(object.get("probabilities")),
            )
        }
        _ => (escape_string(""), 0.0, Vec::new()),
    };
    let probabilities_array = format_array(
        &probabilities
            .iter()
            .map(|(key, probability)| {
                format_array(&[escape_string(key), format_number(*probability)])
            })
            .collect::<Vec<_>>(),
    );
    Some(format_array(&[
        escape_string(qid),
        escape_string(kind),
        value,
        format_number(confidence),
        probabilities_array,
    ]))
}

/// A noul answer is a probability `p`; `|2p - 1|` is 0 at "coin flip" and 1 at certainty.
pub fn noul_confidence(probability: f64) -> f64 {
    if !probability.is_finite() {
        return 0.0;
    }
    (2.0 * probability.clamp(0.0, 1.0) - 1.0).abs()
}

fn number_or_zero(value: Option<&Value>) -> f64 {
    value
        .and_then(Value::as_f64)
        .filter(|number| number.is_finite())
        .unwrap_or(0.0)
}

/// Flattens a `{key: p}` object into ordered pairs. Finite numeric keys (score
/// levels) are ordered numerically ascending, other keys alphabetically.
fn probabilities_of(value: Option<&Value>) -> Vec<(String, f64)> {
    let Some(object) = value.and_then(Value::as_object) else {
        return Vec::new();
    };
    let mut keyed: Vec<(Option<f64>, &str, f64)> = object
        .iter()
        .map(|(key, probability)| {
            let clamped = probability
                .as_f64()
                .filter(|number| number.is_finite())
                .unwrap_or(0.0)
                .clamp(0.0, 1.0);
            let num_rank = key.parse::<f64>().ok().filter(|number| number.is_finite());
            (num_rank, key.as_str(), clamped)
        })
        .collect();
    keyed.sort_unstable_by(|a, b| match (a.0, b.0) {
        (Some(x), Some(y)) => x.total_cmp(&y).then_with(|| a.1.cmp(b.1)),
        (Some(_), None) => std::cmp::Ordering::Less,
        (None, Some(_)) => std::cmp::Ordering::Greater,
        (None, None) => a.1.cmp(b.1),
    });
    keyed
        .into_iter()
        .map(|(_, key, clamped)| (key.to_string(), clamped))
        .collect()
}

/// Used by tests and the integration test to build a minimal request.
pub fn example_request(model: &str) -> Value {
    let mut questions = Map::new();
    questions.insert(
        "attack_now".to_string(),
        serde_json::json!({"type": "noul", "instructions": "Should the attack be launched now?"}),
    );
    serde_json::json!({
        "model": model,
        "state": "Own power 12, enemy power 4, daylight, intel 30 s old, reserve at base.",
        "questions": questions,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    /// The quickstart example from docs.typesafe.ai, plus the contract's per-type shapes.
    const SAMPLE_RESPONSE: &str = r#"{
        "model": "jev-1.13.0",
        "answers": {
            "department": {
                "type": "choice",
                "choice": "technical",
                "confidence": 1.0,
                "probabilities": {"technical": 1.0, "billing": 0.0, "sales": 0.0}
            },
            "frustration": {
                "type": "score",
                "score": 0.67,
                "confidence": 0.5,
                "legend": {"0": "Calm, just stating facts", "1": "Frustrated but civil", "2": "Very angry, strong language"},
                "probabilities": {"0": 0.33, "1": 0.67, "2": 0.0}
            },
            "is_urgent": {"type": "noul", "noul": 0.99}
        },
        "usage": {"input_tokens": 428, "output_tokens": 73}
    }"#;

    #[test]
    fn parses_the_documented_response_into_sqf_payload() {
        let payload = payload_from_response(SAMPLE_RESPONSE).unwrap();
        assert_eq!(
            payload,
            concat!(
                "[",
                "[\"department\",\"choice\",\"technical\",1,[[\"billing\",0],[\"sales\",0],[\"technical\",1]]],",
                "[\"frustration\",\"score\",0.67,0.5,[[\"0\",0.33],[\"1\",0.67],[\"2\",0]]],",
                "[\"is_urgent\",\"noul\",0.99,0.98,[[\"true\",0.99],[\"false\",0.01]]]",
                "]"
            )
        );
    }

    #[test]
    fn noul_confidence_is_distance_from_coin_flip() {
        assert_eq!(noul_confidence(0.5), 0.0);
        assert_eq!(noul_confidence(1.0), 1.0);
        assert_eq!(noul_confidence(0.0), 1.0);
        assert!((noul_confidence(0.75) - 0.5).abs() < 1e-9);
    }

    #[test]
    fn null_confidence_becomes_zero_and_unknown_types_are_kept() {
        let body = r#"{"answers":{
            "posture":{"type":"choice","choice":"offensive","confidence":null,"probabilities":{"offensive":0.6,"balanced":0.3,"defensive":0.1}},
            "risk":{"type":"score","score":2.25,"confidence":null,"probabilities":{"0":0.0,"1":0.1,"2":0.55,"3":0.35,"10":0.0}},
            "mystery":{"type":"future","whatever":1}
        }}"#;
        let payload = payload_from_response(body).unwrap();
        assert_eq!(
            payload,
            concat!(
                "[",
                "[\"mystery\",\"future\",\"\",0,[]],",
                "[\"posture\",\"choice\",\"offensive\",0,[[\"balanced\",0.3],[\"defensive\",0.1],[\"offensive\",0.6]]],",
                "[\"risk\",\"score\",2.25,0,[[\"0\",0],[\"1\",0.1],[\"2\",0.55],[\"3\",0.35],[\"10\",0]]]",
                "]"
            )
        );
    }

    #[test]
    fn quotes_in_keys_are_escaped() {
        let body = r#"{"answers":{"q \"1\"":{"type":"choice","choice":"say \"go\"","confidence":0.4,"probabilities":{"say \"go\"":0.4,"wait":0.6}}}}"#;
        let payload = payload_from_response(body).unwrap();
        assert_eq!(
            payload,
            "[[\"q \"\"1\"\"\",\"choice\",\"say \"\"go\"\"\",0.4,[[\"say \"\"go\"\"\",0.4],[\"wait\",0.6]]]]"
        );
    }

    #[test]
    fn malformed_responses_are_reported() {
        assert!(payload_from_response("not json").unwrap_err().starts_with("malformed response"));
        assert_eq!(
            payload_from_response(r#"{"detail":"oops"}"#).unwrap_err(),
            "malformed response: no \"answers\" object"
        );
    }

    #[test]
    fn callback_data_wraps_success_and_failure() {
        let id = RequestId::Number(3.0);
        let success = callback_data(&id, Ok(r#"{"answers":{"a":{"type":"noul","noul":0.5}}}"#.to_string()));
        assert_eq!(success, "[3,true,[[\"a\",\"noul\",0.5,0,[[\"true\",0.5],[\"false\",0.5]]]]]");

        let text_id = RequestId::Text("tag".to_string());
        let failure = callback_data(&text_id, Err("HTTP 401: {\"detail\":\"bad key\"}\n".to_string()));
        assert_eq!(failure, "[\"tag\",false,\"HTTP 401: {\"\"detail\"\":\"\"bad key\"\"}\"]");

        let unparsable = callback_data(&id, Ok("<html>".to_string()));
        assert!(unparsable.starts_with("[3,false,\"malformed response"));
    }

    #[test]
    fn complete_body_fills_missing_model_only() {
        let completed = complete_body(r#"{"state":"x","questions":{}}"#, "jev-latest").unwrap();
        let parsed: Value = serde_json::from_str(&completed).unwrap();
        assert_eq!(parsed["model"], "jev-latest");

        let kept = complete_body(r#"{"model":"jev-1","state":"x","questions":{}}"#, "jev-latest").unwrap();
        let parsed: Value = serde_json::from_str(&kept).unwrap();
        assert_eq!(parsed["model"], "jev-1");

        assert!(complete_body("[1,2]", "jev-latest").is_err());
        assert!(complete_body("{not json", "jev-latest").is_err());

        let formatted = "{\n  \"model\": \"jev-1\",\n  \"state\": \"x\"\n}";
        assert_eq!(complete_body(formatted, "jev-latest").unwrap(), formatted);
    }

    #[test]
    fn null_or_missing_noul_is_skipped_not_confidence_one() {
        let only_null = r#"{"answers":{"a":{"type":"noul","noul":null}}}"#;
        assert_eq!(payload_from_response(only_null).unwrap(), "[]");

        let mixed = r#"{"answers":{
            "missing":{"type":"noul"},
            "null_val":{"type":"noul","noul":null},
            "bad_type":{"type":"noul","noul":"nope"},
            "zero":{"type":"noul","noul":0.0}
        }}"#;
        assert_eq!(
            payload_from_response(mixed).unwrap(),
            "[[\"zero\",\"noul\",0,1,[[\"true\",0],[\"false\",1]]]]"
        );
    }

    #[test]
    fn probabilities_and_confidence_are_clamped_to_unit_interval() {
        let body = r#"{"answers":{
            "hi":{"type":"noul","noul":1.5},
            "lo":{"type":"noul","noul":-0.25},
            "c":{"type":"choice","choice":"a","confidence":1.4,"probabilities":{"a":1.2,"b":-0.3}}
        }}"#;
        assert_eq!(
            payload_from_response(body).unwrap(),
            concat!(
                "[",
                "[\"c\",\"choice\",\"a\",1,[[\"a\",1],[\"b\",0]]],",
                "[\"hi\",\"noul\",1,1,[[\"true\",1],[\"false\",0]]],",
                "[\"lo\",\"noul\",0,1,[[\"true\",0],[\"false\",1]]]",
                "]"
            )
        );
    }

    #[test]
    fn callback_data_strips_nul_bytes() {
        let id = RequestId::Text("t\0g".to_string());
        let body = "{\"answers\":{\"q\\u00001\":{\"type\":\"choice\",\"choice\":\"a\\u0000b\",\"confidence\":0.5,\"probabilities\":{\"a\\u0000b\":0.5}}}}";
        let data = callback_data(&id, Ok(body.to_string()));
        assert!(!data.contains('\0'));
        assert!(std::ffi::CString::new(data.clone()).is_ok());
        assert_eq!(data, "[\"tg\",true,[[\"q1\",\"choice\",\"ab\",0.5,[[\"ab\",0.5]]]]]");
    }

    #[test]
    fn complete_body_treats_empty_and_whitespace_model_as_absent() {
        for body in [
            r#"{"model":"","state":"x","questions":{}}"#,
            r#"{"model":"   ","state":"x","questions":{}}"#,
            r#"{"model":null,"state":"x","questions":{}}"#,
        ] {
            let completed = complete_body(body, "jev-latest").unwrap();
            let parsed: Value = serde_json::from_str(&completed).unwrap();
            assert_eq!(parsed["model"], "jev-latest", "failed for {body}");
        }
    }

    #[test]
    fn missing_or_invalid_choice_and_score_are_skipped() {
        let body = r#"{"answers":{
            "c_missing":{"type":"choice","confidence":0.9},
            "c_null":{"type":"choice","choice":null,"confidence":0.9},
            "c_num":{"type":"choice","choice":1,"confidence":0.9},
            "s_missing":{"type":"score","confidence":0.9},
            "s_null":{"type":"score","score":null,"confidence":0.9},
            "s_str":{"type":"score","score":"2","confidence":0.9},
            "c_ok":{"type":"choice","choice":"go","confidence":0.5,"probabilities":{}},
            "s_zero":{"type":"score","score":0,"confidence":0.5,"probabilities":{}}
        }}"#;
        assert_eq!(
            payload_from_response(body).unwrap(),
            concat!(
                "[",
                "[\"c_ok\",\"choice\",\"go\",0.5,[]],",
                "[\"s_zero\",\"score\",0,0.5,[]]",
                "]"
            )
        );
    }

    #[test]
    fn probabilities_of_sorts_finite_numeric_keys_without_saturation_or_quantization() {
        let pairs = probabilities_of(Some(&serde_json::json!({
            "inf": 0.1,
            "NaN": 0.2,
            "-inf": 0.3,
            "alpha": 0.4,
            "1e20": 0.5,
            "0.0002": 0.6,
            "0.0001": 0.7,
            "0": 0.8
        })));
        let keys: Vec<&str> = pairs.iter().map(|(k, _)| k.as_str()).collect();
        assert_eq!(
            keys,
            vec!["0", "0.0001", "0.0002", "1e20", "-inf", "NaN", "alpha", "inf"]
        );
    }

    #[test]
    fn non_object_or_typeless_answers_are_dropped() {
        let body = r#"{"answers":{
            "is_null": null,
            "is_num": 42,
            "is_arr": [1, 2],
            "no_type": {"noul": 0.9},
            "empty_type": {"type": "", "noul": 0.9},
            "future": {"type": "future", "x": 1}
        }}"#;
        assert_eq!(
            payload_from_response(body).unwrap(),
            "[[\"future\",\"future\",\"\",0,[]]]"
        );
    }

    #[test]
    fn score_exceeding_f32_max_is_dropped() {
        let body = r#"{"answers":{
            "huge": {"type": "score", "score": 1e308, "confidence": 0.8},
            "neg_huge": {"type": "score", "score": -1e308, "confidence": 0.8},
            "ok": {"type": "score", "score": 2.5, "confidence": 0.7}
        }}"#;
        assert_eq!(
            payload_from_response(body).unwrap(),
            "[[\"ok\",\"score\",2.5,0.7,[]]]"
        );
    }
}
