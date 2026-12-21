use crate::tests::run_async_script;
use rquickjs::{Context, Runtime};

#[test]
fn regex_basic_and_does_not_replace_js_regexp() {
    let rt = Runtime::new().unwrap();
    let ctx = Context::full(&rt).unwrap();
    ctx.with(|ctx| {
        crate::regex::js_binding::install(&ctx).unwrap();

        let out: String = ctx
            .eval(
                r#"
                // Built-in JS RegExp remains completely untouched.
                const jsNative = /abc/i instanceof RegExp && "ABC".match(/abc/i)[0] === "ABC";

                const re = new BreezeRegex("(?P<title>\\p{Han}+)-(?P<num>\\d+)", "i");
                const text = "prefix 📚 三体-001 和 流浪地球-002 suffix";

                const first = re.find(text);
                const sliceMatches = text.slice(first.start, first.end) === first.text;
                const all = re.findAll(text);
                const caps = re.captures(text);
                const capsAt = re.capturesAt(text, first.end);
                const replaced = re.replace(text, "[$title#$num]");
                const replacedAll = re.replaceAll(text, (c) => `${c.named.title}(${Number(c.named.num)})`);
                const splitOut = BreezeRegex.split("\\s+", "a   b\tc\nd", 3);
                const escaped = BreezeRegex.escape("a+b(c)?[d]");
                const quickMatch = BreezeRegex.isMatch("^hello$", "HELLO", { caseInsensitive: true });
                const replacedN = re.replacen("a-1 b-2 c-3", 2, (c) => c.text);

                JSON.stringify({
                    jsNative,
                    pattern: re.pattern,
                    flags: re.flags,
                    captureLen: re.captureLen,
                    captureNames: re.captureNames,
                    firstText: first.text,
                    sliceMatches,
                    allCount: all.length,
                    capNamed: caps.named,
                    capGroups: caps.groups,
                    capsAtText: capsAt.text,
                    replaced,
                    replacedAll,
                    splitOut,
                    escaped,
                    quickMatch,
                    replacedN,
                    reToStr: String(re),
                });
                "#,
            )
            .unwrap();

        let v: serde_json::Value = serde_json::from_str(&out).unwrap();
        assert_eq!(v["jsNative"], true);
        assert_eq!(v["flags"], "iu");
        assert_eq!(v["captureLen"], 3);
        assert_eq!(v["captureNames"], serde_json::json!([null, "title", "num"]));
        assert_eq!(v["firstText"], "三体-001");
        assert_eq!(v["sliceMatches"], true);
        assert_eq!(v["allCount"], 2);
        assert_eq!(v["capNamed"], serde_json::json!({ "title": "三体", "num": "001" }));
        assert_eq!(
            v["capGroups"],
            serde_json::json!(["三体-001", "三体", "001"])
        );
        assert_eq!(v["capsAtText"], "流浪地球-002");
        assert_eq!(v["replaced"], "prefix 📚 [三体#001] 和 流浪地球-002 suffix");
        assert_eq!(v["replacedAll"], "prefix 📚 三体(1) 和 流浪地球(2) suffix");
        assert_eq!(v["splitOut"], serde_json::json!(["a", "b", "c\nd"]));
        assert_eq!(v["escaped"], r"a\+b\(c\)\?\[d\]");
        assert_eq!(v["quickMatch"], true);
    });
}

#[test]
fn regex_errors_and_callback_exception_propagation() {
    let rt = Runtime::new().unwrap();
    let ctx = Context::full(&rt).unwrap();
    ctx.with(|ctx| {
        crate::regex::js_binding::install(&ctx).unwrap();

        let bad_pattern: bool = ctx
            .eval(
                r#"
                (() => {
                    try {
                        new BreezeRegex("[unclosed");
                        return false;
                    } catch (e) {
                        return String(e).includes("BreezeRegex compile error");
                    }
                })()
                "#,
            )
            .unwrap();
        assert!(bad_pattern, "invalid regex should throw");

        let bad_flag: bool = ctx
            .eval(
                r#"
                (() => {
                    try {
                        BreezeRegex.compile("a", "z");
                        return false;
                    } catch (e) {
                        return String(e).includes("unsupported BreezeRegex flag");
                    }
                })()
                "#,
            )
            .unwrap();
        assert!(bad_flag, "unknown flag should throw");

        let cb_err: bool = ctx
            .eval(
                r#"
                (() => {
                    const re = BreezeRegex.compile("\\d+");
                    try {
                        re.replaceAll("1 2 3", () => { throw new Error("boom"); });
                        return false;
                    } catch (e) {
                        return String(e).includes("boom");
                    }
                })()
                "#,
            )
            .unwrap();
        assert!(cb_err, "callback exception should propagate cleanly");

        let surrogate_err: bool = ctx
            .eval(
                r#"
                (() => {
                    const re = BreezeRegex.compile(".");
                    try {
                        re.findAt("📚a", 1);
                        return false;
                    } catch (e) {
                        return String(e).includes("surrogate");
                    }
                })()
                "#,
            )
            .unwrap();
        assert!(
            surrogate_err,
            "splitting UTF-16 surrogate pair should throw"
        );
    });
}

#[test]
fn async_runtime_has_breeze_regex() {
    let script = r#"
        (async () => {
            const re = BreezeRegex.compile("(?<k>\\w+)=(?<v>\\d+)");
            const caps = re.captures("a=42");
            return JSON.stringify({ k: caps.named.k, v: caps.named.v, jsOk: /x/.test("x") });
        })()
    "#;
    let out = run_async_script(script).expect("async regex script failed");
    assert!(out.contains("\"k\":\"a\""), "out: {out}");
    assert!(out.contains("\"v\":\"42\""), "out: {out}");
    assert!(out.contains("\"jsOk\":true"), "out: {out}");
}
