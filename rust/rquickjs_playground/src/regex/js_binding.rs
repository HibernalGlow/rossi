//! rquickjs bindings for the Rust `regex`-backed API (`BreezeRegex`).
//!
//! This does NOT replace JavaScript's built-in `RegExp`.

use super::{
    CompiledRegex, RegexCaptureResult, RegexMatchSpan, RegexOptions, Utf16Cursor,
    build_capture_result, escape_regex,
};
use rquickjs::{
    Array, Class, Ctx, Exception, Function, JsLifetime, Object, Result as JsResult, Value,
    class::Trace, function::Opt,
};

fn throw_regex_err<'js>(ctx: &Ctx<'js>, err: impl std::fmt::Display) -> rquickjs::Error {
    Exception::throw_message(ctx, &err.to_string())
}

fn parse_options<'js>(ctx: &Ctx<'js>, val: Option<Value<'js>>) -> JsResult<RegexOptions> {
    let mut opts = RegexOptions::default();
    let Some(val) = val else {
        return Ok(opts);
    };
    if val.is_undefined() || val.is_null() {
        return Ok(opts);
    }
    if let Some(js_str) = val.as_string() {
        let flags = js_str.to_string()?;
        opts.apply_flags(&flags)
            .map_err(|e| throw_regex_err(ctx, e))?;
        return Ok(opts);
    }
    let Some(obj) = val.as_object() else {
        return Err(Exception::throw_type(
            ctx,
            "BreezeRegex flags/options must be a string or object",
        ));
    };
    if let Ok(Some(flags)) = obj.get::<_, Option<String>>("flags") {
        opts.apply_flags(&flags)
            .map_err(|e| throw_regex_err(ctx, e))?;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("caseInsensitive") {
        opts.case_insensitive = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("multiLine") {
        opts.multi_line = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("dotMatchesNewLine") {
        opts.dot_matches_new_line = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("swapGreed") {
        opts.swap_greed = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("ignoreWhitespace") {
        opts.ignore_whitespace = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("unicode") {
        opts.unicode = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("crlf") {
        opts.crlf = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<bool>>("octal") {
        opts.octal = v;
    }
    if let Ok(Some(v)) = obj.get::<_, Option<f64>>("sizeLimit") {
        if !v.is_finite() || v < 0.0 {
            return Err(Exception::throw_range(
                ctx,
                "sizeLimit must be a non-negative finite number",
            ));
        }
        opts.size_limit = Some(v.floor() as usize);
    }
    if let Ok(Some(v)) = obj.get::<_, Option<f64>>("dfaSizeLimit") {
        if !v.is_finite() || v < 0.0 {
            return Err(Exception::throw_range(
                ctx,
                "dfaSizeLimit must be a non-negative finite number",
            ));
        }
        opts.dfa_size_limit = Some(v.floor() as usize);
    }
    if let Ok(Some(v)) = obj.get::<_, Option<f64>>("nestLimit") {
        if !v.is_finite() || v < 0.0 || v > u32::MAX as f64 {
            return Err(Exception::throw_range(
                ctx,
                "nestLimit must be a non-negative integer within u32 range",
            ));
        }
        opts.nest_limit = Some(v.floor() as u32);
    }
    Ok(opts)
}

fn match_to_js<'js>(ctx: &Ctx<'js>, m: RegexMatchSpan) -> JsResult<Object<'js>> {
    let obj = Object::new(ctx.clone())?;
    obj.set("text", m.text)?;
    obj.set("start", m.start)?;
    obj.set("end", m.end)?;
    Ok(obj)
}

fn captures_to_js<'js>(ctx: &Ctx<'js>, c: RegexCaptureResult) -> JsResult<Object<'js>> {
    let obj = Object::new(ctx.clone())?;
    obj.set("text", c.text)?;
    obj.set("start", c.start)?;
    obj.set("end", c.end)?;

    let groups_arr = Array::new(ctx.clone())?;
    for (i, g) in c.groups.into_iter().enumerate() {
        match g {
            Some(s) => groups_arr.set(i, s)?,
            None => groups_arr.set(i, rquickjs::Undefined)?,
        }
    }
    obj.set("groups", groups_arr)?;

    let spans_arr = Array::new(ctx.clone())?;
    for (i, s) in c.spans.into_iter().enumerate() {
        match s {
            Some(span) => spans_arr.set(i, match_to_js(ctx, span)?)?,
            None => spans_arr.set(i, rquickjs::Undefined)?,
        }
    }
    obj.set("spans", spans_arr)?;

    let named_obj = Object::new(ctx.clone())?;
    for (k, v) in c.named {
        named_obj.set(k, v)?;
    }
    obj.set("named", named_obj)?;

    Ok(obj)
}

fn replace_impl<'js>(
    ctx: &Ctx<'js>,
    re: &CompiledRegex,
    text: &str,
    limit: usize,
    replacement: Value<'js>,
) -> JsResult<String> {
    if let Some(js_str) = replacement.as_string() {
        let rep = js_str.to_string()?;
        return Ok(match limit {
            0 => re.replace_all(text, &rep),
            1 => re.replace(text, &rep),
            n => re.replacen(text, n, &rep),
        });
    }
    if let Some(cb) = replacement.as_function() {
        let mut out = String::with_capacity(text.len());
        let mut last_end = 0usize;
        let mut count = 0usize;
        let mut cursor = Utf16Cursor::new(text);
        for caps in re.raw().captures_iter(text) {
            if limit > 0 && count >= limit {
                break;
            }
            let full = caps.get(0).expect("group 0 always exists");
            out.push_str(&text[last_end..full.start()]);
            let cap_res = build_capture_result(re.capture_names(), &caps, &mut cursor);
            let cap_obj = captures_to_js(ctx, cap_res)?;
            let replaced: String = cb.call((cap_obj,))?;
            out.push_str(&replaced);
            last_end = full.end();
            count += 1;
        }
        out.push_str(&text[last_end..]);
        return Ok(out);
    }
    Err(Exception::throw_type(
        ctx,
        "replacement must be a string or function",
    ))
}

fn compile_from_js<'js>(
    ctx: &Ctx<'js>,
    pattern: String,
    options: Option<Value<'js>>,
) -> JsResult<CompiledRegex> {
    let opts = parse_options(ctx, options)?;
    CompiledRegex::compile(&pattern, &opts).map_err(|e| throw_regex_err(ctx, e))
}

/// Compiled Rust `regex::Regex` exposed to JavaScript as `BreezeRegex`.
#[derive(Clone, Trace, JsLifetime)]
#[rquickjs::class(rename = "BreezeRegex", rename_all = "camelCase")]
pub struct JsBreezeRegex {
    #[qjs(skip_trace)]
    inner: CompiledRegex,
}

#[rquickjs::methods(rename_all = "camelCase")]
impl JsBreezeRegex {
    /// Construct a compiled Rust regex: `new BreezeRegex(pattern, flagsOrOptions?)`.
    #[qjs(constructor)]
    pub fn new<'js>(ctx: Ctx<'js>, pattern: String, options: Opt<Value<'js>>) -> JsResult<Self> {
        Ok(Self {
            inner: compile_from_js(&ctx, pattern, options.0)?,
        })
    }

    /// Original pattern string.
    #[qjs(get)]
    pub fn pattern(&self) -> String {
        self.inner.pattern().to_string()
    }

    /// Effective flag string (e.g. `"imu"`).
    #[qjs(get)]
    pub fn flags(&self) -> String {
        self.inner.flags().to_string()
    }

    /// Names of capture groups (`undefined` for unnamed groups; index 0 is the full match).
    #[qjs(get)]
    pub fn capture_names<'js>(&self, ctx: Ctx<'js>) -> JsResult<Array<'js>> {
        let arr = Array::new(ctx)?;
        for (i, name) in self.inner.capture_names().iter().enumerate() {
            match name {
                Some(n) => arr.set(i, n.as_str())?,
                None => arr.set(i, rquickjs::Undefined)?,
            }
        }
        Ok(arr)
    }

    /// Total number of capture groups including group 0.
    #[qjs(get)]
    pub fn capture_len(&self) -> usize {
        self.inner.capture_len()
    }

    /// Return `true` if the pattern matches anywhere in `text`.
    pub fn is_match(&self, text: String) -> bool {
        self.inner.is_match(&text)
    }

    /// Return `true` if the pattern matches at or after UTF-16 offset `start`.
    pub fn is_match_at<'js>(&self, ctx: Ctx<'js>, text: String, start: usize) -> JsResult<bool> {
        self.inner
            .is_match_at(&text, start)
            .map_err(|e| throw_regex_err(&ctx, e))
    }

    /// Find the first match span `{ text, start, end }` (UTF-16 indices).
    pub fn find<'js>(&self, ctx: Ctx<'js>, text: String) -> JsResult<Option<Object<'js>>> {
        match self.inner.find(&text) {
            Some(m) => Ok(Some(match_to_js(&ctx, m)?)),
            None => Ok(None),
        }
    }

    /// Find the first match starting at or after UTF-16 offset `start`.
    pub fn find_at<'js>(
        &self,
        ctx: Ctx<'js>,
        text: String,
        start: usize,
    ) -> JsResult<Option<Object<'js>>> {
        match self
            .inner
            .find_at(&text, start)
            .map_err(|e| throw_regex_err(&ctx, e))?
        {
            Some(m) => Ok(Some(match_to_js(&ctx, m)?)),
            None => Ok(None),
        }
    }

    /// Find all non-overlapping matches.
    pub fn find_all<'js>(&self, ctx: Ctx<'js>, text: String) -> JsResult<Array<'js>> {
        let arr = Array::new(ctx.clone())?;
        for (i, m) in self.inner.find_all(&text).into_iter().enumerate() {
            arr.set(i, match_to_js(&ctx, m)?)?;
        }
        Ok(arr)
    }

    /// Return captures for the first match.
    pub fn captures<'js>(&self, ctx: Ctx<'js>, text: String) -> JsResult<Option<Object<'js>>> {
        match self.inner.captures(&text) {
            Some(c) => Ok(Some(captures_to_js(&ctx, c)?)),
            None => Ok(None),
        }
    }

    /// Return captures for the first match starting at or after UTF-16 offset `start`.
    pub fn captures_at<'js>(
        &self,
        ctx: Ctx<'js>,
        text: String,
        start: usize,
    ) -> JsResult<Option<Object<'js>>> {
        match self
            .inner
            .captures_at(&text, start)
            .map_err(|e| throw_regex_err(&ctx, e))?
        {
            Some(c) => Ok(Some(captures_to_js(&ctx, c)?)),
            None => Ok(None),
        }
    }

    /// Return captures for all non-overlapping matches.
    pub fn captures_all<'js>(&self, ctx: Ctx<'js>, text: String) -> JsResult<Array<'js>> {
        let arr = Array::new(ctx.clone())?;
        for (i, c) in self.inner.captures_all(&text).into_iter().enumerate() {
            arr.set(i, captures_to_js(&ctx, c)?)?;
        }
        Ok(arr)
    }

    /// Replace the first match using a Rust replacement template (`$1`, `${name}`, `$$`)
    /// or a JS callback `(captures) => string`.
    pub fn replace<'js>(
        &self,
        ctx: Ctx<'js>,
        text: String,
        replacement: Value<'js>,
    ) -> JsResult<String> {
        replace_impl(&ctx, &self.inner, &text, 1, replacement)
    }

    /// Replace all non-overlapping matches.
    pub fn replace_all<'js>(
        &self,
        ctx: Ctx<'js>,
        text: String,
        replacement: Value<'js>,
    ) -> JsResult<String> {
        replace_impl(&ctx, &self.inner, &text, 0, replacement)
    }

    /// Replace up to `limit` matches (`0` means replace all, matching Rust `Regex::replacen`).
    pub fn replacen<'js>(
        &self,
        ctx: Ctx<'js>,
        text: String,
        limit: usize,
        replacement: Value<'js>,
    ) -> JsResult<String> {
        replace_impl(&ctx, &self.inner, &text, limit, replacement)
    }

    /// Split `text` by matches, optionally stopping at `limit` substrings.
    pub fn split(&self, text: String, limit: Opt<Option<usize>>) -> Vec<String> {
        self.inner.split(&text, limit.0.flatten())
    }

    #[qjs(rename = "toString")]
    pub fn to_js_string(&self) -> String {
        self.inner.pattern().to_string()
    }
}

/// Install `BreezeRegex` into the given QuickJS context without modifying JS `RegExp`.
pub fn install<'js>(ctx: &Ctx<'js>) -> JsResult<()> {
    fn compile_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<JsBreezeRegex> {
        Ok(JsBreezeRegex {
            inner: compile_from_js(&ctx, pattern, options.0)?,
        })
    }

    fn is_match_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<bool> {
        Ok(compile_from_js(&ctx, pattern, options.0)?.is_match(&text))
    }

    fn find_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<Option<Object<'js>>> {
        let re = compile_from_js(&ctx, pattern, options.0)?;
        match re.find(&text) {
            Some(m) => Ok(Some(match_to_js(&ctx, m)?)),
            None => Ok(None),
        }
    }

    fn find_all_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<Array<'js>> {
        let re = compile_from_js(&ctx, pattern, options.0)?;
        let arr = Array::new(ctx.clone())?;
        for (i, m) in re.find_all(&text).into_iter().enumerate() {
            arr.set(i, match_to_js(&ctx, m)?)?;
        }
        Ok(arr)
    }

    fn captures_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<Option<Object<'js>>> {
        let re = compile_from_js(&ctx, pattern, options.0)?;
        match re.captures(&text) {
            Some(c) => Ok(Some(captures_to_js(&ctx, c)?)),
            None => Ok(None),
        }
    }

    fn captures_all_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<Array<'js>> {
        let re = compile_from_js(&ctx, pattern, options.0)?;
        let arr = Array::new(ctx.clone())?;
        for (i, c) in re.captures_all(&text).into_iter().enumerate() {
            arr.set(i, captures_to_js(&ctx, c)?)?;
        }
        Ok(arr)
    }

    fn replace_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        replacement: Value<'js>,
        options: Opt<Value<'js>>,
    ) -> JsResult<String> {
        let re = compile_from_js(&ctx, pattern, options.0)?;
        replace_impl(&ctx, &re, &text, 1, replacement)
    }

    fn replace_all_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        replacement: Value<'js>,
        options: Opt<Value<'js>>,
    ) -> JsResult<String> {
        let re = compile_from_js(&ctx, pattern, options.0)?;
        replace_impl(&ctx, &re, &text, 0, replacement)
    }

    fn split_fn<'js>(
        ctx: Ctx<'js>,
        pattern: String,
        text: String,
        limit: Opt<Option<usize>>,
        options: Opt<Value<'js>>,
    ) -> JsResult<Vec<String>> {
        let re = compile_from_js(&ctx, pattern, options.0)?;
        Ok(re.split(&text, limit.0.flatten()))
    }

    let globals = ctx.globals();
    let ctor =
        Class::<JsBreezeRegex>::create_constructor(ctx)?.expect("JsBreezeRegex has a constructor");

    ctor.set("compile", Function::new(ctx.clone(), compile_fn)?)?;
    ctor.set(
        "escape",
        Function::new(ctx.clone(), |text: String| -> String {
            escape_regex(&text)
        })?,
    )?;
    ctor.set("isMatch", Function::new(ctx.clone(), is_match_fn)?)?;
    ctor.set("find", Function::new(ctx.clone(), find_fn)?)?;
    ctor.set("findAll", Function::new(ctx.clone(), find_all_fn)?)?;
    ctor.set("captures", Function::new(ctx.clone(), captures_fn)?)?;
    ctor.set("capturesAll", Function::new(ctx.clone(), captures_all_fn)?)?;
    ctor.set("replace", Function::new(ctx.clone(), replace_fn)?)?;
    ctor.set("replaceAll", Function::new(ctx.clone(), replace_all_fn)?)?;
    ctor.set("split", Function::new(ctx.clone(), split_fn)?)?;

    globals.set("BreezeRegex", ctor)?;
    Ok(())
}
