use crate::tests::run_async_script;
use rquickjs::{Context, Runtime};

#[test]
fn xml_basic_navigation_and_search() {
    let rt = Runtime::new().unwrap();
    let ctx = Context::full(&rt).unwrap();
    ctx.with(|ctx| {
        crate::xml::js_binding::install(&ctx).unwrap();

        let out: String = ctx
            .eval(
                r#"
                const doc = BreezeXml.parse(`<?xml version="1.0" encoding="UTF-8"?>
                    <!-- top comment -->
                    <?style type="text/xsl"?>
                    <library name="my-books">
                        <section title="sci-fi">
                            <book id="101" lang="zh">三体</book>
                            <book id="102" lang="en">Dune</book>
                        </section>
                        <section title="fantasy">
                            <book id="201" featured="true">The <![CDATA[Hobbit & More]]></book>
                        </section>
                    </library>
                `);

                const root = doc.root;
                const books = root.findAll("book");
                const summary = books
                    .map(b => `${b.attr("id")}:${b.text}@${b.parent.attr("title")}`)
                    .join("|");

                const docKids = doc.documentNode.childNodes.map(n => n.nodeType);
                const firstBook = doc.find("book");
                const secondBook = firstBook.nextSibling;
                const featured = root.findByAttr("featured", "true");
                const pathBooks = root.findAllPath("section//book[@lang=\"en\"]");
                const absBooks = featured.findAllPath("/library/section/book[@id='101']");

                JSON.stringify({
                    rootTag: root.tag,
                    summary,
                    docKids,
                    firstId: firstBook.attr("id"),
                    secondId: secondBook.attr("id"),
                    prevId: secondBook.prevSibling.attr("id"),
                    secondIndex: secondBook.index,
                    siblingCount: firstBook.siblings.length,
                    featuredText: featured.text,
                    pathCount: pathBooks.length,
                    pathText: pathBooks[0].text,
                    absText: absBooks[0].text,
                    closestSection: firstBook.closest("section").attr("title"),
                    sameRef: firstBook.equals(doc.find("book")),
                    nodeCountOk: doc.nodeCount > 5,
                    inputLenOk: doc.input.length > 0,
                    posOk: firstBook.position.row >= 1 && firstBook.position.col >= 1,
                });
                "#,
            )
            .unwrap_or_else(|e| {
                let exc = ctx.catch();
                panic!(
                    "JS eval failed: {e:?} caught={exc:?} str={}",
                    exc.as_object()
                        .and_then(|o| o.get::<_, String>("message").ok())
                        .unwrap_or_default()
                );
            });

        let v: serde_json::Value = serde_json::from_str(&out).unwrap();
        assert_eq!(v["rootTag"], "library");
        assert_eq!(
            v["summary"],
            "101:三体@sci-fi|102:Dune@sci-fi|201:The Hobbit & More@fantasy"
        );
        assert_eq!(v["firstId"], "101");
        assert_eq!(v["secondId"], "102");
        assert_eq!(v["prevId"], "101");
        assert_eq!(v["secondIndex"], 1);
        assert_eq!(v["siblingCount"], 1);
        assert_eq!(v["featuredText"], "The Hobbit & More");
        assert_eq!(v["pathCount"], 1);
        assert_eq!(v["pathText"], "Dune");
        assert_eq!(v["absText"], "三体");
        assert_eq!(v["closestSection"], "sci-fi");
        assert_eq!(v["sameRef"], true);
        assert_eq!(v["nodeCountOk"], true);
        assert_eq!(v["inputLenOk"], true);
        assert_eq!(v["posOk"], true);
        let kids = v["docKids"].as_array().unwrap();
        assert!(kids.iter().any(|k| k == "comment"));
        assert!(kids.iter().any(|k| k == "pi"));
        assert!(kids.iter().any(|k| k == "element"));
    });
}

#[test]
fn xml_text_namespaces_inner_outer_and_escape() {
    let rt = Runtime::new().unwrap();
    let ctx = Context::full(&rt).unwrap();
    ctx.with(|ctx| {
        crate::xml::js_binding::install(&ctx).unwrap();

        let out: String = ctx
            .eval(
                r#"
                const xml = `<feed xmlns="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/elements/1.1/">
                    <entry>
                        <title>Hello <b>World</b><![CDATA[ !]]></title>
                        <dc:creator>Alice</dc:creator>
                        <link rel="alternate" href="/c/1" />
                        <note data-x="a>b">inner<![CDATA[</b>]]>end</note>
                        <empty/>
                    </entry>
                </feed>`;
                const root = BreezeXml.parseRoot(xml);
                const entry = root.child("entry");
                const title = entry.child("title");
                const creator = entry.find("creator", "http://purl.org/dc/elements/1.1/");
                const note = entry.child("note");
                const empty = entry.child("empty");

                const escaped = BreezeXml.escape(`<a href="x">'&'</a>`);
                const unescaped = BreezeXml.unescape(escaped + " &#65; &#x42; &unknown;");

                JSON.stringify({
                    titleText: title.text,
                    titleOwnText: title.ownText,
                    creatorText: entry.childText("creator", "http://purl.org/dc/elements/1.1/"),
                    creatorNs: creator.namespace,
                    creatorPrefix: entry.lookupPrefix("http://purl.org/dc/elements/1.1/"),
                    defaultNs: entry.lookupNamespaceUri(),
                    linkHref: entry.childAttr("link", "href"),
                    noteInner: note.innerXml,
                    noteOuter: note.outerXml,
                    emptyInner: empty.innerXml,
                    hasRel: entry.child("link").hasAttr("rel"),
                    attrNames: entry.child("link").attrList.map(a => a.name),
                    escaped,
                    unescaped,
                    nsCount: entry.namespaces.length,
                });
                "#,
            )
            .unwrap_or_else(|e| {
                let exc = ctx.catch();
                panic!("JS eval failed: {e:?} caught={exc:?} str={}", exc.as_object().and_then(|o| o.get::<_, String>("message").ok()).unwrap_or_default());
            });

        let v: serde_json::Value = serde_json::from_str(&out).unwrap();
        assert_eq!(v["titleText"], "Hello World !");
        assert_eq!(v["titleOwnText"], "Hello  !");
        assert_eq!(v["creatorText"], "Alice");
        assert_eq!(v["creatorNs"], "http://purl.org/dc/elements/1.1/");
        assert_eq!(v["creatorPrefix"], "dc");
        assert_eq!(v["defaultNs"], "http://www.w3.org/2005/Atom");
        assert_eq!(v["linkHref"], "/c/1");
        assert_eq!(v["noteInner"], "inner<![CDATA[</b>]]>end");
        assert_eq!(v["noteOuter"], r#"<note data-x="a>b">inner<![CDATA[</b>]]>end</note>"#);
        assert_eq!(v["emptyInner"], "");
        assert_eq!(v["hasRel"], true);
        assert_eq!(v["attrNames"], serde_json::json!(["rel", "href"]));
        assert_eq!(v["escaped"], "&lt;a href=&quot;x&quot;&gt;&apos;&amp;&apos;&lt;/a&gt;");
        assert_eq!(v["unescaped"], r#"<a href="x">'&'</a> A B &unknown;"#);
        assert!(v["nsCount"].as_u64().unwrap() >= 2);
    });
}

#[test]
fn xml_error_handling_and_dtd_disabled_by_default() {
    let rt = Runtime::new().unwrap();
    let ctx = Context::full(&rt).unwrap();
    ctx.with(|ctx| {
        crate::xml::js_binding::install(&ctx).unwrap();

        let dtd_err: bool = ctx
            .eval(
                r#"
                (() => {
                    try {
                        BreezeXml.parse(`<!DOCTYPE root [<!ENTITY a "x">]><root>&a;</root>`);
                        return false;
                    } catch (e) {
                        return String(e).includes("XML parse error");
                    }
                })()
                "#,
            )
            .unwrap_or_else(|e| {
                let exc = ctx.catch();
                panic!(
                    "JS eval failed: {e:?} caught={exc:?} str={}",
                    exc.as_object()
                        .and_then(|o| o.get::<_, String>("message").ok())
                        .unwrap_or_default()
                );
            });
        assert!(dtd_err, "DTD should be rejected by default");

        let bad_xml: bool = ctx
            .eval(
                r#"
                (() => {
                    try {
                        BreezeXml.parse(`<root><unclosed></root>`);
                        return false;
                    } catch (e) {
                        return String(e).includes("XML parse error");
                    }
                })()
                "#,
            )
            .unwrap_or_else(|e| {
                let exc = ctx.catch();
                panic!(
                    "JS eval failed: {e:?} caught={exc:?} str={}",
                    exc.as_object()
                        .and_then(|o| o.get::<_, String>("message").ok())
                        .unwrap_or_default()
                );
            });
        assert!(bad_xml, "malformed XML should throw");

        let bad_path: bool = ctx
            .eval(
                r#"
                (() => {
                    const doc = BreezeXml.parse(`<root><a/></root>`);
                    try {
                        doc.findPath("a[invalid]");
                        return false;
                    } catch (e) {
                        return String(e).includes("invalid XML path");
                    }
                })()
                "#,
            )
            .unwrap_or_else(|e| {
                let exc = ctx.catch();
                panic!(
                    "JS eval failed: {e:?} caught={exc:?} str={}",
                    exc.as_object()
                        .and_then(|o| o.get::<_, String>("message").ok())
                        .unwrap_or_default()
                );
            });
        assert!(bad_path, "invalid path predicate should throw");
    });
}

#[test]
fn async_runtime_has_breeze_xml() {
    let script = r#"
        (async () => {
            const doc = BreezeXml.parse('<root><book id="1">三体</book></root>');
            const b = doc.find('book');
            return JSON.stringify({ id: b.attr('id'), text: b.text });
        })()
    "#;
    let out = run_async_script(script).expect("async xml script failed");
    assert!(out.contains("\"id\":\"1\""), "out: {out}");
    assert!(out.contains("\"text\":\"三体\""), "out: {out}");
}
