mod wulfperl_snapshot {
    include!(concat!(env!("OUT_DIR"), "/filename_sort.rs"));
}
pub use wulfperl_snapshot::*;
