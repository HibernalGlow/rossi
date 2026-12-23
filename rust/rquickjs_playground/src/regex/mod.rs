//! Rust-backed linear-time regular expression API powered by the `regex` crate.
//!
//! Exposed separately from JavaScript's built-in `RegExp` as `BreezeRegex`, so
//! plugins can opt into Rust `regex` (O(n) matching, no ReDoS, Unicode property
//! escapes like `\p{Han}`, named capture groups) without altering standard JS
//! regular expression semantics.

use anyhow::{Result, anyhow};
use regex::{Captures, Regex, RegexBuilder};
use std::sync::Arc;

pub mod js_binding;

/// Options for compiling a [`BreezeRegex`].
#[derive(Debug, Clone)]
pub struct RegexOptions {
    pub case_insensitive: bool,
    pub multi_line: bool,
    pub dot_matches_new_line: bool,
    pub swap_greed: bool,
    pub ignore_whitespace: bool,
    pub unicode: bool,
    pub crlf: bool,
    pub octal: bool,
    pub size_limit: Option<usize>,
    pub dfa_size_limit: Option<usize>,
    pub nest_limit: Option<u32>,
}

impl Default for RegexOptions {
    fn default() -> Self {
        Self {
            case_insensitive: false,
            multi_line: false,
            dot_matches_new_line: false,
            swap_greed: false,
            ignore_whitespace: false,
            unicode: true,
            crlf: false,
            octal: false,
            size_limit: None,
            dfa_size_limit: None,
            nest_limit: None,
        }
    }
}

impl RegexOptions {
    /// Apply shorthand flag characters:
    /// - `i`: case_insensitive
    /// - `m`: multi_line
    /// - `s`: dot_matches_new_line
    /// - `U`: swap_greed
    /// - `x`: ignore_whitespace
    /// - `u`: unicode (default `true`)
    /// - `R`: crlf
    pub fn apply_flags(&mut self, flags: &str) -> Result<()> {
        for ch in flags.chars() {
            match ch {
                'i' => self.case_insensitive = true,
                'm' => self.multi_line = true,
                's' => self.dot_matches_new_line = true,
                'U' => self.swap_greed = true,
                'x' => self.ignore_whitespace = true,
                'u' => self.unicode = true,
                'R' => self.crlf = true,
                other => return Err(anyhow!("unsupported BreezeRegex flag: '{other}'")),
            }
        }
        Ok(())
    }

    /// Canonical flag string reflecting enabled boolean flags.
    pub fn flags_string(&self) -> String {
        let mut s = String::new();
        if self.case_insensitive {
            s.push('i');
        }
        if self.multi_line {
            s.push('m');
        }
        if self.dot_matches_new_line {
            s.push('s');
        }
        if self.swap_greed {
            s.push('U');
        }
        if self.ignore_whitespace {
            s.push('x');
        }
        if self.unicode {
            s.push('u');
        }
        if self.crlf {
            s.push('R');
        }
        s
    }
}

/// A single match span using UTF-16 code unit indices (matching JS `string.slice`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RegexMatchSpan {
    pub text: String,
    pub start: usize,
    pub end: usize,
}

/// Full capture result with UTF-16 offsets, indexed groups, spans, and named groups.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RegexCaptureResult {
    pub text: String,
    pub start: usize,
    pub end: usize,
    pub groups: Vec<Option<String>>,
    pub spans: Vec<Option<RegexMatchSpan>>,
    pub named: Vec<(String, String)>,
}

/// Compiled, shareable Rust regex.
#[derive(Clone)]
pub struct CompiledRegex {
    inner: Arc<Regex>,
    flags: String,
    capture_names: Arc<Vec<Option<String>>>,
}

impl CompiledRegex {
    /// Compile a pattern with explicit options.
    pub fn compile(pattern: &str, options: &RegexOptions) -> Result<Self> {
        let mut builder = RegexBuilder::new(pattern);
        builder
            .case_insensitive(options.case_insensitive)
            .multi_line(options.multi_line)
            .dot_matches_new_line(options.dot_matches_new_line)
            .swap_greed(options.swap_greed)
            .ignore_whitespace(options.ignore_whitespace)
            .unicode(options.unicode)
            .crlf(options.crlf)
            .octal(options.octal);
        if let Some(limit) = options.size_limit {
            builder.size_limit(limit);
        }
        if let Some(limit) = options.dfa_size_limit {
            builder.dfa_size_limit(limit);
        }
        if let Some(limit) = options.nest_limit {
            builder.nest_limit(limit);
        }
        let regex = builder
            .build()
            .map_err(|err| anyhow!("BreezeRegex compile error: {err}"))?;
        let capture_names = regex
            .capture_names()
            .map(|name| name.map(str::to_string))
            .collect();
        Ok(Self {
            inner: Arc::new(regex),
            flags: options.flags_string(),
            capture_names: Arc::new(capture_names),
        })
    }

    pub fn pattern(&self) -> &str {
        self.inner.as_str()
    }

    pub fn flags(&self) -> &str {
        &self.flags
    }

    pub fn capture_names(&self) -> &[Option<String>] {
        &self.capture_names
    }

    pub fn capture_len(&self) -> usize {
        self.inner.captures_len()
    }

    pub fn raw(&self) -> &Regex {
        &self.inner
    }

    pub fn is_match(&self, text: &str) -> bool {
        self.inner.is_match(text)
    }

    pub fn is_match_at(&self, text: &str, start_utf16: usize) -> Result<bool> {
        let start_byte = utf16_to_byte_offset(text, start_utf16)?;
        Ok(self.inner.is_match_at(text, start_byte))
    }

    pub fn find(&self, text: &str) -> Option<RegexMatchSpan> {
        let m = self.inner.find(text)?;
        let mut cursor = Utf16Cursor::new(text);
        Some(cursor.span_from_match(m))
    }

    pub fn find_at(&self, text: &str, start_utf16: usize) -> Result<Option<RegexMatchSpan>> {
        let start_byte = utf16_to_byte_offset(text, start_utf16)?;
        let Some(m) = self.inner.find_at(text, start_byte) else {
            return Ok(None);
        };
        let mut cursor = Utf16Cursor::new(text);
        Ok(Some(cursor.span_from_match(m)))
    }

    pub fn find_all(&self, text: &str) -> Vec<RegexMatchSpan> {
        let mut cursor = Utf16Cursor::new(text);
        self.inner
            .find_iter(text)
            .map(|m| cursor.span_from_match(m))
            .collect()
    }

    pub fn captures(&self, text: &str) -> Option<RegexCaptureResult> {
        let caps = self.inner.captures(text)?;
        let mut cursor = Utf16Cursor::new(text);
        Some(build_capture_result(
            &self.capture_names,
            &caps,
            &mut cursor,
        ))
    }

    pub fn captures_at(
        &self,
        text: &str,
        start_utf16: usize,
    ) -> Result<Option<RegexCaptureResult>> {
        let start_byte = utf16_to_byte_offset(text, start_utf16)?;
        let Some(caps) = self.inner.captures_at(text, start_byte) else {
            return Ok(None);
        };
        let mut cursor = Utf16Cursor::new(text);
        Ok(Some(build_capture_result(
            &self.capture_names,
            &caps,
            &mut cursor,
        )))
    }

    pub fn captures_all(&self, text: &str) -> Vec<RegexCaptureResult> {
        let mut cursor = Utf16Cursor::new(text);
        self.inner
            .captures_iter(text)
            .map(|caps| build_capture_result(&self.capture_names, &caps, &mut cursor))
            .collect()
    }

    pub fn replace(&self, text: &str, replacement: &str) -> String {
        self.inner.replace(text, replacement).into_owned()
    }

    pub fn replace_all(&self, text: &str, replacement: &str) -> String {
        self.inner.replace_all(text, replacement).into_owned()
    }

    pub fn replacen(&self, text: &str, limit: usize, replacement: &str) -> String {
        self.inner.replacen(text, limit, replacement).into_owned()
    }

    pub fn split(&self, text: &str, limit: Option<usize>) -> Vec<String> {
        match limit {
            Some(n) => self.inner.splitn(text, n).map(str::to_string).collect(),
            None => self.inner.split(text).map(str::to_string).collect(),
        }
    }
}

pub fn escape_regex(text: &str) -> String {
    regex::escape(text)
}

/// Convert a JS UTF-16 code unit offset into a UTF-8 byte offset within `text`.
pub(crate) fn utf16_to_byte_offset(text: &str, target_utf16: usize) -> Result<usize> {
    let mut utf16_pos = 0usize;
    for (byte_idx, ch) in text.char_indices() {
        if utf16_pos == target_utf16 {
            return Ok(byte_idx);
        }
        let next_utf16 = utf16_pos + ch.len_utf16();
        if target_utf16 < next_utf16 {
            return Err(anyhow!(
                "start index {target_utf16} splits a UTF-16 surrogate pair"
            ));
        }
        utf16_pos = next_utf16;
    }
    if utf16_pos == target_utf16 {
        Ok(text.len())
    } else {
        Err(anyhow!(
            "start index {target_utf16} is out of bounds for string length {utf16_pos}"
        ))
    }
}

/// Monotonic UTF-8 byte -> UTF-16 code unit offset converter.
///
/// For sequential matches (like `find_iter` / `captures_iter`), total overhead
/// across all matches is O(text.len()). Within a single `Captures`, group spans
/// can be out of order, so we fall back safely if a requested offset precedes
/// the current cursor.
pub(crate) struct Utf16Cursor<'a> {
    text: &'a str,
    byte_pos: usize,
    utf16_pos: usize,
}

impl<'a> Utf16Cursor<'a> {
    pub(crate) fn new(text: &'a str) -> Self {
        Self {
            text,
            byte_pos: 0,
            utf16_pos: 0,
        }
    }

    pub(crate) fn to_utf16(&mut self, target_byte: usize) -> usize {
        if target_byte < self.byte_pos {
            return self.text[..target_byte].encode_utf16().count();
        }
        if target_byte == self.byte_pos {
            return self.utf16_pos;
        }
        let delta = self.text[self.byte_pos..target_byte].encode_utf16().count();
        self.byte_pos = target_byte;
        self.utf16_pos += delta;
        self.utf16_pos
    }

    pub(crate) fn span_from_match(&mut self, m: regex::Match<'a>) -> RegexMatchSpan {
        let start = self.to_utf16(m.start());
        let end = self.to_utf16(m.end());
        RegexMatchSpan {
            text: m.as_str().to_string(),
            start,
            end,
        }
    }
}

pub(crate) fn build_capture_result(
    capture_names: &[Option<String>],
    caps: &Captures<'_>,
    cursor: &mut Utf16Cursor<'_>,
) -> RegexCaptureResult {
    let full = caps.get(0).expect("group 0 always exists");
    let full_start = cursor.to_utf16(full.start());
    let full_end = cursor.to_utf16(full.end());

    let mut groups = Vec::with_capacity(caps.len());
    let mut spans = Vec::with_capacity(caps.len());
    let mut named = Vec::new();

    for i in 0..caps.len() {
        if let Some(m) = caps.get(i) {
            let start = cursor.to_utf16(m.start());
            let end = cursor.to_utf16(m.end());
            let text = m.as_str().to_string();
            if let Some(Some(name)) = capture_names.get(i) {
                named.push((name.clone(), text.clone()));
            }
            groups.push(Some(text.clone()));
            spans.push(Some(RegexMatchSpan { text, start, end }));
        } else {
            groups.push(None);
            spans.push(None);
        }
    }

    RegexCaptureResult {
        text: full.as_str().to_string(),
        start: full_start,
        end: full_end,
        groups,
        spans,
        named,
    }
}
