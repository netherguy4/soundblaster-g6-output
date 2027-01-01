use std::fmt::Write;

/// Version of the `status --json` format. It changes only when a field is
/// removed, renamed or given another meaning.
pub const API_VERSION: u32 = 1;

/// Device state printed by `status --json`.
///
/// `connected` is false only when the G6 is not on the USB bus. When it is
/// present but cannot be read, `output` and `direct` are empty and `error`
/// says why.
#[derive(Debug, Default, Eq, PartialEq)]
pub struct Report {
    pub connected: bool,
    pub output: Option<&'static str>,
    pub direct: Option<bool>,
    pub error: Option<String>,
}

impl Report {
    /// Renders the report as one line of JSON.
    pub fn to_json(&self) -> String {
        let output = self.output.map_or("null".into(), quote);
        let direct = self
            .direct
            .map_or("null".into(), |direct| direct.to_string());
        let error = self.error.as_deref().map_or("null".into(), quote);

        format!(
            r#"{{"api":{API_VERSION},"version":{version},"connected":{connected},"output":{output},"direct":{direct},"error":{error}}}"#,
            version = quote(env!("CARGO_PKG_VERSION")),
            connected = self.connected,
        )
    }
}

fn quote(value: &str) -> String {
    let mut quoted = String::with_capacity(value.len() + 2);
    quoted.push('"');
    for character in value.chars() {
        match character {
            '"' => quoted.push_str("\\\""),
            '\\' => quoted.push_str("\\\\"),
            control if control < ' ' => {
                let _ = write!(quoted, "\\u{:04x}", control as u32);
            }
            other => quoted.push(other),
        }
    }
    quoted.push('"');
    quoted
}

#[cfg(test)]
mod tests {
    use super::*;

    fn fields(report: &Report) -> String {
        let prefix = format!(r#"{{"api":1,"version":"{}","#, env!("CARGO_PKG_VERSION"));
        report
            .to_json()
            .strip_prefix(&prefix)
            .expect("the report starts with the format and CLI versions")
            .to_owned()
    }

    #[test]
    fn reports_a_working_device() {
        let report = Report {
            connected: true,
            output: Some("headphones"),
            direct: Some(false),
            error: None,
        };
        assert_eq!(
            fields(&report),
            r#""connected":true,"output":"headphones","direct":false,"error":null}"#
        );
    }

    #[test]
    fn reports_a_missing_device() {
        assert_eq!(
            fields(&Report::default()),
            r#""connected":false,"output":null,"direct":null,"error":null}"#
        );
    }

    #[test]
    fn escapes_error_text() {
        let report = Report {
            connected: true,
            error: Some("open \"C:\\hid\"\nfailed".into()),
            ..Report::default()
        };
        assert_eq!(
            fields(&report),
            r#""connected":true,"output":null,"direct":null,"error":"open \"C:\\hid\"\u000afailed"}"#
        );
    }
}
