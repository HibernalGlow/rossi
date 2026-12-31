//! Rossi reader_page_order.dart: only display positions move. Source IDs,
//! pixel caches and history remain indexed by the original chapter page.
use crate::{BookHandle, FrameSet, ViewState};
use anyhow::{Context, Result, ensure};
use std::sync::Arc;
use wulfperl::ui_helpers::natural_sort_key;

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum SortMode {
    Source,
    Reverse,
    Natural,
    Custom(Vec<usize>),
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PageOrder {
    indices: Arc<[usize]>,
    positions: Arc<[usize]>,
}

impl PageOrder {
    pub fn source(count: usize) -> Self {
        let indices: Arc<[usize]> = (0..count).collect();
        Self {
            positions: indices.clone(),
            indices,
        }
    }
    pub fn new(names: &[impl AsRef<str>], mode: SortMode) -> Self {
        let n = names.len();
        let indices = match mode {
            SortMode::Source => return Self::source(n),
            SortMode::Reverse => (0..n).rev().collect(),
            SortMode::Natural => {
                let mut indices: Vec<_> = (0..n).collect();
                indices.sort_by_cached_key(|&i| natural_sort_key(names[i].as_ref()));
                indices
            }
            SortMode::Custom(v) => v,
        };
        Self::checked(indices, n).unwrap_or_else(|| Self::source(n))
    }
    fn checked(indices: Vec<usize>, count: usize) -> Option<Self> {
        if indices.len() != count {
            return None;
        }
        let mut positions = vec![usize::MAX; count];
        for (pos, &id) in indices.iter().enumerate() {
            let slot = positions.get_mut(id)?;
            if *slot != usize::MAX {
                return None;
            }
            *slot = pos;
        }
        Some(Self {
            indices: indices.into(),
            positions: positions.into(),
        })
    }
    pub fn indices(&self) -> &[usize] {
        &self.indices
    }
    pub fn source_index(&self, position: usize) -> Option<usize> {
        self.indices.get(position).copied()
    }
    pub fn position_of(&self, source: usize) -> Option<usize> {
        self.positions.get(source).copied()
    }
    /// new is an insertion slot in the original list, including the end.
    pub fn moved(&self, old: usize, new: usize) -> Option<Self> {
        if old >= self.indices.len() || new > self.indices.len() {
            return None;
        }
        let mut next = self.indices.to_vec();
        let value = next.remove(old);
        next.insert(new - usize::from(new > old), value);
        Self::checked(next, self.indices.len())
    }
}

impl BookHandle {
    pub fn page_order(&self, mode: SortMode) -> PageOrder {
        let names: Vec<_> = (0..self.page_count())
            .map(|i| self.page_name(i).unwrap_or_default())
            .collect();
        PageOrder::new(&names, mode)
    }
    /// Accept a display position, return a frame keyed by source index.
    pub fn render_ordered(&self, mut view: ViewState, order: &PageOrder) -> Result<FrameSet> {
        ensure!(
            order.indices.len() == self.page_count(),
            "order belongs to a different page count"
        );
        view.page = order
            .source_index(view.page)
            .context("position out of range")?;
        self.render_source(view, Some(order))
    }
}
