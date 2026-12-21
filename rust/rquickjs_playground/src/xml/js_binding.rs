//! rquickjs bindings for the `roxmltree`-backed XML API (`BreezeXml`).

use super::{XmlDocument, XmlNode, XmlParseOptions, escape_xml, unescape_xml};
use rquickjs::{
    Array, Class, Ctx, Exception, Function, JsLifetime, Object, Result as JsResult, Value,
    class::Trace, function::Opt,
};

fn throw_xml_err<'js>(ctx: &Ctx<'js>, err: impl std::fmt::Display) -> rquickjs::Error {
    Exception::throw_message(ctx, &err.to_string())
}

fn parse_options_from_value<'js>(
    ctx: &Ctx<'js>,
    val: Option<Value<'js>>,
) -> JsResult<XmlParseOptions> {
    let mut opts = XmlParseOptions::default();
    let Some(val) = val else {
        return Ok(opts);
    };
    if val.is_undefined() || val.is_null() {
        return Ok(opts);
    }
    let Some(obj) = val.as_object() else {
        return Err(Exception::throw_type(
            ctx,
            "BreezeXml parse options must be an object",
        ));
    };
    if let Ok(Some(allow_dtd)) = obj.get::<_, Option<bool>>("allowDtd") {
        opts.allow_dtd = allow_dtd;
    }
    if let Ok(Some(nodes_limit)) = obj.get::<_, Option<f64>>("nodesLimit") {
        if !nodes_limit.is_finite() || nodes_limit < 0.0 || nodes_limit > u32::MAX as f64 {
            return Err(Exception::throw_range(
                ctx,
                "nodesLimit must be a non-negative integer within u32 range",
            ));
        }
        opts.nodes_limit = nodes_limit.floor() as u32;
    }
    Ok(opts)
}

/// Parsed XML document exposed to JavaScript.
#[derive(Clone, Trace, JsLifetime)]
#[rquickjs::class(rename = "XmlDocument", rename_all = "camelCase")]
pub struct JsXmlDocument {
    #[qjs(skip_trace)]
    inner: XmlDocument,
}

#[rquickjs::methods(rename_all = "camelCase")]
impl JsXmlDocument {
    /// Root element node (`<root>`).
    #[qjs(get)]
    pub fn root(&self) -> JsXmlNode {
        JsXmlNode {
            inner: self.inner.root(),
        }
    }

    /// Virtual document node whose children include comments, PIs, and the root element.
    #[qjs(get)]
    pub fn document_node(&self) -> JsXmlNode {
        JsXmlNode {
            inner: self.inner.document_node(),
        }
    }

    /// Original XML source string.
    #[qjs(get)]
    pub fn input(&self) -> String {
        self.inner.input()
    }

    /// Total number of nodes in the document.
    #[qjs(get)]
    pub fn node_count(&self) -> usize {
        self.inner.node_count()
    }

    /// Find element by `id` attribute.
    pub fn get_element_by_id(&self, id: String) -> Option<JsXmlNode> {
        self.inner
            .get_element_by_id(&id)
            .map(|n| JsXmlNode { inner: n })
    }

    /// Find first element matching `tag` (and optional `namespace`) in the document.
    pub fn find(&self, tag: String, namespace: Opt<Option<String>>) -> Option<JsXmlNode> {
        let ns = namespace.0.flatten();
        self.inner
            .find(&tag, ns.as_deref())
            .map(|n| JsXmlNode { inner: n })
    }

    /// Find all elements matching `tag` (and optional `namespace`) in the document.
    pub fn find_all(&self, tag: String, namespace: Opt<Option<String>>) -> Vec<JsXmlNode> {
        let ns = namespace.0.flatten();
        self.inner
            .find_all(&tag, ns.as_deref())
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// Find first element matching a lightweight path expression.
    pub fn find_path<'js>(&self, ctx: Ctx<'js>, path: String) -> JsResult<Option<JsXmlNode>> {
        self.inner
            .find_path(&path)
            .map(|opt| opt.map(|n| JsXmlNode { inner: n }))
            .map_err(|e| throw_xml_err(&ctx, e))
    }

    /// Find all elements matching a lightweight path expression.
    pub fn find_all_path<'js>(&self, ctx: Ctx<'js>, path: String) -> JsResult<Vec<JsXmlNode>> {
        self.inner
            .find_all_path(&path)
            .map(|list| list.into_iter().map(|n| JsXmlNode { inner: n }).collect())
            .map_err(|e| throw_xml_err(&ctx, e))
    }

    /// Return the full XML source string.
    #[qjs(rename = "toString")]
    pub fn to_js_string(&self) -> String {
        self.inner.input()
    }
}

/// Read-only XML node handle exposed to JavaScript.
#[derive(Clone, Trace, JsLifetime)]
#[rquickjs::class(rename = "XmlNode", rename_all = "camelCase")]
pub struct JsXmlNode {
    #[qjs(skip_trace)]
    inner: XmlNode,
}

#[rquickjs::methods(rename_all = "camelCase")]
impl JsXmlNode {
    /// Numeric node ID unique within the same document.
    #[qjs(get)]
    pub fn id(&self) -> u32 {
        self.inner.id()
    }

    /// Return `true` if both handles point to the exact same node in the same document.
    pub fn equals(&self, other: &JsXmlNode) -> bool {
        self.inner.equals(&other.inner)
    }

    /// Node kind: `"root" | "element" | "pi" | "comment" | "text"`.
    #[qjs(get)]
    pub fn node_type(&self) -> String {
        self.inner.node_type().as_str().to_string()
    }

    #[qjs(get)]
    pub fn is_root(&self) -> bool {
        self.inner.is_root()
    }

    #[qjs(get)]
    pub fn is_element(&self) -> bool {
        self.inner.is_element()
    }

    #[qjs(get)]
    pub fn is_text(&self) -> bool {
        self.inner.is_text()
    }

    #[qjs(get)]
    pub fn is_comment(&self) -> bool {
        self.inner.is_comment()
    }

    #[qjs(get)]
    pub fn is_pi(&self) -> bool {
        self.inner.is_pi()
    }

    /// Source position `{ row, col, byteStart, byteEnd }` (1-based row/col).
    #[qjs(get)]
    pub fn position<'js>(&self, ctx: Ctx<'js>) -> JsResult<Object<'js>> {
        let pos = self.inner.position();
        let obj = Object::new(ctx)?;
        obj.set("row", pos.row)?;
        obj.set("col", pos.col)?;
        obj.set("byteStart", pos.byte_start)?;
        obj.set("byteEnd", pos.byte_end)?;
        Ok(obj)
    }

    /// Local tag name (`""` for non-element nodes).
    #[qjs(get)]
    pub fn tag(&self) -> String {
        self.inner.tag()
    }

    /// Namespace URI of this element, if any.
    #[qjs(get)]
    pub fn namespace(&self) -> Option<String> {
        self.inner.namespace()
    }

    /// Check whether this element matches `name` (and optional `namespace`).
    pub fn has_tag_name(&self, name: String, namespace: Opt<Option<String>>) -> bool {
        let ns = namespace.0.flatten();
        self.inner.has_tag_name(&name, ns.as_deref())
    }

    /// Resolve a namespace URI in scope for `prefix` (omit or pass `undefined` for default).
    pub fn lookup_namespace_uri(&self, prefix: Opt<Option<String>>) -> Option<String> {
        let p = prefix.0.flatten();
        self.inner.lookup_namespace_uri(p.as_deref())
    }

    /// Resolve a prefix in scope for namespace `uri`.
    pub fn lookup_prefix(&self, uri: String) -> Option<String> {
        self.inner.lookup_prefix(&uri)
    }

    /// Namespaces visible on this element as `Array<{ name?: string, uri: string }>`.
    #[qjs(get)]
    pub fn namespaces<'js>(&self, ctx: Ctx<'js>) -> JsResult<Array<'js>> {
        let arr = Array::new(ctx.clone())?;
        for (i, ns) in self.inner.namespaces().into_iter().enumerate() {
            let obj = Object::new(ctx.clone())?;
            if let Some(name) = ns.name {
                obj.set("name", name)?;
            }
            obj.set("uri", ns.uri)?;
            arr.set(i, obj)?;
        }
        Ok(arr)
    }

    /// Processing instruction details `{ target, value? }`, or `undefined` for non-PI nodes.
    #[qjs(get)]
    pub fn pi<'js>(&self, ctx: Ctx<'js>) -> JsResult<Option<Object<'js>>> {
        let Some(pi) = self.inner.pi() else {
            return Ok(None);
        };
        let obj = Object::new(ctx)?;
        obj.set("target", pi.target)?;
        if let Some(value) = pi.value {
            obj.set("value", value)?;
        }
        Ok(Some(obj))
    }

    /// Concatenated descendant text (including CDATA), trimmed.
    #[qjs(get)]
    pub fn text(&self) -> String {
        self.inner.text()
    }

    /// Concatenated descendant text (including CDATA), untrimmed.
    #[qjs(get)]
    pub fn raw_text(&self) -> String {
        self.inner.raw_text()
    }

    /// Concatenated direct child text (including CDATA), trimmed.
    #[qjs(get)]
    pub fn own_text(&self) -> String {
        self.inner.own_text()
    }

    /// Concatenated direct child text (including CDATA), untrimmed.
    #[qjs(get)]
    pub fn raw_own_text(&self) -> String {
        self.inner.raw_own_text()
    }

    /// Shorthand: trimmed text of the first direct child element matching `tag`.
    pub fn child_text(&self, tag: String, namespace: Opt<Option<String>>) -> Option<String> {
        let ns = namespace.0.flatten();
        self.inner.child_text(&tag, ns.as_deref())
    }

    /// Shorthand: attribute value of the first direct child element matching `tag`.
    pub fn child_attr(
        &self,
        tag: String,
        attr_name: String,
        namespace: Opt<Option<String>>,
    ) -> Option<String> {
        let ns = namespace.0.flatten();
        self.inner.child_attr(&tag, &attr_name, ns.as_deref())
    }

    /// Slice of original XML covering this node.
    #[qjs(get)]
    pub fn outer_xml(&self) -> String {
        self.inner.outer_xml()
    }

    /// Slice of original XML strictly inside this element's tags.
    #[qjs(get)]
    pub fn inner_xml(&self) -> String {
        self.inner.inner_xml()
    }

    /// Read a single attribute value (with optional namespace URI).
    pub fn attr(&self, name: String, namespace: Opt<Option<String>>) -> Option<String> {
        let ns = namespace.0.flatten();
        self.inner.attr(&name, ns.as_deref())
    }

    /// Check if an attribute exists (with optional namespace URI).
    pub fn has_attr(&self, name: String, namespace: Opt<Option<String>>) -> bool {
        let ns = namespace.0.flatten();
        self.inner.has_attr(&name, ns.as_deref())
    }

    /// Plain object map of all attributes (`name -> value`).
    #[qjs(get)]
    pub fn attrs<'js>(&self, ctx: Ctx<'js>) -> JsResult<Object<'js>> {
        let obj = Object::new(ctx)?;
        for a in self.inner.attr_list() {
            obj.set(a.name, a.value)?;
        }
        Ok(obj)
    }

    /// Ordered attribute array `Array<{ name, namespace?, value }>`.
    #[qjs(get)]
    pub fn attr_list<'js>(&self, ctx: Ctx<'js>) -> JsResult<Array<'js>> {
        let arr = Array::new(ctx.clone())?;
        for (i, a) in self.inner.attr_list().into_iter().enumerate() {
            let obj = Object::new(ctx.clone())?;
            obj.set("name", a.name)?;
            if let Some(ns) = a.namespace {
                obj.set("namespace", ns)?;
            }
            obj.set("value", a.value)?;
            arr.set(i, obj)?;
        }
        Ok(arr)
    }

    /// Parent element, or `undefined`.
    #[qjs(get)]
    pub fn parent(&self) -> Option<JsXmlNode> {
        self.inner.parent().map(|n| JsXmlNode { inner: n })
    }

    /// Parent node (may be the virtual document root node), or `undefined`.
    #[qjs(get)]
    pub fn parent_node(&self) -> Option<JsXmlNode> {
        self.inner.parent_node().map(|n| JsXmlNode { inner: n })
    }

    /// Ancestor elements from nearest parent up to the root element.
    #[qjs(get)]
    pub fn ancestors(&self) -> Vec<JsXmlNode> {
        self.inner
            .ancestors()
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// Direct child elements.
    #[qjs(get)]
    pub fn children(&self) -> Vec<JsXmlNode> {
        self.inner
            .children()
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// All direct child nodes (elements, text, comments, PIs).
    #[qjs(get)]
    pub fn child_nodes(&self) -> Vec<JsXmlNode> {
        self.inner
            .child_nodes()
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// Whether this node has any direct child element.
    #[qjs(get)]
    pub fn has_children(&self) -> bool {
        self.inner.has_children()
    }

    #[qjs(get)]
    pub fn first_child(&self) -> Option<JsXmlNode> {
        self.inner.first_child().map(|n| JsXmlNode { inner: n })
    }

    #[qjs(get)]
    pub fn last_child(&self) -> Option<JsXmlNode> {
        self.inner.last_child().map(|n| JsXmlNode { inner: n })
    }

    #[qjs(get)]
    pub fn prev_sibling(&self) -> Option<JsXmlNode> {
        self.inner.prev_sibling().map(|n| JsXmlNode { inner: n })
    }

    #[qjs(get)]
    pub fn next_sibling(&self) -> Option<JsXmlNode> {
        self.inner.next_sibling().map(|n| JsXmlNode { inner: n })
    }

    #[qjs(get)]
    pub fn prev_sibling_node(&self) -> Option<JsXmlNode> {
        self.inner
            .prev_sibling_node()
            .map(|n| JsXmlNode { inner: n })
    }

    #[qjs(get)]
    pub fn next_sibling_node(&self) -> Option<JsXmlNode> {
        self.inner
            .next_sibling_node()
            .map(|n| JsXmlNode { inner: n })
    }

    #[qjs(get)]
    pub fn siblings(&self) -> Vec<JsXmlNode> {
        self.inner
            .siblings()
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// 0-based index among parent's child elements, or `-1`.
    #[qjs(get)]
    pub fn index(&self) -> i32 {
        self.inner.index()
    }

    #[qjs(get)]
    pub fn descendants(&self) -> Vec<JsXmlNode> {
        self.inner
            .descendants()
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    #[qjs(get)]
    pub fn descendant_nodes(&self) -> Vec<JsXmlNode> {
        self.inner
            .descendant_nodes()
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// First direct child element matching `tag` (and optional `namespace`).
    pub fn child(&self, tag: String, namespace: Opt<Option<String>>) -> Option<JsXmlNode> {
        let ns = namespace.0.flatten();
        self.inner
            .child(&tag, ns.as_deref())
            .map(|n| JsXmlNode { inner: n })
    }

    /// All direct child elements matching `tag` (and optional `namespace`).
    pub fn children_by_tag(&self, tag: String, namespace: Opt<Option<String>>) -> Vec<JsXmlNode> {
        let ns = namespace.0.flatten();
        self.inner
            .children_by_tag(&tag, ns.as_deref())
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// First descendant element matching `tag` (and optional `namespace`), excluding self.
    pub fn find(&self, tag: String, namespace: Opt<Option<String>>) -> Option<JsXmlNode> {
        let ns = namespace.0.flatten();
        self.inner
            .find(&tag, ns.as_deref())
            .map(|n| JsXmlNode { inner: n })
    }

    /// All descendant elements matching `tag` (and optional `namespace`), excluding self.
    pub fn find_all(&self, tag: String, namespace: Opt<Option<String>>) -> Vec<JsXmlNode> {
        let ns = namespace.0.flatten();
        self.inner
            .find_all(&tag, ns.as_deref())
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// First descendant element with attribute `name` (optionally equal to `value`).
    pub fn find_by_attr(
        &self,
        name: String,
        value: Opt<Option<String>>,
        namespace: Opt<Option<String>>,
    ) -> Option<JsXmlNode> {
        let val = value.0.flatten();
        let ns = namespace.0.flatten();
        self.inner
            .find_by_attr(&name, val.as_deref(), ns.as_deref())
            .map(|n| JsXmlNode { inner: n })
    }

    /// All descendant elements with attribute `name` (optionally equal to `value`).
    pub fn find_all_by_attr(
        &self,
        name: String,
        value: Opt<Option<String>>,
        namespace: Opt<Option<String>>,
    ) -> Vec<JsXmlNode> {
        let val = value.0.flatten();
        let ns = namespace.0.flatten();
        self.inner
            .find_all_by_attr(&name, val.as_deref(), ns.as_deref())
            .into_iter()
            .map(|n| JsXmlNode { inner: n })
            .collect()
    }

    /// Closest ancestor element (including self) matching `tag`.
    pub fn closest(&self, tag: String, namespace: Opt<Option<String>>) -> Option<JsXmlNode> {
        let ns = namespace.0.flatten();
        self.inner
            .closest(&tag, ns.as_deref())
            .map(|n| JsXmlNode { inner: n })
    }

    /// First element matching a lightweight path relative to this node.
    pub fn find_path<'js>(&self, ctx: Ctx<'js>, path: String) -> JsResult<Option<JsXmlNode>> {
        self.inner
            .find_path(&path)
            .map(|opt| opt.map(|n| JsXmlNode { inner: n }))
            .map_err(|e| throw_xml_err(&ctx, e))
    }

    /// All elements matching a lightweight path relative to this node.
    pub fn find_all_path<'js>(&self, ctx: Ctx<'js>, path: String) -> JsResult<Vec<JsXmlNode>> {
        self.inner
            .find_all_path(&path)
            .map(|list| list.into_iter().map(|n| JsXmlNode { inner: n }).collect())
            .map_err(|e| throw_xml_err(&ctx, e))
    }

    /// Return the original XML slice for this node.
    #[qjs(rename = "toString")]
    pub fn to_js_string(&self) -> String {
        self.inner.outer_xml()
    }
}

/// Install `BreezeXml` into the given QuickJS context.
pub fn install<'js>(ctx: &Ctx<'js>) -> JsResult<()> {
    fn parse_fn<'js>(
        ctx: Ctx<'js>,
        xml: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<JsXmlDocument> {
        let opts = parse_options_from_value(&ctx, options.0)?;
        let inner =
            XmlDocument::parse_with_options(xml, opts).map_err(|e| throw_xml_err(&ctx, e))?;
        Ok(JsXmlDocument { inner })
    }

    fn parse_root_fn<'js>(
        ctx: Ctx<'js>,
        xml: String,
        options: Opt<Value<'js>>,
    ) -> JsResult<JsXmlNode> {
        let opts = parse_options_from_value(&ctx, options.0)?;
        let doc = XmlDocument::parse_with_options(xml, opts).map_err(|e| throw_xml_err(&ctx, e))?;
        Ok(JsXmlNode { inner: doc.root() })
    }

    let globals = ctx.globals();

    Class::<JsXmlDocument>::define(&globals)?;
    Class::<JsXmlNode>::define(&globals)?;

    let breeze_xml = Object::new(ctx.clone())?;
    breeze_xml.set("parse", Function::new(ctx.clone(), parse_fn)?)?;
    breeze_xml.set("parseRoot", Function::new(ctx.clone(), parse_root_fn)?)?;
    breeze_xml.set(
        "escape",
        Function::new(ctx.clone(), |text: String| -> String { escape_xml(&text) })?,
    )?;
    breeze_xml.set(
        "unescape",
        Function::new(ctx.clone(), |text: String| -> String {
            unescape_xml(&text)
        })?,
    )?;

    globals.set("BreezeXml", breeze_xml)?;
    Ok(())
}
