//! 动态焦点改道的整章/整卷 OCR 页调度器（ADR-0025 Phase 1）。
//!
//! 后台预读或整章 OCR 运行期间，读者翻到任意页时调用 [`OcrPageScheduler::focus`]，
//! 调度器立即将下一次取页游标挪到该页并向后推进，抵达末页后自动绕回补齐前页；
//! 保证每页恰好被调度一次。

/// 从 `start_page` 起向后到末页、再绕回 0 补齐前页的静态页序。
pub fn page_order(page_count: usize, start_page: usize) -> Vec<usize> {
    if page_count == 0 {
        return Vec::new();
    }
    let start = start_page.min(page_count - 1);
    (start..page_count).chain(0..start).collect()
}

/// 支持运行期焦点改道的单次全量页调度器。
#[derive(Clone, Debug)]
pub struct OcrPageScheduler {
    page_count: usize,
    taken: Vec<bool>,
    cursor: usize,
    remaining: usize,
}

impl OcrPageScheduler {
    pub fn new(page_count: usize, start_page: usize) -> Self {
        let cursor = if page_count == 0 {
            0
        } else {
            start_page.min(page_count - 1)
        };
        Self {
            page_count,
            taken: vec![false; page_count],
            cursor,
            remaining: page_count,
        }
    }

    pub fn remaining(&self) -> usize {
        self.remaining
    }

    pub fn is_done(&self) -> bool {
        self.remaining == 0
    }

    /// 读者当前聚焦到 `page_index`：下一次 [`Self::next`] 从该页起寻找尚未调度的页。
    pub fn focus(&mut self, page_index: usize) {
        if page_index < self.page_count {
            self.cursor = page_index;
        }
    }

    /// 标记已命中缓存的页，不再重复调度。
    pub fn mark_done(&mut self, page_index: usize) {
        if let Some(slot) = self.taken.get_mut(page_index) {
            if !*slot {
                *slot = true;
                self.remaining = self.remaining.saturating_sub(1);
            }
        }
    }

    /// 取出下一个待处理页号；全部处理完后返回 `None`。
    pub fn next(&mut self) -> Option<usize> {
        if self.remaining == 0 || self.page_count == 0 {
            return None;
        }
        for step in 0..self.page_count {
            let page = (self.cursor + step) % self.page_count;
            if !self.taken[page] {
                self.taken[page] = true;
                self.remaining -= 1;
                self.cursor = (page + 1) % self.page_count;
                return Some(page);
            }
        }
        None
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn static_order_wraps_around_from_start_page() {
        assert_eq!(page_order(5, 2), vec![2, 3, 4, 0, 1]);
        assert_eq!(page_order(3, 99), vec![2, 0, 1]);
        assert!(page_order(0, 0).is_empty());
    }

    #[test]
    fn focus_reroutes_next_page_without_duplicates() {
        let mut sched = OcrPageScheduler::new(6, 0);
        assert_eq!(sched.next(), Some(0));
        // 读者跳到第 4 页
        sched.focus(4);
        assert_eq!(sched.next(), Some(4));
        assert_eq!(sched.next(), Some(5));
        // 读者回翻到第 2 页
        sched.focus(2);
        assert_eq!(sched.next(), Some(2));
        assert_eq!(sched.next(), Some(3));
        assert_eq!(sched.next(), Some(1));
        assert_eq!(sched.next(), None);
        assert!(sched.is_done());
    }

    #[test]
    fn pre_marked_cached_pages_are_skipped() {
        let mut sched = OcrPageScheduler::new(4, 1);
        sched.mark_done(1);
        sched.mark_done(3);
        assert_eq!(sched.next(), Some(2));
        assert_eq!(sched.next(), Some(0));
        assert_eq!(sched.next(), None);
    }
}
