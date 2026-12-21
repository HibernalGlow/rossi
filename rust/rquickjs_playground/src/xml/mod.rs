//! Rust-backed read-only XML API powered by `roxmltree`.
//!
//! Provides a self-contained, `Send + Sync` document handle (`Arc<OwnedDoc>`)
//! so it works seamlessly in both single-threaded `Runtime` and multi-threaded
//! `AsyncRuntime` instances inside QuickJS.

use anyhow::{Result, anyhow};
use ouroboros::self_referencing;
use std::collections::HashSet;
use std::sync::Arc;

pub mod js_binding;

/// Self-referencing container binding the raw XML string and the parsed
/// `roxmltree::Document` that borrows from it.
#[self_referencing]
struct OwnedDoc {
    xml: String,
    #[borrows(xml)]
    #[covariant]
    doc: roxmltree::Document<'this>,
}

/// Options controlling XML parsing behavior.
#[derive(Debug, Clone, Copy)]
pub struct XmlParseOptions {
    /// Allow DTD parsing (`<!DOCTYPE ...>`). Defaults to `false` to prevent
    /// billion-laughs / entity expansion attacks on untrusted XML.
    pub allow_dtd: bool,
    /// Maximum number of nodes allowed in the document.
    pub nodes_limit: u32,
}

impl Default for XmlParseOptions {
    fn default() -> Self {
        Self {
            allow_dtd: false,
            nodes_limit: u32::MAX,
        }
    }
}

/// Node kind mirrored to JS as lowercase strings.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum XmlNodeKind {
    Root,
    Element,
    Pi,
    Comment,
    Text,
}

impl XmlNodeKind {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Root => "root",
            Self::Element => "element",
            Self::Pi => "pi",
            Self::Comment => "comment",
            Self::Text => "text",
        }
    }
}

/// 1-based line/column position plus UTF-8 byte range inside the source XML.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct XmlNodePosition {
    pub row: u32,
    pub col: u32,
    pub byte_start: usize,
    pub byte_end: usize,
}

/// Single attribute entry preserving namespace information and order.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct XmlAttr {
    pub name: String,
    pub namespace: Option<String>,
    pub value: String,
}

/// Single XML namespace declaration (`xmlns` or `xmlns:prefix`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct XmlNamespace {
    pub name: Option<String>,
    pub uri: String,
}

/// Processing instruction payload (`<?target value?>`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct XmlPi {
    pub target: String,
    pub value: Option<String>,
}

/// A parsed XML document.
#[derive(Clone)]
pub struct XmlDocument {
    doc: Arc<OwnedDoc>,
}

impl XmlDocument {
    /// Parse an XML string with default safe options (`allow_dtd = false`).
    pub fn parse(xml: String) -> Result<Self> {
        Self::parse_with_options(xml, XmlParseOptions::default())
    }

    /// Parse an XML string with explicit options.
    pub fn parse_with_options(xml: String, options: XmlParseOptions) -> Result<Self> {
        let owned = OwnedDocTryBuilder {
            xml,
            doc_builder: |xml_ref| {
                let rox_opts = roxmltree::ParsingOptions {
                    allow_dtd: options.allow_dtd,
                    nodes_limit: options.nodes_limit,
                    ..Default::default()
                };
                roxmltree::Document::parse_with_options(xml_ref, rox_opts)
            },
        }
        .try_build()
        .map_err(|err| anyhow!("XML parse error: {err}"))?;

        Ok(Self {
            doc: Arc::new(owned),
        })
    }

    /// Return the root element node (`<root>`).
    pub fn root(&self) -> XmlNode {
        let id = self.doc.with_doc(|doc| doc.root_element().id());
        XmlNode {
            doc: Arc::clone(&self.doc),
            id,
        }
    }

    /// Return the virtual document node whose children include XML comments,
    /// processing instructions, and the root element.
    pub fn document_node(&self) -> XmlNode {
        let id = self.doc.with_doc(|doc| doc.root().id());
        XmlNode {
            doc: Arc::clone(&self.doc),
            id,
        }
    }

    /// Return the original XML source text.
    pub fn input(&self) -> String {
        self.doc.borrow_xml().clone()
    }

    /// Return total node count in the document (including root, text, comments, PIs).
    pub fn node_count(&self) -> usize {
        self.doc.with_doc(|doc| doc.descendants().count())
    }

    /// Find an element by its `id` or `xml:id` attribute.
    pub fn get_element_by_id(&self, id: &str) -> Option<XmlNode> {
        const XML_NS: &str = "http://www.w3.org/XML/1998/namespace";
        self.doc.with_doc(|doc| {
            doc.root_element()
                .descendants()
                .find(|n| {
                    n.is_element()
                        && (n.attribute("id") == Some(id)
                            || n.attribute((XML_NS, "id")) == Some(id))
                })
                .map(|n| self.wrap(n.id()))
        })
    }

    /// Find the first element matching `tag` (and optional `namespace`) anywhere
    /// in the document, including the root element.
    pub fn find(&self, tag: &str, namespace: Option<&str>) -> Option<XmlNode> {
        self.doc.with_doc(|doc| {
            doc.root_element()
                .descendants()
                .find(|d| d.is_element() && matches_tag(d, tag, namespace))
                .map(|d| self.wrap(d.id()))
        })
    }

    /// Find all elements matching `tag` (and optional `namespace`) anywhere
    /// in the document, including the root element.
    pub fn find_all(&self, tag: &str, namespace: Option<&str>) -> Vec<XmlNode> {
        self.doc.with_doc(|doc| {
            doc.root_element()
                .descendants()
                .filter(|d| d.is_element() && matches_tag(d, tag, namespace))
                .map(|d| self.wrap(d.id()))
                .collect()
        })
    }

    /// Find the first element matching a lightweight path expression against the document.
    pub fn find_path(&self, path: &str) -> Result<Option<XmlNode>> {
        Ok(self.find_all_path(path)?.into_iter().next())
    }

    /// Find all elements matching a lightweight path expression against the document.
    pub fn find_all_path(&self, path: &str) -> Result<Vec<XmlNode>> {
        let steps = parse_path(path)?;
        self.doc.with_doc(|doc| {
            let ids = eval_path(doc.root(), &steps.steps);
            Ok(ids.into_iter().map(|id| self.wrap(id)).collect())
        })
    }

    fn wrap(&self, id: roxmltree::NodeId) -> XmlNode {
        XmlNode {
            doc: Arc::clone(&self.doc),
            id,
        }
    }
}

/// A lightweight, read-only handle to a node inside an `XmlDocument`.
#[derive(Clone)]
pub struct XmlNode {
    doc: Arc<OwnedDoc>,
    id: roxmltree::NodeId,
}

impl XmlNode {
    /// Internal helper: borrow the underlying `roxmltree::Node`.
    fn with_node<F, R>(&self, f: F) -> R
    where
        F: FnOnce(roxmltree::Node<'_, '_>) -> R,
    {
        self.doc.with_doc(|doc| {
            let node = doc.get_node(self.id).expect("valid node id");
            f(node)
        })
    }

    fn wrap(&self, id: roxmltree::NodeId) -> Self {
        Self {
            doc: Arc::clone(&self.doc),
            id,
        }
    }

    /// Numeric node identifier unique within the same document.
    pub fn id(&self) -> u32 {
        self.id.get()
    }

    /// Check whether two handles refer to the exact same node in the same document.
    pub fn equals(&self, other: &XmlNode) -> bool {
        Arc::ptr_eq(&self.doc, &other.doc) && self.id == other.id
    }

    /// Node type.
    pub fn node_type(&self) -> XmlNodeKind {
        self.with_node(|n| match n.node_type() {
            roxmltree::NodeType::Root => XmlNodeKind::Root,
            roxmltree::NodeType::Element => XmlNodeKind::Element,
            roxmltree::NodeType::PI => XmlNodeKind::Pi,
            roxmltree::NodeType::Comment => XmlNodeKind::Comment,
            roxmltree::NodeType::Text => XmlNodeKind::Text,
        })
    }

    pub fn is_root(&self) -> bool {
        self.with_node(|n| n.is_root())
    }

    pub fn is_element(&self) -> bool {
        self.with_node(|n| n.is_element())
    }

    pub fn is_text(&self) -> bool {
        self.with_node(|n| n.is_text())
    }

    pub fn is_comment(&self) -> bool {
        self.with_node(|n| n.is_comment())
    }

    pub fn is_pi(&self) -> bool {
        self.with_node(|n| n.is_pi())
    }

    /// Source position (1-based row/col and UTF-8 byte range).
    pub fn position(&self) -> XmlNodePosition {
        self.doc.with_doc(|doc| {
            let node = doc.get_node(self.id).expect("valid node id");
            let range = node.range();
            let pos = doc.text_pos_at(range.start);
            XmlNodePosition {
                row: pos.row,
                col: pos.col,
                byte_start: range.start,
                byte_end: range.end,
            }
        })
    }

    /// Local tag name (empty string for non-element nodes).
    pub fn tag(&self) -> String {
        self.with_node(|n| {
            if n.is_element() {
                n.tag_name().name().to_string()
            } else {
                String::new()
            }
        })
    }

    /// Namespace URI of this element, if any.
    pub fn namespace(&self) -> Option<String> {
        self.with_node(|n| {
            if n.is_element() {
                n.tag_name().namespace().map(str::to_string)
            } else {
                None
            }
        })
    }

    /// Check whether this element matches `name` (and optional `namespace`).
    pub fn has_tag_name(&self, name: &str, namespace: Option<&str>) -> bool {
        self.with_node(|n| n.is_element() && matches_tag(&n, name, namespace))
    }

    /// Resolve a namespace URI in scope for the given prefix (`None` for default namespace).
    pub fn lookup_namespace_uri(&self, prefix: Option<&str>) -> Option<String> {
        self.with_node(|n| n.lookup_namespace_uri(prefix).map(str::to_string))
    }

    /// Resolve a namespace prefix in scope for the given URI.
    pub fn lookup_prefix(&self, uri: &str) -> Option<String> {
        self.with_node(|n| n.lookup_prefix(uri).map(str::to_string))
    }

    /// Namespaces visible on this element (declared on itself or ancestors).
    pub fn namespaces(&self) -> Vec<XmlNamespace> {
        self.with_node(|n| {
            n.namespaces()
                .map(|ns| XmlNamespace {
                    name: ns.name().map(str::to_string),
                    uri: ns.uri().to_string(),
                })
                .collect()
        })
    }

    /// Processing instruction details for PI nodes.
    pub fn pi(&self) -> Option<XmlPi> {
        self.with_node(|n| {
            n.pi().map(|pi| XmlPi {
                target: pi.target.to_string(),
                value: pi.value.map(str::to_string),
            })
        })
    }

    /// Concatenated text of all descendant text nodes (including CDATA), trimmed.
    /// For text nodes, returns their own trimmed text.
    pub fn text(&self) -> String {
        self.raw_text().trim().to_string()
    }

    /// Concatenated text of all descendant text nodes (including CDATA), untrimmed.
    pub fn raw_text(&self) -> String {
        self.with_node(|n| {
            if n.is_text() {
                return n.text().unwrap_or("").to_string();
            }
            let mut out = String::new();
            for d in n.descendants() {
                if d.is_text() {
                    if let Some(t) = d.text() {
                        out.push_str(t);
                    }
                }
            }
            out
        })
    }

    /// Concatenated direct child text nodes only (including CDATA), trimmed.
    /// For text nodes, returns their own trimmed text.
    pub fn own_text(&self) -> String {
        self.raw_own_text().trim().to_string()
    }

    /// Concatenated direct child text nodes only (including CDATA), untrimmed.
    pub fn raw_own_text(&self) -> String {
        self.with_node(|n| {
            if n.is_text() {
                return n.text().unwrap_or("").to_string();
            }
            let mut out = String::new();
            for child in n.children() {
                if child.is_text() {
                    if let Some(t) = child.text() {
                        out.push_str(t);
                    }
                }
            }
            out
        })
    }

    /// Shorthand: trimmed text of the first direct child element matching `tag`.
    pub fn child_text(&self, tag: &str, namespace: Option<&str>) -> Option<String> {
        self.child(tag, namespace).map(|c| c.text())
    }

    /// Shorthand: attribute value of the first direct child element matching `tag`.
    pub fn child_attr(
        &self,
        tag: &str,
        attr_name: &str,
        namespace: Option<&str>,
    ) -> Option<String> {
        self.child(tag, namespace)?.attr(attr_name, None)
    }

    /// Zero-copy slice of the original XML covering this node.
    pub fn outer_xml(&self) -> String {
        let raw = self.doc.borrow_xml();
        self.with_node(|n| raw[n.range()].to_string())
    }

    /// Slice of the original XML strictly inside this element's opening and closing tags.
    /// Returns `""` for self-closing elements, text, comments, and PIs.
    /// For the virtual document node, returns the entire XML input.
    pub fn inner_xml(&self) -> String {
        let raw = self.doc.borrow_xml();
        self.with_node(|n| {
            if n.is_root() {
                return raw.clone();
            }
            if !n.is_element() {
                return String::new();
            }
            let range = n.range();
            let slice = &raw[range.clone()];
            if slice.ends_with("/>") {
                return String::new();
            }
            let Some(open_rel_end) = find_opening_tag_end(slice) else {
                return String::new();
            };
            let inner_start = range.start + open_rel_end + 1;
            let search_from = n
                .last_child()
                .map(|c| c.range().end.max(inner_start))
                .unwrap_or(inner_start);
            if search_from > range.end {
                return String::new();
            }
            let tail = &raw[search_from..range.end];
            let Some(close_rel) = tail.rfind("</") else {
                return String::new();
            };
            let inner_end = search_from + close_rel;
            if inner_start <= inner_end {
                raw[inner_start..inner_end].to_string()
            } else {
                String::new()
            }
        })
    }

    /// Get a single attribute value (optionally scoped by namespace URI).
    pub fn attr(&self, name: &str, namespace: Option<&str>) -> Option<String> {
        self.with_node(|n| {
            if let Some(ns) = namespace {
                n.attribute((ns, name)).map(str::to_string)
            } else {
                n.attribute(name).map(str::to_string)
            }
        })
    }

    /// Return `true` if the node has the specified attribute.
    pub fn has_attr(&self, name: &str, namespace: Option<&str>) -> bool {
        self.with_node(|n| {
            if let Some(ns) = namespace {
                n.has_attribute((ns, name))
            } else {
                n.has_attribute(name)
            }
        })
    }

    /// Return all attributes preserving declaration order and namespace URI.
    pub fn attr_list(&self) -> Vec<XmlAttr> {
        self.with_node(|n| {
            n.attributes()
                .map(|a| XmlAttr {
                    name: a.name().to_string(),
                    namespace: a.namespace().map(str::to_string),
                    value: a.value().to_string(),
                })
                .collect()
        })
    }

    /// Return the parent element, if any.
    pub fn parent(&self) -> Option<XmlNode> {
        self.with_node(|n| n.parent_element().map(|p| self.wrap(p.id())))
    }

    /// Return the parent node (may be the virtual document root node).
    pub fn parent_node(&self) -> Option<XmlNode> {
        self.with_node(|n| n.parent().map(|p| self.wrap(p.id())))
    }

    /// Return ancestor elements from nearest parent up to the root element.
    pub fn ancestors(&self) -> Vec<XmlNode> {
        self.with_node(|n| {
            n.ancestors()
                .skip(1)
                .filter(|a| a.is_element())
                .map(|a| self.wrap(a.id()))
                .collect()
        })
    }

    /// Return direct child elements.
    pub fn children(&self) -> Vec<XmlNode> {
        self.with_node(|n| {
            n.children()
                .filter(|c| c.is_element())
                .map(|c| self.wrap(c.id()))
                .collect()
        })
    }

    /// Return all direct child nodes (elements, text, comments, PIs).
    pub fn child_nodes(&self) -> Vec<XmlNode> {
        self.with_node(|n| n.children().map(|c| self.wrap(c.id())).collect())
    }

    /// Return whether this node has any direct child element.
    pub fn has_children(&self) -> bool {
        self.with_node(|n| n.children().any(|c| c.is_element()))
    }

    /// Return the first direct child element.
    pub fn first_child(&self) -> Option<XmlNode> {
        self.with_node(|n| n.first_element_child().map(|c| self.wrap(c.id())))
    }

    /// Return the last direct child element.
    pub fn last_child(&self) -> Option<XmlNode> {
        self.with_node(|n| n.last_element_child().map(|c| self.wrap(c.id())))
    }

    /// Return the previous sibling element.
    pub fn prev_sibling(&self) -> Option<XmlNode> {
        self.with_node(|n| n.prev_sibling_element().map(|s| self.wrap(s.id())))
    }

    /// Return the next sibling element.
    pub fn next_sibling(&self) -> Option<XmlNode> {
        self.with_node(|n| n.next_sibling_element().map(|s| self.wrap(s.id())))
    }

    /// Return the previous sibling node (any node kind).
    pub fn prev_sibling_node(&self) -> Option<XmlNode> {
        self.with_node(|n| n.prev_sibling().map(|s| self.wrap(s.id())))
    }

    /// Return the next sibling node (any node kind).
    pub fn next_sibling_node(&self) -> Option<XmlNode> {
        self.with_node(|n| n.next_sibling().map(|s| self.wrap(s.id())))
    }

    /// Return all other sibling elements under the same parent.
    pub fn siblings(&self) -> Vec<XmlNode> {
        self.with_node(|n| {
            let Some(parent) = n.parent() else {
                return Vec::new();
            };
            parent
                .children()
                .filter(|c| c.is_element() && c.id() != n.id())
                .map(|c| self.wrap(c.id()))
                .collect()
        })
    }

    /// 0-based index of this element among its parent's child elements, or `-1`.
    pub fn index(&self) -> i32 {
        self.with_node(|n| {
            let Some(parent) = n.parent() else {
                return -1;
            };
            parent
                .children()
                .filter(|c| c.is_element())
                .position(|c| c.id() == n.id())
                .map(|i| i as i32)
                .unwrap_or(-1)
        })
    }

    /// Return all descendant elements (excluding self).
    pub fn descendants(&self) -> Vec<XmlNode> {
        self.with_node(|n| {
            n.descendants()
                .skip(1)
                .filter(|d| d.is_element())
                .map(|d| self.wrap(d.id()))
                .collect()
        })
    }

    /// Return all descendant nodes (excluding self).
    pub fn descendant_nodes(&self) -> Vec<XmlNode> {
        self.with_node(|n| n.descendants().skip(1).map(|d| self.wrap(d.id())).collect())
    }

    /// First direct child element matching `tag` (and optional `namespace`).
    pub fn child(&self, tag: &str, namespace: Option<&str>) -> Option<XmlNode> {
        self.with_node(|n| {
            n.children()
                .find(|c| c.is_element() && matches_tag(c, tag, namespace))
                .map(|c| self.wrap(c.id()))
        })
    }

    /// All direct child elements matching `tag` (and optional `namespace`).
    pub fn children_by_tag(&self, tag: &str, namespace: Option<&str>) -> Vec<XmlNode> {
        self.with_node(|n| {
            n.children()
                .filter(|c| c.is_element() && matches_tag(c, tag, namespace))
                .map(|c| self.wrap(c.id()))
                .collect()
        })
    }

    /// First descendant element matching `tag` (and optional `namespace`), excluding self.
    pub fn find(&self, tag: &str, namespace: Option<&str>) -> Option<XmlNode> {
        self.with_node(|n| {
            n.descendants()
                .skip(1)
                .find(|d| d.is_element() && matches_tag(d, tag, namespace))
                .map(|d| self.wrap(d.id()))
        })
    }

    /// All descendant elements matching `tag` (and optional `namespace`), excluding self.
    pub fn find_all(&self, tag: &str, namespace: Option<&str>) -> Vec<XmlNode> {
        self.with_node(|n| {
            n.descendants()
                .skip(1)
                .filter(|d| d.is_element() && matches_tag(d, tag, namespace))
                .map(|d| self.wrap(d.id()))
                .collect()
        })
    }

    /// First descendant element possessing attribute `name` (optionally matching `value`).
    pub fn find_by_attr(
        &self,
        name: &str,
        value: Option<&str>,
        namespace: Option<&str>,
    ) -> Option<XmlNode> {
        self.with_node(|n| {
            n.descendants()
                .skip(1)
                .find(|d| d.is_element() && matches_attr(d, name, value, namespace))
                .map(|d| self.wrap(d.id()))
        })
    }

    /// All descendant elements possessing attribute `name` (optionally matching `value`).
    pub fn find_all_by_attr(
        &self,
        name: &str,
        value: Option<&str>,
        namespace: Option<&str>,
    ) -> Vec<XmlNode> {
        self.with_node(|n| {
            n.descendants()
                .skip(1)
                .filter(|d| d.is_element() && matches_attr(d, name, value, namespace))
                .map(|d| self.wrap(d.id()))
                .collect()
        })
    }

    /// Closest ancestor element (including self) matching `tag` (and optional `namespace`).
    pub fn closest(&self, tag: &str, namespace: Option<&str>) -> Option<XmlNode> {
        self.with_node(|n| {
            n.ancestors()
                .find(|a| a.is_element() && matches_tag(a, tag, namespace))
                .map(|a| self.wrap(a.id()))
        })
    }

    /// Find the first element matching a lightweight path relative to this node
    /// (or from the document root when starting with `/` or `//`).
    pub fn find_path(&self, path: &str) -> Result<Option<XmlNode>> {
        Ok(self.find_all_path(path)?.into_iter().next())
    }

    /// Find all elements matching a lightweight path relative to this node
    /// (or from the document root when starting with `/`).
    pub fn find_all_path(&self, path: &str) -> Result<Vec<XmlNode>> {
        let parsed = parse_path(path)?;
        self.doc.with_doc(|doc| {
            let start = if parsed.absolute {
                doc.root()
            } else {
                doc.get_node(self.id).expect("valid node id")
            };
            let ids = eval_path(start, &parsed.steps);
            Ok(ids.into_iter().map(|id| self.wrap(id)).collect())
        })
    }
}

/// Escape special XML characters (`&`, `<`, `>`, `"`, `'`).
pub fn escape_xml(input: &str) -> String {
    let mut out = String::with_capacity(input.len());
    for ch in input.chars() {
        match ch {
            '&' => out.push_str("&amp;"),
            '<' => out.push_str("&lt;"),
            '>' => out.push_str("&gt;"),
            '"' => out.push_str("&quot;"),
            '\'' => out.push_str("&apos;"),
            _ => out.push(ch),
        }
    }
    out
}

/// Unescape predefined XML entities and numeric character references (`&#...;`, `&#x...;`).
/// Unknown entities are left untouched.
pub fn unescape_xml(input: &str) -> String {
    if !input.contains('&') {
        return input.to_string();
    }
    let mut out = String::with_capacity(input.len());
    let mut rest = input;
    while let Some(amp) = rest.find('&') {
        out.push_str(&rest[..amp]);
        let after_amp = &rest[amp + 1..];
        let Some(semi) = after_amp.find(';') else {
            out.push('&');
            rest = after_amp;
            continue;
        };
        let entity = &after_amp[..semi];
        let decoded = match entity {
            "amp" => Some("&".to_string()),
            "lt" => Some("<".to_string()),
            "gt" => Some(">".to_string()),
            "quot" => Some("\"".to_string()),
            "apos" => Some("'".to_string()),
            s if s.starts_with("#x") || s.starts_with("#X") => u32::from_str_radix(&s[2..], 16)
                .ok()
                .and_then(char::from_u32)
                .map(|c| c.to_string()),
            s if s.starts_with('#') => s[1..]
                .parse::<u32>()
                .ok()
                .and_then(char::from_u32)
                .map(|c| c.to_string()),
            _ => None,
        };
        if let Some(ch) = decoded {
            out.push_str(&ch);
            rest = &after_amp[semi + 1..];
        } else {
            out.push('&');
            rest = after_amp;
        }
    }
    out.push_str(rest);
    out
}

fn matches_tag(node: &roxmltree::Node<'_, '_>, tag: &str, namespace: Option<&str>) -> bool {
    let tag_ok = tag == "*" || node.tag_name().name() == tag;
    if !tag_ok {
        return false;
    }
    match namespace {
        Some(ns) => node.tag_name().namespace() == Some(ns),
        None => true,
    }
}

fn matches_attr(
    node: &roxmltree::Node<'_, '_>,
    name: &str,
    value: Option<&str>,
    namespace: Option<&str>,
) -> bool {
    let actual = if let Some(ns) = namespace {
        node.attribute((ns, name))
    } else {
        node.attribute(name)
    };
    match (actual, value) {
        (Some(_), None) => true,
        (Some(v), Some(expected)) => v == expected,
        (None, _) => false,
    }
}

/// Find the byte index of the closing `>` of the opening tag, ignoring `>` inside quotes.
fn find_opening_tag_end(slice: &str) -> Option<usize> {
    let mut quote: Option<u8> = None;
    for (i, b) in slice.bytes().enumerate() {
        match quote {
            Some(q) => {
                if b == q {
                    quote = None;
                }
            }
            None => match b {
                b'"' | b'\'' => quote = Some(b),
                b'>' => return Some(i),
                _ => {}
            },
        }
    }
    None
}

// ---------------------------------------------------------------------------
// Lightweight path matcher:
//   - "section/book"
//   - "/library/section/book"
//   - "//book"
//   - "section//book[@id=\"101\"]"
//   - "section/*[@active]"
// ---------------------------------------------------------------------------

#[derive(Debug, Clone)]
struct ParsedPath {
    absolute: bool,
    steps: Vec<PathStep>,
}

#[derive(Debug, Clone)]
struct PathStep {
    descendant: bool,
    tag: String,
    predicates: Vec<AttrPredicate>,
}

#[derive(Debug, Clone)]
struct AttrPredicate {
    name: String,
    value: Option<String>,
}

fn parse_path(raw: &str) -> Result<ParsedPath> {
    let trimmed = raw.trim();
    if trimmed.is_empty() {
        return Err(anyhow!("XML path must not be empty"));
    }

    let bytes = trimmed.as_bytes();
    let mut i = 0;
    let absolute = bytes[0] == b'/' && !(bytes.len() > 1 && bytes[1] == b'/');
    let mut steps = Vec::new();

    while i < bytes.len() {
        let mut descendant = false;
        if bytes[i] == b'/' {
            if i + 1 < bytes.len() && bytes[i + 1] == b'/' {
                descendant = true;
                i += 2;
            } else {
                i += 1;
            }
        }
        if i >= bytes.len() {
            return Err(anyhow!("invalid XML path '{raw}': trailing '/'"));
        }
        if bytes[i] == b'/' {
            return Err(anyhow!("invalid XML path '{raw}': unexpected '/'"));
        }

        // Read tag name until '/', '[', or end.
        let tag_start = i;
        while i < bytes.len() && bytes[i] != b'/' && bytes[i] != b'[' {
            i += 1;
        }
        let tag = trimmed[tag_start..i].trim().to_string();
        if tag.is_empty() {
            return Err(anyhow!("invalid XML path '{raw}': missing tag name"));
        }

        let mut predicates = Vec::new();
        while i < bytes.len() && bytes[i] == b'[' {
            i += 1; // skip '['
            let pred_start = i;
            let mut quote: Option<u8> = None;
            let mut closed = false;
            while i < bytes.len() {
                let b = bytes[i];
                match quote {
                    Some(q) => {
                        if b == q {
                            quote = None;
                        }
                    }
                    None => match b {
                        b'"' | b'\'' => quote = Some(b),
                        b']' => {
                            closed = true;
                            break;
                        }
                        _ => {}
                    },
                }
                i += 1;
            }
            if !closed {
                return Err(anyhow!("invalid XML path '{raw}': unclosed '['"));
            }
            let pred_str = trimmed[pred_start..i].trim();
            i += 1; // skip ']'
            predicates.push(parse_predicate(pred_str, raw)?);
        }

        steps.push(PathStep {
            descendant,
            tag,
            predicates,
        });
    }

    if steps.is_empty() {
        return Err(anyhow!("XML path must contain at least one step"));
    }

    Ok(ParsedPath { absolute, steps })
}

fn parse_predicate(pred: &str, full_path: &str) -> Result<AttrPredicate> {
    let Some(rest) = pred.strip_prefix('@') else {
        return Err(anyhow!(
            "invalid XML path predicate '[{pred}]' in '{full_path}': only [@attr] and [@attr=\"value\"] are supported"
        ));
    };
    let rest = rest.trim();
    if rest.is_empty() {
        return Err(anyhow!(
            "invalid XML path predicate '[{pred}]' in '{full_path}': missing attribute name"
        ));
    }
    if let Some((name, val_raw)) = rest.split_once('=') {
        let name = name.trim();
        let val_raw = val_raw.trim();
        if name.is_empty() {
            return Err(anyhow!(
                "invalid XML path predicate '[{pred}]' in '{full_path}': missing attribute name"
            ));
        }
        let value = if (val_raw.starts_with('"') && val_raw.ends_with('"') && val_raw.len() >= 2)
            || (val_raw.starts_with('\'') && val_raw.ends_with('\'') && val_raw.len() >= 2)
        {
            val_raw[1..val_raw.len() - 1].to_string()
        } else {
            return Err(anyhow!(
                "invalid XML path predicate '[{pred}]' in '{full_path}': attribute value must be quoted"
            ));
        };
        Ok(AttrPredicate {
            name: name.to_string(),
            value: Some(value),
        })
    } else {
        Ok(AttrPredicate {
            name: rest.to_string(),
            value: None,
        })
    }
}

fn step_matches(node: &roxmltree::Node<'_, '_>, step: &PathStep) -> bool {
    if !node.is_element() || !matches_tag(node, &step.tag, None) {
        return false;
    }
    step.predicates
        .iter()
        .all(|p| matches_attr(node, &p.name, p.value.as_deref(), None))
}

fn eval_path(start: roxmltree::Node<'_, '_>, steps: &[PathStep]) -> Vec<roxmltree::NodeId> {
    let mut current = vec![start];
    for step in steps {
        let mut next = Vec::new();
        let mut seen = HashSet::new();
        for node in current {
            if step.descendant {
                for cand in node.descendants().skip(1) {
                    if step_matches(&cand, step) && seen.insert(cand.id()) {
                        next.push(cand);
                    }
                }
            } else {
                for cand in node.children() {
                    if step_matches(&cand, step) && seen.insert(cand.id()) {
                        next.push(cand);
                    }
                }
            }
        }
        current = next;
        if current.is_empty() {
            break;
        }
    }
    current.into_iter().map(|n| n.id()).collect()
}
